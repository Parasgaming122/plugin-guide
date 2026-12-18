-- ═══════════════════════════════════════════════════════════════════════════
-- MIRUTIME EDITION — id "shuttletv-miru"
-- New video source for ShuttleTV (https://shuttletv.pk/, mirrors
-- shuttletv.cr / shuttletv.ga), the TMDB-front-end streaming site.
--
-- ARCHITECTURE (verified against the live site + player, 2026-11-19):
--
--  • Catalog / search / details / episodes — TMDB. ShuttleTV's own client
--    bundle (shuttletv.pk /_next chunks) calls api.themoviedb.org/3 directly
--    with a public web-client key; its home rows ("Trending Movies This
--    Week", "Popular Series", "Movies on Netflix"…) map 1:1 onto TMDB
--    trending/popular/top_rated/discover endpoints. Both ShuttleTV's key and
--    CineSrc's key (from cinesrc.st embed bundle) are public client keys;
--    the plugin tries one and fails over to the other.
--  • Playback — CineSrc (https://cinesrc.st/docs): ShuttleTV embeds
--      https://cinesrc.st/embed/movie/{tmdb_id}        (movies)
--      https://cinesrc.st/embed/tv/{tmdb_id}?s={s}&e={e} (episodes)
--    CineSrc guards its stream resolver behind a rotating challenge stack
--    (obfuscated challenge VM ac-*.js + PoW worker + WASM decrypt of the
--    /api/c/bootstrap and "getStream" server-action responses). That stack
--    cannot be replicated from Lua, and it is redesigned often enough that a
--    static clone would rot within weeks. Therefore getVideoList works in
--    two honest layers instead of faking a result:
--      1. CineSrc embed via webview_fetch — where the engine exposes the
--         hidden-WebView fetcher (MiruTime builds do; NoveLA does not), the
--         embed is rendered there and the whole stack — DDoS-Guard, the
--         challenge VM, the player — runs natively. `expect` is a literal-
--         substring poll of the rendered DOM: "m3u8" fires when the player
--         binds a real HLS url into it (native-HLS engines such as Android's
--         WebView assign video.src directly; the SSR shell contains no media
--         url that could false-fire — verified 2026-11-19), a second
--         ".mp4" pass covers direct-file servers. hls.js/MSE playback
--         binds only a blob: URL, which is never surfaced — logged, never
--         faked. Resolutions are session-cached per embed: the WebView lane
--         allows only 4 launches per minute per source.
--      2. Febbox premium layer — CineSrc's documented premium path
--         (cinesrc.st/docs → "febbox" parameter): a plain, challenge-free
--         JSON API on fembox.aether.bar returning a real HLS master and MP4
--         variants for the same TMDB id. Requires a Febbox account token.
--         Settings sheets are select-only in both apps (MiruTime's
--         parsePluginSettings drops every non-select widget), so the token
--         is entered through the one text input every source owns — the
--         search box: search "febbox:YOURTOKEN" once and the token is
--         stored via set_preference; "febbox:clear" wipes it. Without a
--         token the layer is skipped with a log line. Note:
--         fembox.aether.bar did not resolve from the build sandbox —
--         on-device reachability is expected but unverified.
--    getVideoList returns only URLs it actually extracted — never an embed
--    page URL (media3 cannot play HTML).
--  • Seasons map onto the app's volume field ("Season N"); special seasons
--    (season_number 0) are skipped because CineSrc's embed does not resolve
--    them (?s=0).
-- ═══════════════════════════════════════════════════════════════════════════

id           = "shuttletv-miru"
name         = "ShuttleTV"
version      = "1.1.0"
baseUrl      = "https://shuttletv.pk"
language     = "en"
content_type = "video"
icon         = "https://shuttletv.pk/icon.png"

-- ─────────────────────────────────────────────────────────────────────────────
-- Constants
-- ─────────────────────────────────────────────────────────────────────────────

local TMDB     = "https://api.themoviedb.org/3"
local IMG      = "https://image.tmdb.org/t/p"
-- Two public web-client keys, both verified live 2026-11-19. Primary = the
-- key shipped in ShuttleTV's own Next.js chunks; fallback = CineSrc's embed
-- bundle key. Either may be rate-limited/rotated independently → failover.
local TMDB_KEY_A = "ea021b3b0775c8531592713ab727f254"
local TMDB_KEY_B = "2799a709bcb08967701e88df3fd71fcd"

local CINESRC  = "https://cinesrc.st"
local FEMBOX   = "https://fembox.aether.bar"

-- One literal backslash (URL escape char in JSON flight payloads). Lua
-- patterns treat a bare backslash as a LITERAL — only % escapes — so a
-- backslash matcher must be exactly one char, never "\\\\".
local B = string.char(92)

-- Site mirrors (identical front-ends; only the host differs). The mirror
-- choice decides the watch-link host and the Referer of CineSrc embeds.
local MIRRORS = {
    { value = "https://shuttletv.pk", label = "shuttletv.pk" },
    { value = "https://shuttletv.cr", label = "shuttletv.cr" },
    { value = "https://shuttletv.ga", label = "shuttletv.ga" },
}

-- TMDB page cap: the API never returns more than 500 pages per list.
local TMDB_MAX_PAGES = 500
local EPISODE_TIMEOUT = 8000   -- ms, per season request (guide: mandatory)
local LANG_DEFAULT    = "en-US"

-- ─────────────────────────────────────────────────────────────────────────────
-- Settings keys (MiruTime: values are stored in the global preference store
-- under exactly these keys; only "select" widgets exist in the sheet).
-- ─────────────────────────────────────────────────────────────────────────────

local PREF_CATALOG = "shuttletv_miru_catalog"
local PREF_LANG    = "shuttletv_miru_lang"
local PREF_POSTER  = "shuttletv_miru_poster"
local PREF_MIRROR  = "shuttletv_miru_mirror"
local PREF_FEBBOX  = "shuttletv_miru_febbox"     -- "on" / "off"
local KEY_FEBBOX_TOKEN = "shuttletv_miru_febbox_token" -- token via search "febbox:TOKEN"

local function pref(key, default)
    if type(get_preference) ~= "function" then return default end
    local ok, v = pcall(get_preference, key)
    if not ok or type(v) ~= "string" or v == "" then return default end
    return v
end

local function siteOrigin()
    for _, m in ipairs(MIRRORS) do
        if m.value == pref(PREF_MIRROR, MIRRORS[1].value) then return m.value end
    end
    return MIRRORS[1].value
end

local function tmdbLang()
    return pref(PREF_LANG, LANG_DEFAULT)
end

local function posterSize()
    return pref(PREF_POSTER, "w342")
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Engine guard + tiny HTTP helpers
-- ─────────────────────────────────────────────────────────────────────────────

local function ensureEngine()
    local missing = {}
    if type(http_get) ~= "function"    then missing[#missing + 1] = "http_get" end
    if type(json_parse) ~= "function"  then missing[#missing + 1] = "json_parse" end
    if #missing > 0 then
        if type(show_error) == "function" then
            show_error("Please update MiruTime",
                "ShuttleTV needs " .. table.concat(missing, ", ") ..
                " — please update the app to the latest version.")
        end
        error("missing engine APIs: " .. table.concat(missing, ","), 0)
    end
end

-- One TMDB GET with key failover (A → B). Returns parsed JSON table or nil;
-- LAST_TMDB_KEY remembers which key answered so follow-up requests (seasons)
-- reuse the proven key without another failover round-trip.
local LAST_TMDB_KEY = TMDB_KEY_A

local function tmdbGet(path)
    local attempts = {
        TMDB .. path .. (path:find("?", 1, true) and "&" or "?") ..
            "api_key=" .. TMDB_KEY_A,
        TMDB .. path .. (path:find("?", 1, true) and "&" or "?") ..
            "api_key=" .. TMDB_KEY_B,
    }
    for i, url in ipairs(attempts) do
        local r = http_get(url, { timeout = 12000, headers = { ["Accept"] = "application/json" } })
        if r.success and type(r.body) == "string" then
            local d = json_parse(r.body)
            if type(d) == "table" then
                LAST_TMDB_KEY = (i == 1) and TMDB_KEY_A or TMDB_KEY_B
                return d
            end
        end
        if i < #attempts and type(log_error) == "function" then
            log_error("shuttletv: TMDB request failed (HTTP " .. tostring(r.code) ..
                ") — retrying with backup key: " .. path)
        end
    end
    if type(log_error) == "function" then
        log_error("shuttletv: TMDB request failed on both keys: " .. path)
    end
    return nil
end

-- Safe numeric + string readers (TMDB fields are frequently null).
local function num(v)         return tonumber(v) or 0 end
local function str(v)         return type(v) == "string" and v or "" end

-- Parallel batch when the engine has http_get_batch (both apps' current
-- builds); otherwise sequential http_get with the same timeout — old engines
-- and the JVM test harnesses stay functional, just slower.
local function fetchList(urls, timeout)
    if type(http_get_batch) == "function" then
        return http_get_batch(urls, {
            timeout = timeout,
            headers = { ["Accept"] = "application/json" },
        })
    end
    local out = {}
    for _, u in ipairs(urls) do
        out[#out + 1] = http_get(u, {
            timeout = timeout,
            headers = { ["Accept"] = "application/json" },
        })
    end
    return out
end

local function clean(s)
    if type(string_clean) == "function" then return string_clean(s) end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- poster_path / profile_path → absolute image URL in the configured size.
local function imageUrl(path)
    local p = str(path)
    if p == "" then return nil end
    if p:find("^https?://") then return p end
    return IMG .. "/" .. posterSize() .. (p:sub(1, 1) == "/" and p or ("/" .. p))
end

local function voteLabel(v)
    local score = tonumber(v)
    if not score or score <= 0 then return nil end
    return string.format("%.1f", score) .. "/10"
end

-- ─────────────────────────────────────────────────────────────────────────────
-- TMDB → catalog item (the Book of a video source)
-- ─────────────────────────────────────────────────────────────────────────────

-- TMDB multi/… entries carry media_type ("movie"/"tv"); movie-only and
-- tv-only endpoints do not. Title: movie → title, tv → name.
local function entryKind(e, fallback)
    local k = str(e.media_type)
    if k == "movie" or k == "tv" then return k end
    return fallback
end

local function entryTitle(e, kind)
    if kind == "tv" then
        return str(e.name) ~= "" and str(e.name) or str(e.original_name)
    end
    return str(e.title) ~= "" and str(e.title) or str(e.original_title)
end

local function watchUrl(kind, id, s, e)
    local base = siteOrigin() .. "/watch?type=" .. kind .. "&id=" .. id
    if kind == "tv" and s then
        return base .. "&s=" .. s .. "&e=" .. (e or "1")
    end
    return base
end

local function entryToBook(e, kind)
    if type(e) ~= "table" or e.id == nil then return nil end
    if str(e.adult) == "true" or e.adult == true then return nil end
    local title = clean(entryTitle(e, kind))
    if title == "" then return nil end
    local book = {
        title = title,
        url   = watchUrl(kind, tostring(e.id)),
        cover = imageUrl(e.poster_path),
    }
    local rating = voteLabel(e.vote_average)
    if rating then book.rating = "★ " .. rating end
    return book
end

local function resultsToPage(arr, kind, page, totalPages)
    local items = {}
    if type(arr) == "table" then
        for _, e in ipairs(arr) do
            local k = kind or entryKind(e, kind)
            if k then
                local book = entryToBook(e, k)
                if book then items[#items + 1] = book end
            end
        end
    end
    local tp = math.min(num(totalPages), TMDB_MAX_PAGES)
    if tp < 1 then tp = 1 end
    return { items = items, hasNext = page < tp }
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Catalog rows (ShuttleTV home screen, 1:1)
-- ─────────────────────────────────────────────────────────────────────────────

-- kind: only trending endpoints return media_type on their entries — every
-- single-kind row must say its kind explicitly, or resultsToPage would drop
-- every item.
local CATALOG_ROWS = {
    trending_movies = { label = "Trending Movies This Week", path = "/trending/movie/week", kind = nil },
    trending_tv     = { label = "Trending Series This Week", path = "/trending/tv/week",   kind = nil },
    popular_movies  = { label = "Popular Movies",  path = "/movie/popular",  kind = "movie" },
    popular_tv      = { label = "Popular Series",  path = "/tv/popular",     kind = "tv" },
    top_movies      = { label = "Top Rated Movies", path = "/movie/top_rated", kind = "movie" },
    top_tv          = { label = "Top Rated Series", path = "/tv/top_rated",    kind = "tv" },
    upcoming        = { label = "Upcoming Movies",  path = "/movie/upcoming", kind = "movie" },
    netflix_movies  = { label = "Movies on Netflix", path = "/discover/movie", kind = "movie", extra = "&with_watch_providers=8&watch_region=US&sort_by=popularity.desc&include_video=false" },
    netflix_tv      = { label = "Series on Netflix", path = "/discover/tv",   kind = "tv",    extra = "&with_watch_providers=8&watch_region=US&sort_by=popularity.desc&include_video=false" },
}

local function catalogRow()
    local key = pref(PREF_CATALOG, "trending_movies")
    return CATALOG_ROWS[key] or CATALOG_ROWS.trending_movies
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Catalog / search / filters
-- ─────────────────────────────────────────────────────────────────────────────

function getCatalogList(index)
    ensureEngine()
    local row = catalogRow()
    local page = num(index) + 1
    local d = tmdbGet(row.path .. "?language=" .. tmdbLang() .. "&page=" .. page ..
        (row.extra or ""))
    if not d then return { items = {}, hasNext = false } end
    return resultsToPage(d.results, row.kind, page, d.total_pages)
end

function getCatalogSearch(index, query)
    ensureEngine()
    local page = num(index) + 1
    local q = query or ""
    -- Febbox token entry: the settings sheet is select-only in both apps, so
    -- the search box is the only text input a source gets. "febbox:TOKEN"
    -- stores the token via set_preference (an official engine API) and
    -- returns a single confirmation entry instead of results; "febbox:clear"
    -- wipes it. Interception covers every page of the query so paging a
    -- febbox: search never sends the token to TMDB as query text.
    local token = q:match("^febbox:(%S+)")
    if token then
        if type(set_preference) == "function" then
            local t = token:lower()
            if t == "clear" or t == "off" then
                set_preference(KEY_FEBBOX_TOKEN, "")
                return { items = { {
                    title = "Febbox token cleared — premium layer disabled until a new token is saved",
                    url   = siteOrigin(),
                } }, hasNext = false }
            end
            set_preference(KEY_FEBBOX_TOKEN, token)
            return { items = { {
                title = "Febbox token saved — open any title again; the premium server joins the source list",
                url   = siteOrigin(),
            } }, hasNext = false }
        end
        if type(log_error) == "function" then
            log_error("shuttletv: set_preference unavailable — token not stored")
        end
    end
    if q == "" then return { items = {}, hasNext = false } end
    local d = tmdbGet("/search/multi?language=" .. tmdbLang() ..
        "&include_adult=false&page=" .. page .. "&query=" ..
        (type(url_encode) == "function" and url_encode(q) or (q:gsub("%W", ""))))
    if not d then return { items = {}, hasNext = false } end
    -- multi search mixes movies, series and people; only movie/tv entries are
    -- playable here (people get no cinesrc stream).
    return resultsToPage(d.results, nil, page, d.total_pages)
end

-- Discover filters. Genre ids are TMDB official lists (movie ≠ tv), so the
-- two genre selects are separate and only the one matching the chosen type
-- is sent to the API.
local FILTER_GENRES_MOVIE = {
    { value = "28",    label = "Action" },
    { value = "12",    label = "Adventure" },
    { value = "16",    label = "Animation" },
    { value = "35",    label = "Comedy" },
    { value = "80",    label = "Crime" },
    { value = "99",    label = "Documentary" },
    { value = "18",    label = "Drama" },
    { value = "10751", label = "Family" },
    { value = "14",    label = "Fantasy" },
    { value = "36",    label = "History" },
    { value = "27",    label = "Horror" },
    { value = "10402", label = "Music" },
    { value = "9648",  label = "Mystery" },
    { value = "10749", label = "Romance" },
    { value = "878",   label = "Science Fiction" },
    { value = "10770", label = "TV Movie" },
    { value = "53",    label = "Thriller" },
    { value = "10752", label = "War" },
    { value = "37",    label = "Western" },
}

local FILTER_GENRES_TV = {
    { value = "10759", label = "Action & Adventure" },
    { value = "16",    label = "Animation" },
    { value = "35",    label = "Comedy" },
    { value = "80",    label = "Crime" },
    { value = "99",    label = "Documentary" },
    { value = "18",    label = "Drama" },
    { value = "10751", label = "Family" },
    { value = "10762", label = "Kids" },
    { value = "9648",  label = "Mystery" },
    { value = "10763", label = "News" },
    { value = "10764", label = "Reality" },
    { value = "10765", label = "Sci-Fi & Fantasy" },
    { value = "10766", label = "Soap" },
    { value = "10767", label = "Talk" },
    { value = "10768", label = "War & Politics" },
    { value = "37",    label = "Western" },
}

-- Watch providers ShuttleTV shows rows for (TMDB provider ids, US region).
local FILTER_PROVIDERS = {
    { value = "8",    label = "Netflix" },
    { value = "9",    label = "Prime Video" },
    { value = "33",   label = "Disney+" },
    { value = "15",   label = "Hulu" },
    { value = "1899", label = "Max" },
    { value = "350",  label = "Apple TV+" },
    { value = "531",  label = "Paramount+" },
    { value = "386",  label = "Peacock" },
}

local FILTER_YEARS = (function()
    local t = {}
    for y = 2026, 2006, -1 do t[#t + 1] = { value = tostring(y), label = tostring(y) } end
    return t
end)()

local FILTER_SORTS = {
    { value = "popularity.desc",   label = "Popularity" },
    { value = "vote_average.desc", label = "Rating" },
    { value = "primary_release_date.desc", label = "Newest" },
    { value = "revenue.desc",      label = "Box office" },
}

local FILTERS_EMPTY = { value = "", label = "Any" }

local function withAny(list)
    local out = { FILTERS_EMPTY }
    for _, o in ipairs(list) do out[#out + 1] = o end
    return out
end

function getFilterList()
    ensureEngine()
    return {
        { key = "ftype",    type = "select", label = "Content type",
          defaultValue = "movie", options = {
            { value = "movie", label = "Movies" },
            { value = "tv",    label = "Series" },
        } },
        { key = "mgenre",   type = "select", label = "Movie genre",
          defaultValue = "", options = withAny(FILTER_GENRES_MOVIE) },
        { key = "tgenre",   type = "select", label = "Series genre",
          defaultValue = "", options = withAny(FILTER_GENRES_TV) },
        { key = "provider", type = "select", label = "Streaming service",
          defaultValue = "", options = withAny(FILTER_PROVIDERS) },
        { key = "year",     type = "select", label = "Year",
          defaultValue = "", options = withAny(FILTER_YEARS) },
        { key = "sort",     type = "select", label = "Sort by",
          defaultValue = "popularity.desc", options = FILTER_SORTS },
    }
end

function getCatalogFiltered(index, filters)
    ensureEngine()
    filters = filters or {}
    local page = num(index) + 1
    local kind = filters.ftype == "tv" and "tv" or "movie"
    local parts = {
        "language=" .. tmdbLang(),
        "page=" .. page,
        "include_adult=false",
        "include_video=false",
        "sort_by=" .. (str(filters.sort) ~= "" and str(filters.sort) or "popularity.desc"),
    }
    -- Genre: only the select matching the content type reaches the API.
    local genre = kind == "tv" and str(filters.tgenre) or str(filters.mgenre)
    if genre ~= "" then parts[#parts + 1] = "with_genres=" .. genre end
    if str(filters.provider) ~= "" then
        parts[#parts + 1] = "with_watch_providers=" .. str(filters.provider)
        parts[#parts + 1] = "watch_region=US"
    end
    if str(filters.year) ~= "" then
        if kind == "tv" then
            parts[#parts + 1] = "first_air_date_year=" .. str(filters.year)
        else
            parts[#parts + 1] = "primary_release_year=" .. str(filters.year)
        end
    end
    -- TMDB: vote_average.desc without a vote-count floor surfaces junk with
    -- a single 10/10 rating — same floor the site's own widgets use.
    if str(filters.sort) == "vote_average.desc" then
        parts[#parts + 1] = "vote_count.gte=300"
    end
    local d = tmdbGet("/discover/" .. kind .. "?" .. table.concat(parts, "&"))
    if not d then return { items = {}, hasNext = false } end
    return resultsToPage(d.results, kind, page, d.total_pages)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Details (the six book getters; all from one TMDB detail call)
-- ─────────────────────────────────────────────────────────────────────────────

local function parseWatchUrl(u)
    if type(u) ~= "string" then return nil, nil end
    -- Lua patterns have no alternation: "?type=movie|tv" would match the
    -- literal text "movie|tv", never the URL. Test both kinds explicitly.
    local kind = u:match("[?&]type=movie") and "movie" or nil
    if not kind then kind = u:match("[?&]type=tv") and "tv" or nil end
    local id = u:match("[?&]id=(%d+)")
    return kind, id
end

local function fetchDetail(kind, id)
    if not kind or not id then return nil end
    return tmdbGet("/" .. kind .. "/" .. id .. "?language=" .. tmdbLang() ..
        "&append_to_response=external_ids")
end

function getBookTitle(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    if not d then return "" end
    return clean(entryTitle(d, kind))
end

function getBookCoverImageUrl(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    if not d then return "" end
    return imageUrl(d.poster_path) or ""
end

function getBookDescription(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    if not d then return "" end
    local desc = clean(str(d.overview))
    local lines = {}
    if kind == "movie" then
        if str(d.release_date) ~= "" then lines[#lines + 1] = "Released: " .. str(d.release_date) end
        if num(d.runtime) > 0 then
            lines[#lines + 1] = "Runtime: " .. num(d.runtime) .. " min"
        end
    else
        if str(d.first_air_date) ~= "" then
            lines[#lines + 1] = "First aired: " .. str(d.first_air_date)
        end
        if num(d.number_of_seasons) > 0 then
            lines[#lines + 1] = num(d.number_of_seasons) .. " season(s)"
        end
    end
    if desc == "" then desc = "(No synopsis available.)" end
    if #lines > 0 then return table.concat(lines, " · ") .. "\n\n" .. desc end
    return desc
end

function getBookGenres(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    local names = {}
    if d and type(d.genres) == "table" then
        for _, g in ipairs(d.genres) do
            if str(g.name) ~= "" then names[#names + 1] = str(g.name) end
        end
    end
    return names
end

local function statusLabel(d, kind)
    local s = str(d.status)
    if kind == "tv" then
        if s == "Returning Series" then return "Ongoing"
        elseif s == "Ended" then return "Ended"
        elseif s == "Canceled" then return "Canceled"
        elseif s ~= "" then return s end
        return ""
    end
    if s == "Released" then return "Released" end
    if s == "Post Production" then return "Post production" end
    if s == "In Production" then return "In production" end
    if s == "Planned" then return "Planned" end
    return s
end

function getBookStatus(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    if not d then return "" end
    return statusLabel(d, kind)
end

function getBookRating(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    local d = fetchDetail(kind, id)
    if not d then return "" end
    local votes = num(d.vote_count)
    local label = voteLabel(d.vote_average)
    if not label then return "" end
    local out = "TMDB ★ " .. label
    if votes > 0 then out = out .. string.format(" (%s votes)", tostring(votes)) end
    return out
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Episodes (chapters). Movies get a single entry; series get one chapter per
-- episode with the season in the volume field. Season 0 (specials) is skipped
-- — CineSrc's embed does not resolve ?s=0.
-- ─────────────────────────────────────────────────────────────────────────────

local function episodeChapter(ep, id, seasonNo)
    if type(ep) ~= "table" or ep.episode_number == nil then return nil end
    local en = num(ep.episode_number)
    local name = clean(str(ep.name))
    local title
    if name ~= "" then
        title = string.format("S%dE%d · %s", seasonNo, en, name)
    else
        title = string.format("S%dE%d", seasonNo, en)
    end
    if str(ep.air_date) ~= "" then title = title .. "  (" .. str(ep.air_date) .. ")" end
    return {
        title = title,
        url   = watchUrl("tv", id, seasonNo, en),
        volume = "Season " .. seasonNo,
    }
end

function getChapterList(bookUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(bookUrl)
    if not kind or not id then
        if type(log_error) == "function" then
            log_error("shuttletv: cannot parse watch url " .. tostring(bookUrl))
        end
        return {}
    end
    if kind == "movie" then
        return { { title = "Play movie", url = bookUrl } }
    end

    local d = tmdbGet("/tv/" .. id .. "?language=" .. tmdbLang())
    if not d or type(d.seasons) ~= "table" then
        if type(log_error) == "function" then
            log_error("shuttletv: no seasons for tv " .. id)
        end
        return {}
    end

    -- All seasons in one batch (guide standard: one http_get_batch instead of
    -- sequential http_get; timeout mandatory). The key is the one the season
    -- probe (/tv/{id}) just proved — no second failover round-trip.
    local seasonNos, urls = {}, {}
    for _, s in ipairs(d.seasons) do
        local sn = num(s.season_number)
        if sn >= 1 then
            seasonNos[#seasonNos + 1] = sn
            urls[#urls + 1] = TMDB .. "/tv/" .. id .. "/season/" .. sn ..
                "?api_key=" .. LAST_TMDB_KEY .. "&language=" .. tmdbLang()
        end
    end
    table.sort(seasonNos)
    local bySeason = {}
    local results = fetchList(urls, EPISODE_TIMEOUT)
    for i, r in ipairs(results or {}) do
        if r.success and type(r.body) == "string" then
            local sd = json_parse(r.body)
            if type(sd) == "table" and type(sd.episodes) == "table" then
                bySeason[seasonNos[i]] = sd.episodes
            end
        end
    end

    local chapters = {}
    for _, sn in ipairs(seasonNos) do
        local eps = bySeason[sn]
        if type(eps) == "table" then
            for _, ep in ipairs(eps) do
                local c = episodeChapter(ep, id, sn)
                if c then chapters[#chapters + 1] = c end
            end
        end
    end
    if #chapters == 0 and type(log_error) == "function" then
        log_error("shuttletv: no episodes resolved for tv " .. id)
    end
    return chapters
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Stream resolution (getVideoList)
-- ─────────────────────────────────────────────────────────────────────────────

-- Febbox premium layer (cinesrc.st/docs documents the "febbox" parameter).
-- Plain JSON, no challenge:
--   HLS  movie : {FEMBOX}/hls/movie/{id}?ui={token}      → {hls, subtitles}
--   HLS  tv    : {FEMBOX}/hls/tv/{id}/{s}/{e}?ui={token} → {hls, subtitles}
--   MP4  movie : {FEMBOX}/movie/{id}?ui={token}          → {sources[{quality,url,size}], subtitles}
--   MP4  tv    : {FEMBOX}/tv/{id}-{s}-{e}?ui={token}     → {sources, subtitles}
local function febboxCaptions(list)
    local subs = {}
    for _, s in ipairs(type(list) == "table" and list or {}) do
        local u = str(s.url) ~= "" and str(s.url)
            or (str(s.file) ~= "" and str(s.file) or str(s.link))
        if u ~= "" then
            if u:sub(1, 2) == "//" then u = "https:" .. u end
            subs[#subs + 1] = {
                url   = u,
                label = str(s.label) ~= "" and str(s.label) or str(s.name),
                lang  = str(s.lang) ~= "" and str(s.lang) or str(s.language),
            }
        end
    end
    return #subs > 0 and subs or nil
end

local function febboxStreams(kind, id, s, e, acc)
    local token = ""
    if type(get_preference) == "function" then
        local ok, v = pcall(get_preference, KEY_FEBBOX_TOKEN)
        if ok and type(v) == "string" then token = v end
    end
    if token == "" then
        if type(log_error) == "function" then
            log_error("shuttletv: febbox layer on but no token in preference '" ..
                KEY_FEBBOX_TOKEN .. "' (febbox.com premium) — skipped")
        end
        return acc
    end
    local enc = token
    if type(url_encode) == "function" then enc = url_encode(token) end
    local q = "?ui=" .. enc
    local urls
    if kind == "movie" then
        urls = {
            FEMBOX .. "/hls/movie/" .. id .. q,
            FEMBOX .. "/movie/" .. id .. q,
        }
    else
        urls = {
            FEMBOX .. "/hls/tv/" .. id .. "/" .. num(s) .. "/" .. num(e) .. q,
            FEMBOX .. "/tv/" .. id .. "-" .. num(s) .. "-" .. num(e) .. q,
        }
    end
    local results = fetchList(urls, EPISODE_TIMEOUT)
    for i, r in ipairs(results or {}) do
        if r.success and type(r.body) == "string" then
            local d = json_parse(r.body)
            if type(d) == "table" then
                local subs = febboxCaptions(d.subtitles)
                if str(d.hls) ~= "" then
                    acc[#acc + 1] = {
                        url = str(d.hls), mime = "hls",
                        quality = "Febbox · HLS",
                        headers = { ["Referer"] = CINESRC .. "/" },
                    }
                    if subs then acc[#acc].subtitles = subs end
                end
                if type(d.sources) == "table" then
                    for _, src in ipairs(d.sources) do
                        local u = str(src.url) ~= "" and str(src.url)
                            or str(src.file)
                        if u ~= "" then
                            local q2 = str(src.quality) ~= "" and str(src.quality) or "MP4"
                            if str(src.size) ~= "" then q2 = q2 .. " (" .. str(src.size) .. ")" end
                            local entry = {
                                url = u,
                                quality = "Febbox · " .. q2,
                                headers = { ["Referer"] = CINESRC .. "/" },
                            }
                            if not u:find(".mp4", 1, true) then entry.mime = "mp4" end
                            if subs then entry.subtitles = subs end
                            acc[#acc + 1] = entry
                        end
                    end
                end
            end
        end
    end
    return acc
end

-- CineSrc embed layer: render the embed page in a hidden WebView (the
-- challenge VM runs natively there) and lift every direct media URL the
-- rendered DOM exposes. hls.js/MSE playback binds a blob: URL instead, so
-- HLS-only resolutions may legitimately produce nothing — logged, never faked.
local function trimUrlTail(u)
    -- JSON/HTML escape tails: \, ", ', <, >, trailing junk.
    return (u:gsub('[\\"\'<>;,]+$', ""))
end

-- A rendered DOM exposes the resolved stream two ways: a clean src attribute
-- ("https://host/file.mp4") and — inside Next.js flight payloads — a JSON-
-- escaped copy ("https:\\/\\/host\\/master.m3u8?tag=7\\u0026t=x"). The gmatch
-- class already stops at the quote, but the ESCAPED copy has backslash-slash
-- pairs mid-URL that must be unescaped before the URL is usable (and before
-- the seen-dedupe compares the two shapes).
local function normalizeUrlCandidate(cand)
    local u = trimUrlTail(cand)
    u = u:gsub(B .. "/", "/")           -- \\/ → /
    u = u:gsub(B .. "u0026", "&")        -- \u0026 → &
    u = u:gsub(B .. "u002F", "&")        -- \u002F → & (uppercase form)
    u = u:gsub("&amp;", "&")            -- outerHTML escapes attribute query strings
    return u
end

-- Quality: explicit "NNNNp" wins; then a bare path segment — but ONLY real
-- video heights, otherwise ids in paths (tmdb id 550) become "550p".
local KNOWN_HEIGHTS = {
    ["144"] = true, ["240"] = true, ["360"] = true, ["480"] = true,
    ["576"] = true, ["720"] = true, ["1080"] = true, ["1440"] = true,
    ["2160"] = true, ["4320"] = true,
}

local function urlQuality(u)
    local q = u:match("(%d%d%d%d?)p")
    if q then return q .. "p" end
    q = u:match("[/%.-](%d%d%d%d?)[/%.-]")
    if q and KNOWN_HEIGHTS[q] then
        return q .. "p"
    end
    return nil
end

local function urlHost(u)
    return u:match("^https?://([^/?#]+)") or ""
end

-- Session cache: getVideoList can be called repeatedly for the same episode
-- (player re-open, quality re-pick, offline download); every miss burns one
-- hidden-WebView launch and the lane allows only 4 per minute per source.
-- Keyed by embed url, session-scoped (streams are signed and short-lived).
local _streamCache = {}

local function cinesrcStreams(kind, id, s, e, acc)
    -- JSON-escaped copy pattern: https?:\/\… (flight payloads escape slashes
    -- with ONE literal backslash per slash — see B above).
    local ESCAPED_URL_PAT = "https?:" .. B .. "/" .. B .. "/[^\"'<> ]+"
    if type(webview_fetch) ~= "function" then
        if type(log_error) == "function" then
            log_error("shuttletv: cinesrc embed is challenge-protected and this " ..
                "build has no webview_fetch — no native CineSrc stream. " ..
                "Search 'febbox:YOURTOKEN' once to enable the Febbox server.")
        end
        return acc
    end
    local embed = kind == "movie"
        and CINESRC .. "/embed/movie/" .. id
        or CINESRC .. "/embed/tv/" .. id .. "?s=" .. num(s) .. "&e=" .. num(e)
    local cached = _streamCache[embed]
    if type(cached) == "table" then
        for _, st in ipairs(cached) do acc[#acc + 1] = st end
        return acc
    end

    -- The WebView runs the embed's own JS: DDoS-Guard, the challenge VM
    -- (bootstrap POST + PoW worker + donut decrypt) and the player. `expect`
    -- is a literal-substring poll of the rendered DOM (the fetcher keeps
    -- re-reading outerHTML until it contains the marker or the 20 s ceiling
    -- hits): "m3u8" fires exactly when the player binds a real HLS url into
    -- the DOM — native-HLS engines (Android WebView: canPlayType reports
    -- "maybe") assign video.src directly, and the SSR shell contains no
    -- media url that could false-fire. Direct-file (mp4) servers get a
    -- second pass. MSE-only resolutions bind a blob: URL — neither marker
    -- ever appears, the layer returns nothing and logs it honestly.
    local html = webview_fetch(embed, { expect = "m3u8" })
    if type(html) ~= "string" then
        html = webview_fetch(embed, { expect = ".mp4" })
    end
    if type(html) ~= "string" then
        if type(log_error) == "function" then
            log_error("shuttletv: cinesrc webview resolved no stream DOM for " .. embed ..
                " (MSE-only resolution, challenge fail or rate limit)")
        end
        return acc
    end

    local seen = {}
    local cands = {}
    -- Direct files bound by the player (mp4 src attributes, native HLS src)
    -- plus the JSON-escaped copies inside flight payloads (bonus source when
    -- the m3u8 itself was inlined into the SSR data).
    for c in html:gmatch('https?://[^"\'<> ]+') do cands[#cands + 1] = c end
    for c in html:gmatch(ESCAPED_URL_PAT) do cands[#cands + 1] = c end
    local found = {}
    for _, cand in ipairs(cands) do
        local u = normalizeUrlCandidate(cand)
        local mime = nil
        if u:find(".m3u8", 1, true) then mime = "hls"
        elseif u:find(".mp4", 1, true) then mime = "mp4" end
        if mime and not seen[u] then
            seen[u] = true
            local q = urlQuality(u) or (mime == "hls" and "HLS" or "MP4")
            local entry = {
                url = u,
                mime = mime,
                quality = "CineSrc · " .. q .. " · " .. urlHost(u),
                headers = { ["Referer"] = CINESRC .. "/" },
            }
            found[#found + 1] = entry
            acc[#acc + 1] = entry
        end
    end
    if #found > 0 then _streamCache[embed] = found end

    -- Subtitle tracks rendered into the player head.
    for tag in html:gmatch("<track[^>]->") do
        local u = normalizeUrlCandidate(tag:match('src="([^"]+)"') or "")
        if u ~= "" and (u:find(".vtt", 1, true) or u:find(".srt", 1, true)) then
            if u:sub(1, 1) == "/" then u = CINESRC .. u end
            local subs = acc[#acc] and acc[#acc].subtitles or {}
            subs[#subs + 1] = {
                url = u,
                label = tag:match('label="([^"]*)"'),
                lang  = tag:match('srclang="([^"]*)"'),
            }
            if acc[#acc] then acc[#acc].subtitles = subs end
        end
    end

    if #seen == 0 and type(log_error) == "function" then
        log_error("shuttletv: cinesrc DOM had no direct media URL (hls.js/MSE " ..
            "resolutions bind blob: — not surfaceable); " .. embed)
    end
    return acc
end

function getVideoList(episodeUrl)
    ensureEngine()
    local kind, id = parseWatchUrl(episodeUrl)
    if not kind or not id then
        if type(log_error) == "function" then
            log_error("shuttletv: cannot parse episode url " .. tostring(episodeUrl))
        end
        return {}
    end
    local s = episodeUrl:match("[?&]s=(%d+)") or "1"
    local e = episodeUrl:match("[?&]e=(%d+)") or "1"

    local streams = {}
    if pref(PREF_FEBBOX, "on") == "on" then
        streams = febboxStreams(kind, id, s, e, streams)
    end
    streams = cinesrcStreams(kind, id, s, e, streams)
    return streams
end

-- ─────────────────────────────────────────────────────────────────────────────
-- Settings sheet
-- ─────────────────────────────────────────────────────────────────────────────

local LANGUAGES = {
    { value = "en-US", label = "English (US)" },
    { value = "en-GB", label = "English (UK)" },
    { value = "ur-PK", label = "اردو (Pakistan)" },
    { value = "hi-IN", label = "हिन्दी (India)" },
    { value = "ar-SA", label = "العربية" },
    { value = "tr-TR", label = "Türkçe" },
    { value = "id-ID", label = "Bahasa Indonesia" },
    { value = "de-DE", label = "Deutsch" },
    { value = "fr-FR", label = "Français" },
    { value = "es-ES", label = "Español" },
    { value = "pt-BR", label = "Português (BR)" },
    { value = "ru-RU", label = "Русский" },
    { value = "zh-CN", label = "简体中文" },
    { value = "ja-JP", label = "日本語" },
    { value = "ko-KR", label = "한국어" },
}

local POSTER_SIZES = {
    { value = "w185",     label = "Small (w185)" },
    { value = "w342",     label = "Normal (w342 — site default)" },
    { value = "w500",     label = "Large (w500)" },
    { value = "w780",     label = "XL (w780)" },
    { value = "original", label = "Original" },
}

local CATALOG_OPTIONS = (function()
    local order = {
        "trending_movies", "trending_tv", "popular_movies", "popular_tv",
        "top_movies", "top_tv", "upcoming", "netflix_movies", "netflix_tv",
    }
    local out = {}
    for _, k in ipairs(order) do
        out[#out + 1] = { value = k, label = CATALOG_ROWS[k].label }
    end
    return out
end)()

function getSettingsSchema()
    return {
        { key = PREF_CATALOG, type = "select", label = "Default catalog",
          current = pref(PREF_CATALOG, "trending_movies"), options = CATALOG_OPTIONS },
        { key = PREF_LANG, type = "select", label = "Metadata language",
          current = tmdbLang(), options = LANGUAGES },
        { key = PREF_POSTER, type = "select", label = "Poster size",
          current = posterSize(), options = POSTER_SIZES },
        { key = PREF_MIRROR, type = "select", label = "Site mirror",
          current = siteOrigin(), options = MIRRORS },
        { key = PREF_FEBBOX, type = "select", label = "Febbox premium server",
          current = pref(PREF_FEBBOX, "on"), options = {
            { value = "on",  label = "On — token: search 'febbox:TOKEN'" },
            { value = "off", label = "Off — CineSrc embed only" },
        } },
    }
end
