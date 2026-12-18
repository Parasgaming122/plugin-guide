-- ══ source part: part1_header.lua ══════════════════════════════
-- ═══════════════════════════════════════════════════════════════════════════
-- FanqieNovel source plugin for NoveLA
-- Version 1.1.1 (2026-12-13)
--
-- 1.1.1 (2026-12-13) — re-land of the self-healing layer after recycle #10:
--   • Forensics: the 2026-12-12 sandbox recycle wiped the repo tree AND the
--     local git history (Task 32/33 commits gone) — the tree reverted to the
--     Nov-19 ShuttleTV snapshot, i.e. fanqienovel back to 1.0.9. The Task-32
--     v1.1.0 bytes survive only in plugin-updates/backup (download/ copy was
--     overwritten during this session's re-land).
--   • This build SUPERSEDES the lost v1.1.0 (same user brief — the Gemini
--     self-healing techniques; version bumped so devices holding the lost
--     1.1.0 refresh to the strictly-more-robust bytes). Measured against the
--     lost build with the rebuilt offline battery: the lost build FAILED
--     the renamed-state-variable sweep case (total variable rename — it had
--     no largest-JSON sweep) and the blank-shell → mirror-detail fallthrough
--     (its page-meta anchoring served the empty shell instead of nil); this
--     build passes both (battery §L, 52/52 per edition).
--   • NOT carried over from the lost build: its persistent extraction-
--     fingerprint preference cache. In this build's candidate-list design the
--     canonical anchor is always tried first and the sweep is bounded
--     (≤24 <script> blocks, ≤3 parse attempts), so a remembered-strategy
--     shortcut would save only ~2 string.find calls per page; re-adding it
--     is tracked as not needed unless a real device profile says otherwise.
--   • Everything else is the v1.1.0 layer below, re-verified GREEN this run:
--     battery 52/52 BOTH editions, live smokes 82/82 (NoveLA) + 70/70 (miru).
--
-- 1.1.0 (2026-12-13) — self-healing state extraction (Gemini-inspired, native):
--   • Requested: apply the four self-healing-scraper techniques from the
--     Gemini consult. This plugin is a state-JSON + API client, not a CSS
--     selector scraper, so the techniques were ADAPTED to that architecture
--     and implemented NATIVELY. Library verdict (all five evaluated, none
--     usable): okpanic/lua-spider needs LuaRocks + Lua-cURL + lua-gumbo +
--     xpath; craigbarnes/lua-gumbo is a C extension (dead end in the
--     LuaJ/Android host); XWitchProject/Relua is a C# build-time tool, not a
--     runtime library; msva/lua-htmlparser and leafo/web_sanitize are pure
--     Lua but DOM tools — this plugin never DOM-parses (contentToText needs
--     two gsubs), and embedding a parser into a single-file sandboxed plugin
--     only adds failure surface. The techniques live below, in native code.
--   ① Multi-anchor embedded-JSON extraction: the state is no longer bound to
--     the single literal "__INITIAL_STATE__=" (which also demanded "{"
--     immediately after the equals sign). Anchors now tolerate any spacing/
--     assignment style, try __NEXT_DATA__ as a framework-migration net, and
--     — last resort — sweep inline <script> blocks for the largest
--     state-shaped JSON object (cheap text pre-filter before any parse).
--     Diagnostics: the ⚡ Self-Test page names the path that served the probe
--     book ("anchor" vs "script sweep").
--   ② Scored chapterData discovery (anchor on CONTENT, not layout): primary
--     st.reader.chapterData is unchanged and stays free; on a miss (site
--     moved/renamed the table), the whole state is walked (cycle-safe,
--     600-table budget, depth 5) and every candidate table is scored by
--     shape — a ≥10-digit itemId (+3), a ≥50-char "</p>"-shaped content blob
--     (+4), a title (+2), chapterWordNumber (+1) — Gemini's fingerprint
--     scoring in JSON form. Threshold 6: a bare TOC row (itemId+title = 5)
--     can never win.
--   ③ Layered TOC discovery: chapterListWithVolume → flat chapterList →
--     largest array anywhere in the state whose rows look like chapter rows
--     (numeric itemId + title, sampled then flattened). A real TOC is by far
--     the biggest such array — found by shape, never by one exact key path.
--   ④ Book-meta anchoring: fetchBookState returns st.page while healthy
--     (zero cost); when page.bookName comes back empty (blank shell, moved
--     meta table) the meta table is found by shape (bookName + abstract/
--     description + chapter-list presence) instead of serving a blank shell
--     — a blank page now also honestly falls through to the mirror-detail
--     fallback in bookMeta().
--   • Version pins in BOTH smoke suites updated (test-side, never the plugin
--     field). Miru edition re-ported 1:1 → 1.1.0-miru.1.
--
-- 1.0.9 (2026-12-05) — filtered search (the filter panel's secondary search):
--   • Requested: the official Fanqie app filters its search results (category,
--     status, …), but NoveLA/MiruTime render no filter UI in search — the
--     search bar sends a bare query. The filterable search now lives in the
--     CATALOG FILTER PANEL (the wtrlab novel-finder precedent, same shape):
--     a "Search (filtered)" text box + Category (16 substring families) +
--     Status (Completed/Ongoing) selects, applied as one query via
--     getCatalogFiltered. The normal Page lists keep working when the text
--     box is empty.
--   • Server-side filtering does NOT exist: the official search endpoint
--     ignores every filter parameter (verified live 2026-12-05 — appending
--     creation_status/category/sort/word_count changes nothing, same books,
--     same mixed statuses), the search response carries no word_number at
--     all, and its score/add_bookshelf_count/toutiao_click_rate fields are
--     placeholders/empty — so filtering client-side over an enlarged
--     candidate pool is the only honest implementation (mirror window ~50
--     + official offset walk up to SEARCH_FPOOL=100 candidates). Any "sort"
--     beyond server relevance would be fake and is NOT offered.
--   • Single page per apply by design — every apply rebuilds the pool from
--     scratch, so there is no pagination state to corrupt (pages 2+ return
--     empty; no search-state writes). Matched books carry a
--     "〈category·status〉" suffix showing WHY they matched. Strict field
--     filtering: a book without category/creation_status cannot confirm the
--     requested family/status and is dropped; zero matches get an honest ⚠
--     page naming the candidate count. Status mapping "0"=完结 / "1"=连载
--     per the creationStatus convention verified 2026-10-01. Category
--     options match by PLAIN SUBSTRING (string.find plain=true) against the
--     site's compound labels (玄幻脑洞/传统玄幻/东方仙侠…), so label drift
--     cannot orphan an option.
--   • Offline regression battery in test/fanqienovel_search_fallback_test.lua
--     (extended for the filter search AND wired into the update pipeline for
--     BOTH editions) + live smoke sections in both editions' smoke suites.
--
-- 1.0.8 (2026-12-01) — search page 1 survives a mirror-backend outage:
--   • Reported 2026-12-01: BOTH editions showed search broken and every
--     locked chapter as "⚠ preview only". Root cause (verified live): the
--     fanqie-novel-reader mirror backend (api.fanqietc.com) answered 503
--     "Upstream temporarily unavailable" on every action (search, detail,
--     directory, content — all five api= pool entries), which took down
--     search PAGE 1 (mirrorSearch) and the locked-chapter text fallback
--     (mirrorChapterText) at once. The official ByteDance search API
--     (novel.snssdk.com, the endpoint pages 2+ already use) kept answering
--     throughout — pages 2+ were never affected.
--   • Search page 1 now falls back to the official API from offset 0 when
--     the mirror yields nothing (translated-query retry included). The
--     search state gains `next` — the offset page 2 resumes at (50 = mirror
--     window end when the mirror served page 1; 10/20/… after an official
--     page 1) — so "load more" continues seamlessly either way. Legacy
--     states (no `next`) keep the old fixed-50 formula; the both-backends-
--     -down warning item now says so honestly.
--   • Chapter text: NO new content source. The official simple content
--     endpoints are all dead (empty 200s) and the real app protocol needs
--     ByteDance's four-signature crypto — out of scope for a plugin. The
--     "⚠ preview only" marker on locked chapters remains the designed
--     degradation until the mirror backend recovers; nothing to re-import
--     for it, the plugin retries the mirror on every chapter open.
--
-- 1.0.7 (2026-11-28) — book screen loads again when the HTML page fails:
--   • Reported 2026-11-28: on the novel detail screen BOTH the cover and
--     the description stopped loading. Every detail getter (title, cover,
--     description, genres, status, last-update) reads the book page's
--     __INITIAL_STATE__ via fetchBookState, so one failed ~2 MB HTML fetch
--     (long novels grow past client limits, slow networks time out, some
--     regions get walled) blanks the WHOLE screen — while the chapter list
--     survives via its directory-API fallback. There was no second source
--     for the metadata.
--   • New mirror-detail fallback: GET api.fanqietc.com
--     /proxy?api=…&action=detail&book_id=… returns the full metadata as
--     JSON (abstract, thumb_url, audio_thumb_uri, book_name, author,
--     category, tags, creation_status, last_publish_time, score —
--     verified live). mirrorDetailToState maps it onto the page-state's
--     camelCase field names; bookMeta() tries the HTML state first and
--     falls back to the mirror JSON. Covers from the mirror go through
--     the same coverUrl() normalizer (unsigned byteimg, never expire).
--   • fetchSitePage negatively caches failed/unparseable pages for 60 s
--     (NEG_TTL_MS) — without it every getter re-paid the full two-attempt
--     HTML fetch before the fallback answered (7 getters per book screen).
--   • TOC fallback chain extended: book-page state → official directory
--     API → mirror action=directory (flat item_data_list, verified live
--     with 4051 items). getBookRating surfaces the mirror score when the
--     HTML state is unavailable (the official page has no per-book score).
--
-- 1.0.6 (2026-11-25) — extended-search dedup hardened (audit follow-up):
--   • The "load more" search state is now keyed by the RAW (user-typed)
--     query. The old effective-query key made page 2+ lose its dedup set
--     whenever the query translator returned a different/nil result on the
--     later tap (NoveLA reloads the plugin between taps — the translation
--     re-ran from scratch each time).
--   • The state carries the effective (translated) keyword used on page 1
--     (zh), so pages 2+ query the official API with the exact same keyword
--     instead of re-translating — deterministic pagination regardless of
--     translator flakiness.
--   • The state accumulates EVERY served url (page 1 AND pages 2+, ≤60),
--     so page 3 can never re-serve a page-2 book (the live audit caught
--     exactly that: 1 of 18 page-3 items was a page-2 duplicate). The
--     engine's own url-dedupe hid it from users; now it is prevented at
--     the source.
--   • Legacy v1.0.5 states no longer match — at worst ONE load-more tap
--     after the upgrade dedupes via the engine only; the next page-1 save
--     overwrites the state with the raw-keyed format.
--
-- 1.0.5 (2026-11-21) — extended-search state dedup actually works again:
--   • The "load more" search state (page-1 book ids, used to dedup pages 2+)
--     stored the bare 19-digit book ids. Pure-digit LuaStrings are treated as
--     NUMBERS by the JSON encoder (isnumber() == true) and 7.6e18 is beyond
--     double's exact-integer range — the ids round-tripped as 7.65…E18
--     scientific notation and the loaded dedup set matched nothing, so page
--     2 re-served page-1 books whenever the official offset window overlapped
--     the mirror's page-1 list (surfaced as "2 dupes" on live smoke). The
--     state now stores the full book URLs (a URL is never mistaken for a
--     number); the loader still accepts the legacy format best-effort.
--
-- 1.0.4 (2026-11-19) — posters load again on extended-search pages (and
--   everywhere else, forever):
--   • Search pages 2+ ("load more", v1.0.3) come from the official app API,
--     whose book entries point covers at p{N}-tt.bytecdn.cn — a legacy
--     ByteDance CDN domain that no longer serves most non-China networks.
--     Books, titles and pages all worked; only the POSTERS stayed blank on
--     every extended-search page (reported 2026-11-19). The same object
--     store is served unsigned by the global byteimg.com pool — verified
--     live (identical bytes for every template involved) — so every
--     *.bytecdn.cn cover is now rewritten to p6-novel.byteimg.com.
--   • Covers that DO load pointed at SIGNED pools — p{N}-novel-sign
--     .byteimg.com (Browse/rank/detail, x-expires ≈ 1 month) and
--     p{N}-reading-sign.fqnovelpic.com (mirror search, x-expires ≈ 2
--     months) — so library/browse/search posters silently vanish when the
--     signature passes. The unsigned p3-novel.byteimg.com pool serves the
--     exact same objects (novel-images AND novel-pic, every template,
--     verified live) → hosts are rewritten there and the x-signature/
--     x-expires query is stripped: covers never expire again.
--   • New coverUrl() normalizer applied to every catalog item and to
--     getBookCoverImageUrl; empty thumb_url falls back to the entry's
--     thumb_uri / audio_thumb_uri (always byteimg, always global).
--
-- 1.0.3 (2026-11-11) — search "load more" (real pagination):
--   • Search served everything on page 1 (mirror backend, ~50 hits) and
--     hard-stopped: index > 0 returned an empty page with hasNext=false,
--     so the app's "load more" did nothing.
--   • The mirror /search DROPS every pagination parameter (page, offset,
--     cursor, limit — all verified live 2026-11-11), so pages 2+ now come
--     from the official ByteDance search endpoints (novel.snssdk.com,
--     backup api-lf.fanqiesdk.com — plain GET, aid=1967, offset-paginated,
--     same snake_case book shape), starting at offset 50 where the
--     mirror's page-1 window ends. A batch that lands wholly on already-
--     served books walks forward (up to 5 batches of 10).
--   • Page 1 keeps the mirror (fast, ~50 hits) and now advertises more
--     (hasNext=true). The served book ids persist via preferences (same
--     mechanism as the translation cache) so later pages dedupe against
--     page 1 across plugin reloads; a different query naturally resets.
--   • Item mapper accepts both shapes (mirror book_name / official title).
--
-- 1.0.2 (2026-11-01) — clean genre tags + persistent translation cache:
--   • getBookGenres ran the site's nested categoryV2 JSON array string
--     through the comma splitter → ~100 junk "tags" per book
--     ("{"ObjectId":1140, "AppId":1967, "CreateTime":… fragments) which
--     were even shipped to the translator. Now the JSON is parsed and only
--     the human-readable Name fields survive (sanitized, deduped); plain
--     comma-separated category strings keep working. The translator itself
--     also hard-skips JSON/URL-shaped strings (regression guard).
--   • The translation cache was session-only, but NoveLA reloads the plugin
--     on every update check → the whole TOC re-translated every time.
--     Now: the cache persists via preferences (per target language, JSON
--     blob, ≤2000 entries, FIFO-evicted) and is reloaded lazily — the
--     second update check of the same book translates nothing at all.
--
-- 1.0.1 (2026-10-25) — translator rescue-chain fix ("auto translate stopped
--   working"):
--   • Root cause: gtx /translate_a/single now answers with Google's "Sorry…"
--     block page on many networks and MyMemory's anonymous per-IP quota is
--     exhausted within minutes on carrier CGNAT — when the /t batch endpoints
--     hit a throttle wave, no rescue path remained and the breaker passed
--     everything through raw.
--   • Fix: new rescue step — /translate_a/single with client=dict-chrome-ex
--     (dj=1 JSON), verified live on both hosts while gtx was blocked (same
--     client class as the working /t endpoint, separate rate-limit pool).
--     gtx stays as the final resort for networks where it still works.
--   • Breaker half-open window shortened 10 min → 5 min.
--
-- Site: https://fanqienovel.com — the OFFICIAL 番茄小说 web reader (ByteDance).
-- Simplified-Chinese library of millions of titles, same book-id space as
-- the Fanqie app and every third-party Fanqie reader (fanqietc.com included).
--
-- HOW THIS PLUGIN WORKS (architecture, verified live 2026-10-01):
--   fanqienovel.com is a React site, but the pages this plugin uses are
--   SERVER-RENDERED — every datum ships inside a JSON blob embedded in the
--   HTML:  window.__INITIAL_STATE__ = { ... }
--     GET /page/{bookId}        → state.page: full metadata + the COMPLETE
--                                 chapter list (chapterListWithVolume, ordered
--                                 by volume; verified with a 4051-chapter book)
--     GET /reader/{itemId}      → state.reader.chapterData: the chapter text
--                                 itself, embedded in the page
--     GET /rank                 → state.rank.book_list: top-10 board
--     GET /                     → state.home: editor picks / weekly / boys /
--                                 girls / latest-updates lists (~50 books)
--     GET /api/reader/directory/detail?bookId=… → TOC fallback (pure JSON)
--   The site serves these pages to EVERY user agent (verified: browser,
--   okhttp, curl, and none at all — no Cloudflare challenge, no cookie
--   requirements), so the app's built-in downloader can fetch chapter URLs
--   directly.
--
--   THE ANTI-SCRAPE FONT (the hard part, solved):
--   All user-visible text (titles, abstracts, chapter bodies) is partly
--   written in Private-Use-Area codepoints (U+E3E8–U+E55B, 362 glyphs). The
--   page also loads a custom webfont whose cmap renders those codepoints as
--   the REAL characters — humans see perfect Chinese, scrapers see garbage.
--   The font is a static subset of SourceHanSansSC-Normal and has been the
--   same file across every chapter/book checked (hash dc027189e0ba4cd).
--   This plugin ships the complete 362-entry PUA→char table, derived by
--   rendering each glyph and matching outlines against Noto Sans SC (the
--   same typeface) at weight 350, then verified live: full chapters of
--   multiple books, 4000+ chapter titles, rank/home titles and abstracts
--   all decode to flawless Chinese. At runtime the plugin also checks the
--   font URL embedded in each reader page — if the site ever rotates the
--   font, content automatically falls back to the mirror path (below)
--   instead of returning garbage.
--
--   CHAPTER LOCKS (VIP chapters) + the fanqietc fallback:
--   Popular books lock chapters (verified: 凡骨 locks from ch 11) — the
--   /reader page then embeds only a ~200-char preview. Detection is exact:
--   chapterData.isChapterLock, plus decoded-length vs chapterWordNumber.
--   For locked chapters the plugin falls back to the open-source
--   api.fanqietc.com backend (the fanqie-novel-reader project's proxy of
--   the Fanqie app API), which returns the full plain text (verified: the
--   same locked chapter returns 2197 chars vs the 200-char web preview).
--   The same backend also powers SEARCH, because the official site's
--   search endpoint is client-side-only (blocked without their JS).
--
-- URL SCHEME:
--   Book page:    https://fanqienovel.com/page/{bookId}   (the site's own)
--   Chapter page: https://fanqienovel.com/reader/{itemId} (the site's own)
--   Both are real site URLs the app downloads directly. Search also accepts
--   pasted URLs: fanqienovel.com/page/…, /reader/…, fanqietc.com/book/…,
--   tomatomtl.com/book/… (same id space), or a bare 15-20-digit book id.
--
-- VERSION NOTE (IMPORTANT for NoveLA's extension manager):
--   `version` below is a LITERAL string. The app's ExtensionsManager parses
--   this line statically with a regex that only matches quoted values.
--   Writing `version = VERSION` (a variable) makes update detection break
--   ("Extension already exists" / phantom updates). Never use a variable.
--
-- FEATURES:
--   • Browse: Editor Picks / Weekly Hot / Boys / Girls / Latest Updates
--     (~50 books from the homepage) + the official Top-10 Rank board.
--   • Search across the full Fanqie catalog (~50 hits per query).
--   • Full chapter directories (4051-chapter book verified) straight from
--     the book page — one request answers detail AND the TOC.
--   • Chapter text from the official site with anti-scrape font decoding;
--     locked VIP chapters transparently fetched via the mirror backend.
--   • Translator mode (copied from the Novel543 plugin): Google dict batch
--     translation with a 6-step request chain, session cache, 3-failure
--     circuit breaker, pcall armor, translated search queries.
--   • ⚡ Self-Test diagnostics page: site probes, font-map check, PUA decode
--     verification, mirror-backend probes, translator engines, verdict.
--
-- 1.0.0 (2026-10-01) — initial release.
--   SSR state shapes, PUA font table (362/362 glyphs), lock detection via
--   isChapterLock + chapterWordNumber, directory-API fallback, mirror
--   content fallback, creationStatus semantics ('0' = 已完结 Finished,
--   '1' = 连载中 Ongoing — both verified), UA tolerance (okhttp/curl/none
--   all served), and single-\n paragraph content — verified live against
--   fanqienovel.com + api.fanqietc.com on 2026-10-01.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Metadata ────────────────────────────────────────────────────────────────
-- NOTE: version is a LITERAL STRING on purpose — see the VERSION NOTE above.
id       = "fanqienovel"
name     = "FanqieNovel"
version  = "1.1.1"
baseUrl  = "https://fanqienovel.com/"
language = "zh"
icon     = "https://p1-tt.byteimg.com/origin/novel-static/a3621391ca2e537045168afda6722ee9"

-- ── Settings preference keys ─────────────────────────────────────────────────
local PREF_MODE  = "fanqienovel_mode"         -- "raw" | "translate"
local PREF_TLANG = "fanqienovel_tlang"        -- target language code, default "en"
local PREF_TR_CH = "fanqienovel_tr_chapters"  -- "1" | "0" (translate chapter titles)
local PREF_TR_CACHE = "fanqienovel_trcache"   -- persisted translation cache, per language

local SITE = "https://fanqienovel.com"

-- Mirror backend (fanqie-novel-reader project, open source) used ONLY for
-- search and locked-chapter fallback. Same token the official web client
-- sends (public by design in the site's bundle).
local MIRROR_API   = "https://api.fanqietc.com"
local MIRROR_TOKEN = "fqtc_7nKp2mQ8xR4vL6wT1yZ3bC5dF0hJ8aE9uI3kM7"
-- Mirror attempt order for the content fallback. Verified 2026-10-01:
-- cn-2 fully healthy; cn-1 detail/directory only; hk-1..6 down; the rest
-- flapping. "default" lets the backend pick server-side.
local MIRROR_ORDER = { "cn-2", "default", "cn-1", "sg-2", "sg-1" }

-- Official ByteDance search endpoints — offset-paginated "load more". The
-- mirror /search drops every pagination parameter (page/offset/cursor/
-- limit — all verified live 2026-11-11), so pages 2+ come from here,
-- starting at offset 50 where the mirror's page-1 window ends. Plain GET,
-- no token, same snake_case book shape (book_id, title|book_name,
-- author, thumb_url, abstract, category, score).
local SEARCH_AID        = "1967"
local SEARCH_EP_PRIMARY = "https://novel.snssdk.com/api/novel/channel/homepage/search/search/v1/"
local SEARCH_EP_BACKUP  = "https://api-lf.fanqiesdk.com/api/novel/channel/homepage/search/search/v1/"
local SEARCH_PAGE       = 10  -- server's natural batch size (page_count ignored)
local SEARCH_MIRROR_WIN = 50  -- offsets < 50 overlap the mirror's page-1
local PREF_SEARCH_STATE = "fanqienovel_search_state"

-- The anti-scrape font file this plugin's PUA table was built from.
-- Extracted at runtime from state.common.css of every reader page; if the
-- site rotates the font, chapter text switches to the mirror fallback.
local KNOWN_FONT_HASH = "dc027189e0ba4cd"

-- ═══════════════════════════════════════════════════════════════════════════
-- Shared utilities (used by the Translator core and the site layer)
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Clock (ms) ───────────────────────────────────────────────────────────────
-- NoveLA's os_time() returns MILLISECONDS. Be robust: scale seconds up, and
-- survive builds where the function does not exist (caches then degrade to
-- unbounded, the breaker to counter-based fallbacks).
local function nowMs()
  local ok, v = pcall(os_time)
  if ok and type(v) == "number" and v > 0 then
    if v < 100000000000 then v = v * 1000 end -- seconds → ms
    return v
  end
  return nil
end

-- True when the string contains CJK ideographs (UTF-8 lead bytes E4-E9 cover
-- U+3000–U+9FFF). Used to decide whether a search query needs translating.
local function hasCJK(s)
  return type(s) == "string" and string.find(s, "[\228-\233]") ~= nil
end

-- urlencode/split/trim are NOT defined here: NoveLA provides url_encode,
-- string_split(s, sep) and string_trim(s) as plugin-API globals (verified
-- against LuaSourceLoader.kt). Using the built-ins keeps behavior identical
-- to the app's other plugins.

-- Unix seconds (string or number) → "YYYY-MM-DD" (display only).
local function epochToDate(sec)
  local s = tonumber(sec)
  if not s or s <= 0 then return nil end
  local days = math.floor(s / 86400)
  local z = days + 719468
  local era = math.floor(z / 146097)
  local doe = z - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524)
                          - math.floor(doe / 146096)) / 365)
  local y = yoe + era * 400
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local d = doy - math.floor((153 * mp + 2) / 5) + 1
  local m = mp + (mp < 10 and 3 or -9)
  if m <= 2 then y = y + 1 end
  return string.format("%04d-%02d-%02d", y, m, d)
end

-- ── TTL + LRU caches (page states, directory fallbacks) ─────────────────────
local CACHE_MAX    = 6
local PAGE_TTL_MS  = 600000  -- 10 min: a book page opened twice in a session
                             -- is fetched once (it also carries the whole TOC)
local NEG_TTL_MS   = 60000   -- 60 s: failed fetches / dead backends are
                             -- remembered so per-getter retries don't storm

local pageCache, pageOrder = {}, {}

local function cacheGet(key, ttl)
  local now = nowMs()
  if not now then return nil end
  local e = pageCache[key]
  if e and (now - e.t) < ttl then return e.v end
  return nil
end

local function cachePut(key, value)
  local now = nowMs()
  if not now then return end
  if pageCache[key] == nil then
    pageOrder[#pageOrder + 1] = key
    if #pageOrder > CACHE_MAX then pageCache[table.remove(pageOrder, 1)] = nil end
  end
  pageCache[key] = { v = value, t = now }
end

-- ══ source part: pua_map.lua ══════════════════════════════
-- PUA → real-character table for the anti-scrape font
-- (dc027189e0ba4cd.woff2 = subset of SourceHanSansSC-Normal). Built by
-- rendering every PUA glyph and matching outlines against Noto Sans SC
-- weight 350 (the same typeface), then verified by decoding live
-- chapters of two different books (十日终焉 ch1, 凡骨 ch6/ch203) and the
-- /rank board titles — all decode to fluent Chinese with zero gaps.
local PUA_MAP = {
  [58344]="D", [58345]="\229\156\168", [58346]="\228\184\187", [58347]="\231\137\185",
  [58348]="\229\174\182", [58349]="\229\134\155", [58350]="\231\132\182", [58351]="\232\161\168",
  [58352]="\229\156\186", [58353]="4", [58354]="\232\166\129", [58355]="\229\143\170",
  [58356]="v", [58357]="\229\146\140", [58359]="6", [58360]="\229\136\171",
  [58361]="\232\191\152", [58362]="g", [58363]="\231\142\176", [58364]="\229\132\191",
  [58365]="\229\178\129", [58368]="\230\173\164", [58369]="\232\177\161", [58370]="\230\156\136",
  [58371]="3", [58372]="\229\135\186", [58373]="\230\136\152", [58374]="\229\183\165",
  [58375]="\231\155\184", [58376]="o", [58377]="\231\148\183", [58378]="\231\155\180",
  [58379]="\229\164\177", [58380]="\228\184\150", [58381]="F", [58382]="\233\131\189",
  [58383]="\229\185\179", [58384]="\230\150\135", [58385]="\228\187\128", [58386]="V",
  [58387]="O", [58388]="\229\176\134", [58389]="\231\156\159", [58390]="T",
  [58391]="\233\130\163", [58392]="\229\189\147", [58394]="\228\188\154", [58395]="\231\171\139",
  [58396]="\228\186\155", [58397]="u", [58398]="\230\152\175", [58399]="\229\141\129",
  [58400]="\229\188\160", [58401]="\229\173\166", [58402]="\230\176\148", [58403]="\229\164\167",
  [58404]="\231\136\177", [58405]="\228\184\164", [58406]="\229\145\189", [58407]="\229\133\168",
  [58408]="\229\144\142", [58409]="\228\184\156", [58410]="\230\128\167", [58411]="\233\128\154",
  [58412]="\232\162\171", [58413]="\239\188\145", [58414]="\229\174\131", [58415]="\228\185\144",
  [58416]="\230\142\165", [58417]="\232\128\140", [58418]="\230\132\159", [58419]="\232\189\166",
  [58420]="\229\177\177", [58421]="\229\133\172", [58422]="\228\186\134", [58423]="\229\184\184",
  [58424]="\228\187\165", [58425]="\228\189\149", [58426]="\229\143\175", [58427]="\232\175\157",
  [58428]="\229\133\136", [58429]="p", [58430]="\239\189\137", [58431]="\229\143\171",
  [58432]="\232\189\187", [58433]="M", [58434]="\229\163\171", [58435]="w",
  [58436]="\231\157\128", [58437]="\229\143\152", [58438]="\229\176\148", [58439]="\229\191\171",
  [58440]="l", [58441]="\228\184\170", [58442]="\232\175\180", [58443]="\229\176\145",
  [58444]="\232\137\178", [58445]="\233\135\140", [58446]="\229\174\137", [58447]="\232\138\177",
  [58448]="\232\191\156", [58449]="7", [58450]="\233\154\190", [58451]="\229\184\136",
  [58452]="\230\148\190", [58453]="t", [58454]="\230\138\165", [58455]="\232\174\164",
  [58456]="\233\157\162", [58457]="\233\129\147", [58458]="S", [58460]="\229\133\139",
  [58461]="\229\156\176", [58462]="\229\186\166", [58463]="\226\148\131", [58464]="\229\165\189",
  [58465]="\230\156\186", [58466]="U", [58467]="\230\176\145", [58468]="\229\134\153",
  [58469]="\230\138\138", [58470]="\228\184\135", [58471]="\229\144\140", [58472]="\230\176\180",
  [58473]="\230\150\176", [58474]="\230\178\161", [58475]="\228\185\166", [58476]="\231\148\181",
  [58477]="\229\144\131", [58478]="\229\131\143", [58479]="\230\150\175", [58480]="5",
  [58481]="\228\184\186", [58482]="y", [58483]="\231\153\189", [58484]="\229\135\160",
  [58485]="\230\151\165", [58486]="\230\149\153", [58487]="\231\156\139", [58488]="\228\189\134",
  [58489]="\231\172\172", [58490]="\229\138\160", [58491]="\229\128\153", [58492]="\228\189\156",
  [58493]="\228\184\138", [58494]="\230\139\137", [58495]="\228\189\143", [58496]="\230\156\137",
  [58497]="\230\179\149", [58498]="r", [58499]="\228\186\139", [58500]="\229\186\148",
  [58501]="\228\189\141", [58502]="\229\136\169", [58503]="\228\189\160", [58504]="\229\163\176",
  [58505]="\232\186\171", [58506]="\229\155\189", [58507]="\233\151\174", [58508]="\233\169\172",
  [58509]="\229\165\179", [58510]="\228\187\150", [58511]="Y", [58512]="\230\175\148",
  [58513]="\231\136\182", [58514]="x", [58515]="A", [58516]="H",
  [58517]="N", [58518]="s", [58519]="X", [58520]="\232\190\185",
  [58521]="\231\190\142", [58522]="\229\175\185", [58523]="\230\137\128", [58524]="\233\135\145",
  [58525]="\230\180\187", [58526]="\229\155\158", [58527]="\230\132\143", [58528]="\229\136\176",
  [58529]="z", [58530]="\228\187\142", [58531]="j", [58532]="\231\159\165",
  [58533]="\229\143\136", [58534]="\229\134\133", [58535]="\229\155\160", [58536]="\231\130\185",
  [58537]="Q", [58538]="\228\184\137", [58539]="\229\174\154", [58540]="8",
  [58541]="R", [58542]="b", [58543]="\230\173\163", [58544]="\230\136\150",
  [58545]="\229\164\171", [58546]="\229\144\145", [58547]="\229\190\183", [58548]="\229\144\172",
  [58549]="\230\155\180", [58551]="\229\190\151", [58552]="\229\145\138", [58553]="\229\185\182",
  [58554]="\230\156\172", [58555]="q", [58556]="\232\191\135", [58557]="\232\174\176",
  [58558]="L", [58559]="\232\174\169", [58560]="\230\137\147", [58561]="f",
  [58562]="\228\186\186", [58563]="\229\176\177", [58564]="\232\128\133", [58565]="\229\142\187",
  [58566]="\229\142\159", [58567]="\230\187\161", [58568]="\228\189\147", [58569]="\229\129\154",
  [58570]="\231\187\143", [58571]="K", [58572]="\232\181\176", [58573]="\229\166\130",
  [58574]="\229\173\169", [58575]="c", [58576]="G", [58577]="\231\187\153",
  [58578]="\228\189\191", [58579]="\231\137\169", [58581]="\230\156\128", [58582]="\231\172\145",
  [58583]="\233\131\168", [58585]="\229\145\152", [58586]="\231\173\137", [58587]="\229\143\151",
  [58588]="k", [58589]="\232\161\140", [58590]="\228\184\128", [58591]="\230\157\161",
  [58592]="\230\158\156", [58593]="\229\138\168", [58594]="\229\133\137", [58595]="\233\151\168",
  [58596]="\229\164\180", [58597]="\232\167\129", [58598]="\229\190\128", [58599]="\232\135\170",
  [58600]="\232\167\163", [58601]="\230\136\144", [58602]="\229\164\132", [58603]="\229\164\169",
  [58604]="\232\131\189", [58605]="\228\186\142", [58606]="\229\144\141", [58607]="\229\133\182",
  [58608]="\229\143\145", [58609]="\230\128\187", [58610]="\230\175\141", [58611]="\231\154\132",
  [58612]="\230\173\187", [58613]="\230\137\139", [58614]="\229\133\165", [58615]="\232\183\175",
  [58616]="\232\191\155", [58617]="\229\191\131", [58618]="\230\157\165", [58619]="h",
  [58620]="\230\151\182", [58621]="\229\138\155", [58622]="\229\164\154", [58623]="\229\188\128",
  [58624]="\229\183\178", [58625]="\232\174\184", [58626]="d", [58627]="\232\135\179",
  [58628]="\231\148\177", [58629]="\229\190\136", [58630]="\231\149\140", [58631]="n",
  [58632]="\229\176\143", [58633]="\228\184\142", [58634]="Z", [58635]="\230\131\179",
  [58636]="\228\187\163", [58637]="\228\185\136", [58638]="\229\136\134", [58639]="\231\148\159",
  [58640]="\229\143\163", [58641]="\229\134\141", [58642]="\229\166\136", [58643]="\230\156\155",
  [58644]="\230\172\161", [58645]="\232\165\191", [58646]="\233\163\142", [58647]="\231\167\141",
  [58648]="\229\184\166", [58649]="J", [58651]="\229\174\158", [58652]="\230\131\133",
  [58653]="\230\137\141", [58654]="\232\191\153", [58656]="E", [58657]="\230\136\145",
  [58658]="\231\165\158", [58659]="\230\160\188", [58660]="\233\149\191", [58661]="\232\167\137",
  [58662]="\233\151\180", [58663]="\229\185\180", [58664]="\231\156\188", [58665]="\230\151\160",
  [58666]="\228\184\141", [58667]="\228\186\178", [58668]="\229\133\179", [58669]="\231\187\147",
  [58670]="0", [58671]="\229\143\139", [58672]="\228\191\161", [58673]="\228\184\139",
  [58674]="\229\141\180", [58675]="\233\135\141", [58676]="\229\183\177", [58677]="\232\128\129",
  [58678]="2", [58679]="\233\159\179", [58680]="\229\173\151", [58681]="m",
  [58682]="\229\145\162", [58683]="\230\152\142", [58684]="\228\185\139", [58685]="\229\137\141",
  [58686]="\233\171\152", [58687]="P", [58688]="B", [58689]="\231\155\174",
  [58690]="\229\164\170", [58691]="e", [58692]="9", [58693]="\232\181\183",
  [58694]="\231\168\156", [58695]="\229\165\185", [58696]="\228\185\159", [58697]="W",
  [58698]="\231\148\168", [58699]="\230\150\185", [58700]="\229\173\144", [58701]="\232\139\177",
  [58702]="\230\175\143", [58703]="\231\144\134", [58704]="\228\190\191", [58705]="\229\155\155",
  [58706]="\230\149\176", [58707]="\230\156\159", [58708]="\228\184\173", [58709]="C",
  [58710]="\229\164\150", [58711]="\230\160\183", [58712]="a", [58713]="\230\181\183",
  [58714]="\228\187\172", [58715]="\228\187\187",
}

-- ══ source part: part2_translator.lua ══════════════════════════════

-- ═══════════════════════════════════════════════════════════════════════════
-- Translator core (copied from the Novel543 plugin — engine-agnostic)
-- ═══════════════════════════════════════════════════════════════════════════
-- Engine: Google's free dict endpoint (client=dict-chrome-ex) — POST with
-- repeated q params returns one translation per q, e.g. body "q=玄幻&q=都市"
-- → ["fantasy","city"]. With sl=auto the shape nests the detected source:
-- [["fantasy","zh-CN"]] — both shapes are parsed. No API key, no OAuth.
-- Request chain, each step only on the previous step's failure:
--   1. POST translate.googleapis.com/translate_a/t
--   2. POST clients5.google.com/translate_a/t
--   3. GET  translate.googleapis.com/translate_a/t (q in the URL — same shape;
--      survives middleboxes that mangle POST bodies; skipped for long chunks)
--   4. GET  clients5.google.com/translate_a/t
--   5. /translate_a/single with client=dict-chrome-ex (dj=1 JSON) — per
--      item, only the first 6 of a failed chunk; a different rate-limit pool
--      from both /t and gtx (verified live 2026-10-25 on both hosts)
--   6. MyMemory (api.mymemory.translated.net, anonymous, ~5k chars/day)
--   7. Google gtx single — per item, only the first 6 of a failed chunk
--      (blocked on some datacenter IPs but works from residential/mobile
--      networks, i.e. real devices)
-- EVERY failure path returns the original text, and every public entry point
-- is pcall-armored — browsing must never break because of the translator.

local TR_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
local TR_HOSTS = {
  "https://translate.googleapis.com",
  "https://clients5.google.com"
}
local TR_FAIL_LIMIT     = 3       -- consecutive failed batches before pass-through
local TR_RETRY_AFTER_MS = 300000  -- breaker half-open after 5 minutes (faster self-heal)

local TR_CACHE_MAX = 2000     -- cache entries (FIFO-evicted; also persisted)

local trCache      = {}       -- original → translated (survives reloads)
local trCacheCount = 0
local trRing       = {}       -- FIFO ring of cache keys (insertion order)
local trRingHead   = 1        -- next ring slot to (over)write
local trRingFill   = 0        -- live slots used
local trLoaded     = false    -- persisted cache merged into trCache yet?
local trLoadedTl   = nil      -- target language the loaded cache belongs to
local trDirty      = false    -- new entries since the last persist?
local trFailStreak = 0
local trDisabledAt = 0
local trProbeCount = 0        -- breaker tick when no clock is available

-- Fixed site vocabulary (Fanqie categories & statuses): free for English,
-- API (cached) for other languages.
local STATIC_EN = {
  ["已完结"] = "Completed",  ["完结"] = "Completed",
  ["连载中"] = "Ongoing",    ["连载"] = "Ongoing",
  ["东方仙侠"] = "Eastern Xianxia", ["仙侠"] = "Xianxia",
  ["奇幻仙侠"] = "Fantasy Xianxia", ["玄幻"] = "Xuanhuan (Eastern Fantasy)",
  ["东方玄幻"] = "Eastern Fantasy", ["都市"] = "Urban",
  ["都市日常"] = "Urban Slice of Life", ["都市高武"] = "Urban Martial Arts",
  ["历史"] = "Historical",  ["古代言情"] = "Historical Romance",
  ["现代言情"] = "Modern Romance", ["科幻"] = "Sci-Fi",
  ["悬疑"] = "Mystery",     ["灵异"] = "Supernatural",
  ["游戏"] = "Games",       ["体育"] = "Sports",
  ["军事"] = "Military",    ["轻小说"] = "Light Novel",
  ["现实"] = "Realistic",   ["成功励志"] = "Success & Inspirational",
  ["悬疑灵异"] = "Mystery & Supernatural", ["衍生同人"] = "Fanfiction",
  ["武侠"] = "Wuxia (Martial Heroes)", ["奇幻"] = "Western Fantasy",
  ["穿越"] = "Transmigration", ["重生"] = "Rebirth",
  ["系统"] = "System",      ["种田"] = "Farming",
  ["架空"] = "Alternate World", ["脑洞"] = "High Concept",
  ["末世"] = "Post-Apocalyptic", ["无限流"] = "Infinite Flow",
  ["克苏鲁"] = "Cthulhu",   ["诸天无限"] = "Multiverse"
}

local function getMode()
  local ok, v = pcall(get_preference, PREF_MODE)
  if ok and v == "translate" then return "translate" end
  return "raw"
end

local function getTl()
  local ok, v = pcall(get_preference, PREF_TLANG)
  if ok and type(v) == "string" and v ~= "" then return v end
  return "en"
end

local function trChaptersEnabled()
  local ok, v = pcall(get_preference, PREF_TR_CH)
  if ok and v == "0" then return false end
  return true -- default on
end

-- Filter label builder. Labels follow the Mode setting — they rebuild when
-- the source screen is (re)opened (the ViewModel fetches getFilterList() once
-- per catalog-screen session; the adapter itself has no cache):
--   raw mode       → "English (中文)"   (bilingual — keeps the site flavor)
--   translate mode → "English"          (English only, no Chinese counterpart)
-- Latin-only zh values collapse to the English name in both modes.
local function flLabel(en, zh)
  if getMode() == "translate" then return en end
  if zh and zh ~= "" and hasCJK(zh) then return en .. " (" .. zh .. ")" end
  return en
end

local function trActive()
  if getMode() ~= "translate" then return false end
  if trFailStreak < TR_FAIL_LIMIT then return true end
  local now = nowMs()
  if now then
    return (now - trDisabledAt) >= TR_RETRY_AFTER_MS -- half-open after 5 min
  end
  return (trProbeCount % 16) == 0 -- no clock: probe once every 16 batches
end

local function trCachePut(k, v)
  if trCache[k] == nil then
    if trRingFill >= TR_CACHE_MAX then
      -- ring full: overwrite the oldest slot (FIFO eviction)
      local oldest = trRing[trRingHead]
      if oldest ~= nil then trCache[oldest] = nil; trCacheCount = trCacheCount - 1 end
    else
      trRingFill = trRingFill + 1
    end
    trRing[trRingHead] = k
    trRingHead = trRingHead % TR_CACHE_MAX + 1
    trCacheCount = trCacheCount + 1
  end
  trCache[k] = v
  trDirty = true
end

-- One-time merge of the persisted cache into trCache. In the app the
-- preference store survives plugin reloads — the whole point: an update
-- check that re-opens the plugin finds the book's TOC translations already
-- cached and does zero API calls. Keyed per target language (switching
-- en → es starts a fresh cache instead of serving stale translations).
-- pcall-armored everywhere; a corrupt or foreign blob is simply ignored.
local function trCacheLoad()
  local tl = getTl()
  if trLoaded then
    if tl == trLoadedTl then return end
    -- language switched mid-session: drop everything, reload under tl
    trCache, trCacheCount = {}, 0
    trRing, trRingHead, trRingFill = {}, 1, 0
    trLoaded = false
  end
  trLoaded, trLoadedTl = true, tl
  local ok, raw = pcall(get_preference, PREF_TR_CACHE .. "_" .. tl)
  if not ok or type(raw) ~= "string" or raw == "" then return end
  local ok2, j = pcall(json_parse, raw)
  if not ok2 or type(j) ~= "table" then return end
  for k, v in pairs(j) do
    if type(k) == "string" and type(v) == "string" and #k <= 200
        and trCache[k] == nil then
      trCache[k] = v
      trCacheCount = trCacheCount + 1
    end
  end
end

-- Best-effort write-back after batches that added entries: one JSON encode
-- per batch (not per item), capped so the preference stays sane. Failures
-- are silently ignored — persistence is an optimization, never a
-- correctness requirement.
local function trCacheSave()
  if not trDirty then return end
  trDirty = false
  if trCacheCount == 0 then return end
  local ok, s = pcall(json_stringify, trCache)
  if ok and type(s) == "string" and #s < 512 * 1024 then
    pcall(set_preference, PREF_TR_CACHE .. "_" .. getTl(), s)
  end
end

-- JSON/URL-shaped strings are data, never prose: pass them through without
-- spending cache slots or API calls (belt-and-suspenders under the genre
-- fix — tag fragments that start with { or [ are junk, never chapter prose).
local function trSkippable(s)
  local c = string.sub(s, 1, 1)
  return c == "{" or c == "["
end

-- Parse the /t endpoint response. Accepted shapes (Lua 1-based):
--   {"t1","t2"}                (explicit sl)
--   {{"t1","src"},"t2","src"}} (sl=auto)
--   {"t1"}                     (single q, either sl)
-- Empty strings are VALID (Google returns "" for an empty q) — the caller
-- maps them back to the original text. Returns an array of exactly `want`
-- strings, or nil when the response is too short / malformed.
local function parseTrArray(j, want)
  if type(j) ~= "table" then return nil end
  local out = {}
  for i = 1, want do
    local e = j[i]
    local t = nil
    if type(e) == "string" then
      t = e
    elseif type(e) == "table" then
      if type(e[1]) == "string" then t = e[1]
      elseif type(e[1]) == "table" and type(e[1][1]) == "string" then t = e[1][1] end
    end
    if t == nil then return nil end
    out[i] = t
  end
  return out
end

-- GET variant of the /t endpoint with q params in the URL — same response
-- shape as POST. Splits the chunk into groups that keep the URL under
-- ~1400 chars (an 18-title Chinese page encodes to ~2k chars, over both
-- conservative URL limits and the old hard cap — splitting keeps the GET
-- fallback usable for real pages instead of silently skipping it).
-- Returns a full-length array (originals for empty slots), or nil on failure.
local function trGetChunk(host, texts, sl, tl)
  local out = {}
  local i = 1
  while i <= #texts do
    local group, encLen = {}, 0
    while i <= #texts do
      local enc = "q=" .. url_encode(texts[i])
      if encLen + #enc + 1 > 1400 and #group > 0 then break end
      group[#group + 1] = texts[i]
      encLen = encLen + #enc + 1
      i = i + 1
    end
    local qs = {}
    for _, t in ipairs(group) do qs[#qs + 1] = "q=" .. url_encode(t) end
    local url = host .. "/translate_a/t?client=dict-chrome-ex&sl=" .. sl
      .. "&tl=" .. url_encode(tl) .. "&" .. table.concat(qs, "&")
    local r = http_get(url, { headers = { ["User-Agent"] = TR_UA } })
    if not (r and r.success and type(r.body) == "string"
            and string.sub(r.body, 1, 1) == "[") then return nil end
    local res = parseTrArray(json_parse(r.body), #group)
    if not res then return nil end
    for k = 1, #group do
      local v = res[k]
      if v == nil or v == "" then v = group[k] end
      out[#out + 1] = v
    end
  end
  return out
end

-- Steps 1-4 of the request chain: Google dict endpoint, POST then GET, on
-- both hosts. Returns an array of #texts strings, or nil.
local function trRequestGoogle(texts, sl, tl)
  local qs = {}
  for _, t in ipairs(texts) do qs[#qs + 1] = "q=" .. url_encode(t) end
  local qstr = table.concat(qs, "&")
  for _, host in ipairs(TR_HOSTS) do
    local url = host .. "/translate_a/t?client=dict-chrome-ex&sl=" .. sl .. "&tl=" .. url_encode(tl)
    -- POST (q params in the body)
    local r = http_post(url, qstr, {
      headers = {
        ["Content-Type"] = "application/x-www-form-urlencoded",
        ["User-Agent"]   = TR_UA
      }
    })
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "[" then
      local res = parseTrArray(json_parse(r.body), #texts)
      if res then return res end
    end
    -- GET (q params in the URL, auto-split for length)
    local res = trGetChunk(host, texts, sl, tl)
    if res then return res end
  end
  return nil
end

-- Step 6: classic gtx single endpoint — one text per request. Blocked from
-- some datacenter IPs but works from residential/mobile networks (i.e. real
-- devices), so it is the last Google resort before giving up on an item.
-- Response: [[["translation","original",...],...],...] — take j[1][1][1].
local function trGtxSingle(text, tl)
  local url = "https://translate.googleapis.com/translate_a/single"
    .. "?client=gtx&sl=auto&tl=" .. url_encode(tl)
    .. "&dt=t&q=" .. url_encode(text)
  local r = http_get(url, { headers = { ["User-Agent"] = TR_UA } })
  if r and r.success and type(r.body) == "string"
     and string.sub(r.body, 1, 1) == "[" then
    local j = json_parse(r.body)
    if type(j) == "table" and type(j[1]) == "table" and type(j[1][1]) == "table"
       and type(j[1][1][1]) == "string" then
      return j[1][1][1]
    end
  end
  return nil
end

-- Step: /translate_a/single with the dict-chrome-ex client (dj=1 JSON) —
-- per item, one text per request. This client class sits in a DIFFERENT
-- rate-limit pool from both the /t batch endpoint and gtx: on 2026-10-25,
-- while gtx answered with Google's "Sorry…" block page, this endpoint kept
-- returning 200 on both hosts. Concatenates every sentences[].trans segment
-- (long inputs come back split). Tried BEFORE MyMemory and gtx. Returns the
-- translation or nil.
local function trSingleDict(text, tl)
  for _, host in ipairs(TR_HOSTS) do
    local url = host .. "/translate_a/single?client=dict-chrome-ex&dt=t&dj=1"
      .. "&sl=zh-CN&tl=" .. url_encode(tl) .. "&q=" .. url_encode(text)
    local r = http_get(url, { headers = { ["User-Agent"] = TR_UA } })
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "{" then
      local j = json_parse(r.body)
      if type(j) == "table" and type(j.sentences) == "table" then
        local acc = {}
        for _, sn in ipairs(j.sentences) do
          if type(sn) == "table" and type(sn.trans) == "string" then
            acc[#acc + 1] = sn.trans
          end
        end
        local out = table.concat(acc, "")
        if out ~= "" then return out end
      end
    end
  end
  return nil
end

-- MyMemory fallback — per-item GET, short texts only (anonymous daily quota).
-- Returns an array of #texts entries (originals where an item failed), or
-- NIL when nothing at all was translated — the caller treats nil as a real
-- failure (circuit-breaker tick + gtx rescue). Returning a full array of
-- originals here would make every batch look "successful" and the breaker
-- would never trip.
local function trChunkMyMemory(texts, tl)
  local out = {}
  local any = false
  for i, t in ipairs(texts) do
    out[i] = t
    if #t <= 300 then
      local url = "https://api.mymemory.translated.net/get?q=" .. url_encode(t)
                   .. "&langpair=zh|" .. url_encode(tl)
      local r = http_get(url, { headers = { ["User-Agent"] = TR_UA } })
      if r and r.success and type(r.body) == "string"
         and string.sub(r.body, 1, 1) == "{" then
        local j = json_parse(r.body)
        if type(j) == "table" and type(j.responseData) == "table"
           and type(j.responseData.translatedText) == "string" then
          local tr = j.responseData.translatedText
          if tr ~= "" and tr ~= t and string.find(tr, "MYMEMORY WARNING") == nil then
            out[i] = tr
            any = true
          end
        end
      end
    end
  end
  if not any then return nil end
  return out
end

-- Translate an array of strings; ALWAYS returns an array of the same length
-- (failed/uncached items pass through unchanged). pcall-armored: a Lua error
-- anywhere inside (old app build, changed API shape, anything) degrades to
-- the original texts instead of failing the page.
local function translateBatchImpl(texts)
  local n = #texts
  if n == 0 then return texts end
  if not trActive() then
    trProbeCount = trProbeCount + 1 -- breaker tick (also the no-clock probe)
    return texts
  end

  trCacheLoad()

  -- cache pass
  local out, pending, pIdx = {}, {}, {}
  for i = 1, n do
    local t = texts[i]
    if trSkippable(t) then
      out[i] = t -- data, not prose — never translate, never cache
    else
      local c = trCache[t]
      if c ~= nil then out[i] = c
      else pending[#pending + 1] = t; pIdx[#pIdx + 1] = i end
    end
  end
  if #pending == 0 then return out end

  -- chunked requests: ≤40 items and ≤3000 chars per chunk
  local CHUNK_MAX = 40
  local s = 1
  while s <= #pending do
    local chunk, chars = {}, 0
    while s + #chunk <= #pending and #chunk < CHUNK_MAX do
      local t = pending[s + #chunk]
      if chars + #t > 3000 and #chunk > 0 then break end
      chunk[#chunk + 1] = t
      chars = chars + #t
    end
    local base = s
    s = s + #chunk

    local tl = getTl()
    local res = trRequestGoogle(chunk, "zh-CN", tl)
    local usedFallback = false
    if not res then
      res = trChunkMyMemory(chunk, tl)
      usedFallback = true
    end
    if res and #res == #chunk then
      if not usedFallback then trFailStreak = 0 end -- full success resets the breaker
      for k = 1, #chunk do
        local v = res[k]
        if v == nil or v == "" then v = chunk[k] end -- empty result → original
        out[pIdx[base + k - 1]] = v
        trCachePut(chunk[k], v)
      end
    else
      -- Last resort: per-item gtx single for the first items of the chunk
      -- (covers 1-item calls fully; caps the worst-case latency for pages).
      local anyOk = false
      local cap = #chunk
      if cap > 6 then cap = 6 end
      for k = 1, cap do
        local v = nil
        if #chunk[k] <= 400 then v = trSingleDict(chunk[k], tl) end
        if not v and #chunk[k] <= 400 then v = trGtxSingle(chunk[k], tl) end
        if v and v ~= "" then
          out[pIdx[base + k - 1]] = v
          trCachePut(chunk[k], v)
          anyOk = true
        else
          out[pIdx[base + k - 1]] = chunk[k] -- pass-through on failure
        end
      end
      for k = cap + 1, #chunk do
        out[pIdx[base + k - 1]] = chunk[k]
      end
      if not anyOk then
        trFailStreak = trFailStreak + 1
        if trFailStreak >= TR_FAIL_LIMIT then
          trDisabledAt = nowMs() or 0
          log_info("fanqietc: translator disabled for 5 min (3 failed batches)")
        end
      end
    end
  end
  return out
end

local function translateBatch(texts)
  if type(texts) ~= "table" then return texts end
  local ok, res = pcall(translateBatchImpl, texts)
  trCacheSave() -- persist whatever landed, even on a partial failure
  if ok and type(res) == "table" and #res == #texts then return res end
  if not ok then log_info("fanqietc: translator error: " .. tostring(res)) end
  return texts
end

-- Translate a single string (cached; original on failure).
local function translateOne(text)
  if type(text) ~= "string" or text == "" or not trActive() then return text end
  if trSkippable(text) then return text end
  trCacheLoad()
  local c = trCache[text]
  if c ~= nil then return c end
  local r = translateBatch({ text })
  return r[1] or text
end

-- Fixed site vocabulary: free for English, API (cached) for other languages.
local function translateVocab(text)
  if type(text) ~= "string" or text == "" then return text end
  if not trActive() then return text end
  if getTl() == "en" and STATIC_EN[text] then return STATIC_EN[text] end
  return translateOne(text)
end

-- Reverse direction for search: user-language query → Chinese.
-- sl=auto → response nests detected source, parseTrArray handles it.
local function translateQueryToZh(query, tl)
  if not trActive() then return nil end
  local ok, res = pcall(trRequestGoogle, { query }, "auto", tl)
  if ok and type(res) == "table" and res[1] and res[1] ~= query then return res[1] end
  return nil
end

-- ══ source part: part3_official.lua ══════════════════════════════

-- ═══════════════════════════════════════════════════════════════════════════
-- Official-site layer — fanqienovel.com SSR state, PUA font decoding,
-- the mirror backend (search + locked-chapter fallback)
-- ═══════════════════════════════════════════════════════════════════════════

local BROWSER_HEADERS = {
  ["User-Agent"]      = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " ..
                       "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
  ["Accept"]          = "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
  ["Accept-Language"] = "zh-CN,zh;q=0.9,en;q=0.8"
}

-- ── PUA font decoding ────────────────────────────────────────────────────────
-- PUA codepoints U+E000–U+F8FF encode as UTF-8 lead bytes 0xEE (E000–EFFF)
-- and 0xEF (F000–F8FF, mixed with real chars ≥ F900). Walk the string byte-
-- wise; 3-byte PUA sequences are replaced through PUA_MAP, everything else
-- (ASCII, hanzi, punctuation) is copied verbatim.

local function decodePua(s)
  if type(s) ~= "string" or s == "" then return s end
  -- fast path: nothing in the PUA lead-byte range
  if not string.find(s, "\238") and not string.find(s, "\239") then return s end
  local out, i, n = {}, 1, #s
  while i <= n do
    local b = string.byte(s, i)
    if b == 238 or b == 239 then -- 0xEE / 0xEF
      local b2, b3 = string.byte(s, i + 1), string.byte(s, i + 2)
      if b2 and b3 then
        local cp = (b % 16) * 4096 + (b2 % 64) * 64 + (b3 % 64)
        local rep = PUA_MAP[cp]
        if rep then
          out[#out + 1] = rep
        else
          out[#out + 1] = string.sub(s, i, i + 2) -- unmapped PUA: keep as-is
        end
        i = i + 3
      else -- truncated tail
        out[#out + 1] = string.sub(s, i)
        break
      end
    else
      out[#out + 1] = string.sub(s, i, i) -- non-PUA bytes pass through
      i = i + 1
    end
  end
  return table.concat(out)
end

-- Decode every text field the UI shows (titles, abstracts, authors…).
local function dt(s)
  local d = decodePua(s)
  if d ~= s then return d end
  return s
end

-- ── HTML entities (chapter bodies occasionally carry them) ──────────────────
local function htmlUnescape(s)
  if type(s) ~= "string" or string.find(s, "&", 1, true) == nil then return s end
  s = string.gsub(s, "&amp;", "&")
  s = string.gsub(s, "&lt;", "<")
  s = string.gsub(s, "&gt;", ">")
  s = string.gsub(s, "&quot;", "\"")
  s = string.gsub(s, "&#39;", "'")
  s = string.gsub(s, "&nbsp;", " ")
  return s
end

-- ── State extraction — multi-anchor, self-healing (v1.1.0) ───────────────────
-- The state is a JSON object embedded in a <script>. A string-aware
-- balanced-brace scanner finds its exact end (img placeholders inside
-- content strings contain braces, so brace-counting alone is NOT safe).
-- Pattern-driven find() calls keep this fast even on 1.7 MB book pages.
--
-- v1.1.0 (Gemini ① "embedded JSON first" + ① fallback chains): the state is
-- no longer bound to the single literal "__INITIAL_STATE__=" with "{" glued
-- to it. Anchors tolerate spacing/assignment variants and the Next.js
-- __NEXT_DATA__ blob; when no anchor hits, inline <script> blocks are swept
-- for the largest state-shaped JSON object (cheap text pre-filter before any
-- parse — at most 24 blocks are looked at). lastStatePath records which path
-- served the last parse (⚡ Self-Test surfaces it).
local lastStatePath = "none"

local STATE_ANCHORS = { "__INITIAL_STATE__", "__NEXT_DATA__" }

-- Balanced-brace JSON object span starting at `start` (must point at "{").
-- String-aware; identical algorithm to the proven v1.0.0 scanner.
local function jsonSpanAt(s, start)
  if string.sub(s, start, start) ~= "{" then return nil end
  local depth, i, n = 1, start + 1, #s
  while true do
    local p, e, c = string.find(s, "([{}\"])", i)
    if not p then return nil end
    if c == '"' then
      -- scan to the closing quote, honoring backslash escapes
      local j = e + 1
      while true do
        local q, _, qc = string.find(s, "([\"\\])", j)
        if not q then return nil end
        if qc == "\\" then
          j = q + 2
        else -- real closing quote
          i = q + 1
          break
        end
      end
    elseif c == "{" then
      depth = depth + 1
      i = e + 1
    else -- "}"
      depth = depth - 1
      if depth == 0 then
        return string.sub(s, start, e)
      end
      i = e + 1
    end
  end
end

-- Candidate JSON blobs best-first: { json = <string>, via = "anchor"|"script sweep" }
local function stateJsonCandidates(html)
  local out = {}
  if type(html) ~= "string" or html == "" then return out end
  for _, a in ipairs(STATE_ANCHORS) do
    local p = string.find(html, a, 1, true)
    if p then
      local brace = string.find(html, "{", p + #a, true)
      if brace then
        local span = jsonSpanAt(html, brace)
        if span then
          out[#out + 1] = { json = span, via = "anchor" }
          break
        end
      end
    end
  end
  if #out == 0 then
    -- last resort: sweep inline <script> bodies for state-shaped JSON
    -- objects. Text pre-filter ("page"/"reader"/"common" markers) keeps the
    -- parse count near zero; budget 24 blocks keeps the walk bounded. Up to
    -- 3 largest candidates are offered (largest first) — parseStateHtml
    -- takes the first one that parses AND validates as a state.
    local pos, blocks, spans = 1, 0, {}
    while blocks < 24 do
      local so = string.find(html, "<script", pos, true)
      if not so then break end
      local gt = string.find(html, ">", so, true)
      if not gt then break end
      local close = string.find(html, "</script>", gt + 1, true)
      if not close then break end
      blocks = blocks + 1
      local body = string.sub(html, gt + 1, close - 1)
      if #body > 500 and (string.find(body, '"page"', 1, true)
          or string.find(body, '"reader"', 1, true)
          or string.find(body, '"common"', 1, true)) then
        local brace = string.find(body, "{", 1, true)
        local span = brace and jsonSpanAt(body, brace)
        if span then spans[#spans + 1] = span end
      end
      pos = close + 9
    end
    table.sort(spans, function(a, b) return #a > #b end)
    for i = 1, math.min(#spans, 3) do
      out[#out + 1] = { json = spans[i], via = "script sweep" }
    end
  end
  return out
end

-- Extract + parse a page's state in one step. Some pages embed the JS value
-- `undefined` (not valid JSON) — normalized to null before parsing. The
-- first candidate that parses wins; the sweep candidate additionally must
-- look like a state (carries common/page/reader/home/rank as TABLES — an
-- analytics blob with `"page":"/home"` as a string cannot pose as one) so a
-- stray ld+json blob can never pass either.
local function parseStateHtml(html)
  local candidates = stateJsonCandidates(html)
  for ci = 1, #candidates do
    local js = candidates[ci].json
    if string.find(js, "undefined", 1, true) then
      js = string.gsub(js, "undefined", "null")
    end
    local ok, j = pcall(json_parse, js)
    if ok and type(j) == "table" then
      if candidates[ci].via == "anchor"
         or type(j.common) == "table" or type(j.page) == "table"
         or type(j.reader) == "table" or type(j.home) == "table"
         or type(j.rank) == "table" then
        lastStatePath = candidates[ci].via
        return j
      end
    end
  end
  return nil
end

-- ── Bounded state walk (v1.1.0 scored discovery) ─────────────────────────────
-- Cycle-safe depth-first walk over a decoded state table. Budget 600 tables,
-- depth 5: the real state carries a few hundred nodes; a hostile/pathological
-- page cannot turn this into a hang.
local function walkState(root, visit)
  if type(root) ~= "table" then return end
  local seen, budget = {}, 600
  local function rec(t, path, depth)
    if budget <= 0 or depth > 5 or seen[t] then return end
    seen[t] = true
    budget = budget - 1
    visit(t, path)
    if budget <= 0 then return end
    for k, v in pairs(t) do
      if type(v) == "table" then rec(v, path .. "." .. tostring(k), depth + 1) end
    end
  end
  rec(root, "", 0)
end

-- ── Page fetching (cached) ───────────────────────────────────────────────────

local function fetchSitePage(path, noCache)
  local key = "GET " .. path
  if not noCache then
    local c = cacheGet(key, PAGE_TTL_MS)
    if c ~= nil then return c end
    -- v1.0.7: a failed/unparseable page is negatively cached for 60 s. The
    -- book screen calls seven detail getters in a row; without this marker
    -- each one re-paid the full two-attempt HTML fetch (slow page, wall,
    -- dead network) before the mirror fallback answered.
    if cacheGet("FNEG " .. key, NEG_TTL_MS) == false then return nil end
  end
  local st
  for attempt = 1, 2 do
    local r = http_get(SITE .. path, { headers = BROWSER_HEADERS })
    if r and r.success and type(r.body) == "string" and r.body ~= "" then
      st = parseStateHtml(r.body)
    else
      st = nil
    end
    if st then break end
    -- failed or unparseable (connection blip, momentary rate limit, truncated
    -- body): one retry after a short pause, then give up with nil
    if attempt == 1 then pcall(sleep, 400) end
  end
  -- cache only valid states; failures get the 60 s negative marker above
  if st and not noCache then
    cachePut(key, st)
  elseif not st and not noCache then
    cachePut("FNEG " .. key, false)
  end
  return st
end

-- Book-meta anchoring (v1.1.0, Gemini ② "anchor on content/attributes, not
-- layout"): the detail getters read the st.page table. While that path is
-- healthy it is returned as-is (zero cost). When page.bookName comes back
-- empty/missing (blank shell page, moved/renamed meta table), the state is
-- walked and the meta table is found by SHAPE — a non-empty bookName together
-- with abstract/description and chapter-list presence — instead of serving a
-- blank shell. A nil return also lets bookMeta() fall through to the
-- mirror-detail fallback honestly.
local function pageMetaFromState(st)
  if type(st) ~= "table" then return nil end
  local pg = st.page
  if type(pg) == "table" and type(pg.bookName) == "string" and pg.bookName ~= "" then
    return pg
  end
  local best, bestScore = nil, 0
  walkState(st, function(t, path)
    local bn = t.bookName or t.book_name
    if type(bn) == "string" and bn ~= "" then
      local s = 2
      if type(t.abstract) == "string" and t.abstract ~= "" then s = s + 2 end
      if type(t.description) == "string" and t.description ~= "" then s = s + 2 end
      if type(t.chapterListWithVolume) == "table" or type(t.chapterList) == "table" then
        s = s + 2
      end
      if type(path) == "string" and string.find(path, "page", 1, true) then
        s = s + 1
      end
      if s > bestScore then best, bestScore = t, s end
    end
  end)
  return best
end

-- Book page state (metadata + full TOC in ONE request).
local function fetchBookState(bookId)
  if type(bookId) ~= "string" or bookId == "" then return nil end
  return pageMetaFromState(fetchSitePage("/page/" .. bookId))
end

-- ── TOC discovery — three layers (v1.1.0, Gemini ① fallback chains) ──────────
-- A chapter row carries a numeric itemId (camelCase page state, snake_case
-- mirror/directory shapes) and a title.
local function chapterItemIdOf(ch)
  if type(ch) ~= "table" then return nil end
  local id = ch.itemId or ch.item_id
  if type(id) == "string" and string.find(id, "^%d+$") then return id end
  return nil
end

local function chapterRowOf(ch)
  local id = chapterItemIdOf(ch)
  if not id then return nil end
  return { itemId = id, title = tostring(ch.title or id) }
end

local function flattenVolumeRows(vols)
  local items = {}
  if type(vols) ~= "table" then return items end
  for vi = 1, #vols do
    local vol = vols[vi]
    if type(vol) == "table" then
      for ci = 1, #vol do
        local row = chapterRowOf(vol[ci])
        if row then items[#items + 1] = row end
      end
    end
  end
  return items
end

local function flattenFlatRows(arr)
  local items = {}
  if type(arr) ~= "table" then return items end
  for i = 1, #arr do
    local row = chapterRowOf(arr[i])
    if row then items[#items + 1] = row end
  end
  return items
end

-- Shape search: the largest array anywhere under `pg` whose rows look like
-- chapter rows (numeric itemId + title). Sampled (first 40 rows, ≥3 hits,
-- ≥50% hit rate) before the full flatten — a real TOC is by far the biggest
-- such array, found by shape and never by one exact key path.
local function tocByShape(pg)
  local best, bestN = nil, 0
  walkState(pg, function(t)
    local n = type(t) == "table" and #t or 0
    if n < 3 or n <= bestN then return end
    local hit = 0
    local checked = math.min(n, 40)
    for i = 1, checked do
      if chapterItemIdOf(t[i]) then hit = hit + 1 end
    end
    if hit >= 3 and hit * 2 >= checked then
      local items = flattenFlatRows(t)
      if #items > bestN then best, bestN = items, #items end
    end
  end)
  if bestN > 0 then return best end
  return nil
end

-- TOC from a book state:
--   1. chapterListWithVolume (array of volumes, each an array of rows) —
--      order-preserving flatten, as before
--   2. flat chapterList (same row shape, no volumes)
--   3. shape search anywhere in the state (site moved/renamed the list)
local function tocFromBookState(pg)
  if type(pg) ~= "table" then return nil end
  local items = flattenVolumeRows(pg.chapterListWithVolume)
  if #items > 0 then return items end
  items = flattenFlatRows(pg.chapterList)
  if #items > 0 then return items end
  return tocByShape(pg)
end

-- TOC fallback: /api/reader/directory/detail?bookId=… (pure JSON endpoint,
-- same chapterListWithVolume shape). Used when the book page state carries
-- no directory (rare server-side fetch misses).
local function fetchDirectoryApi(bookId)
  local key = "DIR " .. bookId
  local c = cacheGet(key, PAGE_TTL_MS)
  if c ~= nil then return c end
  local r = http_get(SITE .. "/api/reader/directory/detail?bookId=" .. url_encode(bookId),
                     { headers = BROWSER_HEADERS })
  local items
  if r and r.success and type(r.body) == "string"
     and string.sub(r.body, 1, 1) == "{" then
    local ok, j = pcall(json_parse, r.body)
    if ok and type(j) == "table" and type(j.data) == "table" then
      items = tocFromBookState(j.data)
    end
  end
  if items then cachePut(key, items) end
  return items
end

-- Reader page state — chapterData carries the chapter text.
--
-- v1.1.0 scored discovery (Gemini ③ fingerprint scoring + ② content
-- anchoring): the primary st.reader.chapterData path is unchanged and free;
-- st.preview.chapterData (the /preview/ page variant) is the second layer;
-- on a miss the state is walked and candidate tables are scored by CONTENT
-- SHAPE — a ≥10-digit numeric itemId (+3), a ≥50-char "</p>"-shaped content
-- blob (+4), a title (+2), chapterWordNumber (+1), a reader-ish path (+1).
-- Threshold 6 keeps a bare TOC row (itemId+title = 5) from ever winning.
local function chapterShapeScore(t, path)
  if type(t) ~= "table" then return -1 end
  local score = 0
  local id = t.itemId or t.item_id
  if type(id) == "string" and string.find(id, "^%d+$") and #id >= 10 then
    score = score + 3
  end
  if type(t.content) == "string" and #t.content >= 50
     and string.find(t.content, "</p>", 1, true) then
    score = score + 4
  end
  if type(t.title) == "string" and t.title ~= "" then score = score + 2 end
  if t.chapterWordNumber ~= nil then score = score + 1 end
  if type(path) == "string" and string.find(path, "reader", 1, true) then
    score = score + 1
  end
  return score
end

local function chapterDataFromState(st)
  if type(st) ~= "table" then return nil end
  local rd = st.reader
  if type(rd) == "table" and type(rd.chapterData) == "table" then
    return rd.chapterData
  end
  if type(st.preview) == "table" and type(st.preview.chapterData) == "table" then
    return st.preview.chapterData
  end
  local best, bestScore = nil, 5
  walkState(st, function(t, path)
    local s = chapterShapeScore(t, path)
    if s > bestScore then best, bestScore = t, s end
  end)
  return best
end

local function fetchReaderChapter(itemId)
  if type(itemId) ~= "string" or itemId == "" then return nil end
  local r = http_get(SITE .. "/reader/" .. itemId, { headers = BROWSER_HEADERS })
  if not (r and r.success and type(r.body) == "string") then return nil end
  return chapterDataFromState(parseStateHtml(r.body))
end

-- Font check: state.common.css embeds the @font-face URL of the current
-- anti-scrape font. Returns the font file hash, or nil when absent.
local function fontHashFromState(st)
  if type(st) ~= "table" then return nil end
  local cm = st.common
  local css = type(cm) == "table" and cm.css
  if type(css) ~= "string" then return nil end
  return string.match(css, "awesome%-font/.-/([%w]+)%.woff2")
end

-- ── Chapter text from a reader chapterData ──────────────────────────────────
-- content is HTML-ish: "<p>…</p><p>…</p>" with occasional
-- "<img src="{{image_domain}}{…json…}"></img>" figures. Produces one
-- paragraph per line, PUA-decoded, entity-cleaned.

local function contentToText(content)
  if type(content) ~= "string" or content == "" then return nil end
  -- drop images (a text reader cannot show them; empty paragraphs follow)
  content = string.gsub(content, "<img[^>]*>%s*</img>", "")
  content = string.gsub(content, "<img[^>]*/?>", "")
  -- paragraph breaks → newlines; strip any remaining tags
  content = string.gsub(content, "</p>", "\n")
  content = string.gsub(content, "<[^>]+>", "")
  content = htmlUnescape(content)
  content = decodePua(content)
  local out = {}
  for _, ln in ipairs(string_split(content, "\n")) do
    ln = string_trim(ln)
    if ln ~= "" then out[#out + 1] = ln end
  end
  if #out == 0 then return nil end
  return table.concat(out, "\n")
end

-- UTF-8 CHARACTER count (Lua's # is bytes; chapterWordNumber counts chars,
-- and Chinese chars are 3 bytes each — comparing raw byte lengths against
-- the server's word count would always scream "locked").
local function utf8Len(s)
  if type(s) ~= "string" then return 0 end
  local n = 0
  for i = 1, #s do
    local b = string.byte(s, i)
    if b < 128 or b >= 192 then n = n + 1 end -- count lead bytes only
  end
  return n
end

-- Locked-preview detection. chapterData.isChapterLock is the server's own
-- flag; the length ratio (decoded chars vs chapterWordNumber) catches the
-- cases where the flag is absent but only a preview was embedded.
local function isLockedPreview(cd, text)
  if type(cd) == "table" and cd.isChapterLock == true then return true end
  if type(text) ~= "string" then return false end
  local wn = tonumber(cd and cd.chapterWordNumber or nil)
  if not wn or wn < 200 then return false end
  return utf8Len(text) < wn * 0.55
end

-- ── Mirror backend (fanqie-novel-reader) — search + locked-chapter text ─────

local function mirrorHeaders()
  return {
    ["X-API-Token"] = MIRROR_TOKEN,
    ["Origin"]      = "https://fanqietc.com",
    ["Referer"]     = "https://fanqietc.com/",
    ["User-Agent"]  = BROWSER_HEADERS["User-Agent"],
    ["Accept"]      = "application/json"
  }
end

-- Search via the mirror backend (the official site's search is client-side
-- JS only — there is no server endpoint to call). Same book-id space.
-- Returns the raw books array ({book_id, book_name, author, category,
-- thumb_url, abstract, creation_status, …} — snake_case), or nil.
local function mirrorSearch(query)
  if type(query) ~= "string" or query == "" then return nil end
  for attempt = 1, 2 do
    local r = http_get(MIRROR_API .. "/search?query=" .. url_encode(query),
                       { headers = mirrorHeaders() })
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "{" then
      local ok, j = pcall(json_parse, r.body)
      if ok and type(j) == "table" and type(j.data) == "table"
         and type(j.data.books) == "table" then
        return j.data.books
      end
    end
  end
  return nil
end

-- Full chapter text via the mirror backend (plain text, one paragraph per
-- \n — same format the FanqieTC plugin consumes). Walks MIRROR_ORDER.
local function mirrorChapterText(itemId)
  for _, mirror in ipairs(MIRROR_ORDER) do
    local url = MIRROR_API .. "/proxy?api=" .. url_encode(mirror) ..
                "&action=content&item_id=" .. url_encode(itemId)
    local r = http_get(url, { headers = mirrorHeaders() })
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "{" then
      local ok, j = pcall(json_parse, r.body)
      if ok and type(j) == "table" and type(j.data) == "table"
         and type(j.data.content) == "string" and #j.data.content > 50 then
        local lines = {}
        for _, ln in ipairs(string_split(j.data.content, "\n")) do
          ln = string_trim(ln)
          if ln ~= "" then lines[#lines + 1] = ln end
        end
        if #lines > 0 then return table.concat(lines, "\n") end
      end
    end
  end
  return nil
end

-- ── Book-screen metadata fallback (mirror JSON detail, v1.0.7) ──────────
-- Every detail getter reads the book page's __INITIAL_STATE__
-- (fetchBookState). When that ~2 MB HTML fetch fails on a device, the
-- screen lost BOTH its poster and its description (reported 2026-11-28) —
-- the chapter list has a directory-API fallback, the metadata had none.
-- The mirror backend has one:
--   GET /proxy?api=<mirror>&action=detail&book_id=…
--   → {data:{abstract, thumb_url, audio_thumb_uri, book_name, author,
--          category, tags, creation_status, last_publish_time, score,
--          word_number, content_chapter_number, …}}   (snake_case)
-- Verified live on 2026-11-28 (凡骨 probe: abstract + both cover URLs 200).
local function mirrorBookDetail(bookId)
  if type(bookId) ~= "string" or bookId == "" then return nil end
  local key = "MDTL " .. bookId
  local v = cacheGet(key, PAGE_TTL_MS)
  if type(v) == "table" then return v end
  if v == false then return nil end          -- failed < 60 s ago
  for attempt = 1, 2 do
    for _, mirror in ipairs(MIRROR_ORDER) do
      local url = MIRROR_API .. "/proxy?api=" .. url_encode(mirror) ..
                  "&action=detail&book_id=" .. url_encode(bookId)
      local r = http_get(url, { headers = mirrorHeaders() })
      if r and r.success and type(r.body) == "string"
         and string.sub(r.body, 1, 1) == "{" then
        local ok, j = pcall(json_parse, r.body)
        if ok and type(j) == "table" and type(j.data) == "table"
           and (type(j.data.book_name) == "string"
                or type(j.data.abstract) == "string") then
          cachePut(key, j.data)
          return j.data
        end
      end
    end
    if attempt == 1 then pcall(sleep, 400) end
  end
  cachePut(key, false)
  return nil
end

-- snake_case mirror book → the camelCase field names of the page state, so
-- the detail getters work unchanged on either source.
local function mirrorDetailToState(b)
  if type(b) ~= "table" then return nil end
  local cover = tostring(b.thumb_url or "")
  if cover == "" then cover = tostring(b.audio_thumb_uri or "") end
  local cat = tostring(b.category or "")
  local tags = tostring(b.tags or "")
  if cat ~= "" and tags ~= "" then cat = cat .. "," .. tags
  elseif cat == "" then cat = tags end
  return {
    bookName        = tostring(b.book_name or b.original_book_name or ""),
    author          = tostring(b.author or ""),
    abstract        = tostring(b.abstract or ""),
    thumbUri        = cover,
    thumbUrl        = cover,
    category        = cat,     -- comma string; tagsFromCategoryValue splits it
    creationStatus  = tostring(b.creation_status or ""),
    lastPublishTime = b.last_publish_time,
    chapterTotal    = b.content_chapter_number,
    wordNumber      = b.word_number,
    score           = b.score,
  }
end

-- Book-screen metadata: the HTML page state first, the mirror JSON detail
-- when the HTML fetch fails (fetchSitePage remembers failed pages for 60 s;
-- mirrorBookDetail caches both ways — so the seven getters cost at most one
-- HTML attempt chain plus one mirror walk per book per minute).
local function bookMeta(bookId)
  if type(bookId) ~= "string" or bookId == "" then return nil end
  local st = fetchBookState(bookId)
  if type(st) == "table" then return st end
  return mirrorDetailToState(mirrorBookDetail(bookId))
end

-- TOC fallback #2 (mirror): GET /proxy?action=directory&book_id=… →
-- {data:{item_data_list:[{item_id, title}, …]}} — flat, no volumes
-- (verified live: 4051 items for the probe book, 2026-11-28). Third chance
-- for the chapter list when BOTH fanqienovel.com endpoints fail.
local function mirrorDirectory(bookId)
  if type(bookId) ~= "string" or bookId == "" then return nil end
  local key = "MDIR " .. bookId
  local v = cacheGet(key, PAGE_TTL_MS)
  if type(v) == "table" then return v end
  if v == false then return nil end
  for _, mirror in ipairs(MIRROR_ORDER) do
    local url = MIRROR_API .. "/proxy?api=" .. url_encode(mirror) ..
                "&action=directory&book_id=" .. url_encode(bookId)
    local r = http_get(url, { headers = mirrorHeaders() })
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "{" then
      local ok, j = pcall(json_parse, r.body)
      if ok and type(j) == "table" and type(j.data) == "table"
         and type(j.data.item_data_list) == "table"
         and #j.data.item_data_list > 0 then
        local items = {}
        for i = 1, #j.data.item_data_list do
          local ch = j.data.item_data_list[i]
          if type(ch) == "table" and type(ch.item_id) == "string" then
            items[#items + 1] = {
              itemId = ch.item_id,
              title  = tostring(ch.title or ch.item_id)
            }
          end
        end
        if #items > 0 then
          cachePut(key, items)
          return items
        end
      end
    end
  end
  cachePut(key, false)
  return nil
end


-- Translate catalog item titles in Translator mode (batched, cache-backed).
local function translateCatalogItems(items)
  if not (trActive() and type(items) == "table" and #items > 0) then return items end
  local titles = {}
  for i = 1, #items do titles[i] = items[i].title end
  local tr = translateBatch(titles)
  for i = 1, #items do items[i].title = tr[i] end
  return items
end

-- ══ source part: part4_catalog.lua ══════════════════════════════

-- ═══════════════════════════════════════════════════════════════════════════
-- Catalog — homepage lists, rank board, search, filters, self-test
-- ═══════════════════════════════════════════════════════════════════════════

-- Browse surfaces. The homepage state carries five curated lists; the rank
-- page the official top-10. All single-page (no pagination server-side).
local SURFACES = {
  { value = "editors", list = "editorList", en = "Editors' Picks", zh = "編輯推薦" },
  { value = "weekly",  list = "weekList",   en = "Weekly Hot",     zh = "本周熱讀" },
  { value = "boys",    list = "boyList",    en = "Boys",           zh = "男生" },
  { value = "girls",   list = "girlList",   en = "Girls",          zh = "女生" },
  { value = "latest",  list = "updateList", en = "Latest Updates", zh = "最近更新" },
  { value = "rank",    list = nil,          en = "Top 10 Rank",    zh = "排行榜" },
  { value = "selftest", list = nil,         en = "⚡ Self-Test",   zh = "診斷" }
}

local currentSurface = "editors"

local function surfaceDef(v)
  for _, s in ipairs(SURFACES) do
    if s.value == v then return s end
  end
  return nil
end

-- Visible failure page (mirrors the FanqieTC plugin's pattern: an empty
-- catalog is indistinguishable from "no results" — make the state explicit).
local function failedPage(what)
  return { items = {{
    title = "⚠ FanqieNovel: " .. what .. " unavailable right now — fanqienovel.com " ..
            "did not answer. Pull-to-refresh to retry. Chapter reading keeps " ..
            "working for books already on your shelf. Live health: " ..
            "Browse → Page → ⚡ Self-Test.",
    url   = SITE .. "/",
    cover = ""
  }}, hasNext = false }
end

-- ── Cover URL normalizer ─────────────────────────────────────────────────
-- Covers arrive from three ByteDance host families, and all three break:
--   • p{N}-tt.bytecdn.cn — the app API's image host (search pages 2+).
--     Legacy CDN brand, shut down for most non-China networks: URLs still
--     answer from datacenter probes yet never load in the app → extended
--     search showed every book WITHOUT its poster. The same object store
--     is served unsigned by the global byteimg.com pool (verified live:
--     identical bytes, every template) → rewrite the host.
--   • p{N}-reading-sign.fqnovelpic.com — the mirror's SIGNED search covers
--     (x-expires ≈ 2 months): posters vanish from search history/library
--     once the signature passes, and the fqnovelpic pool itself REJECTS
--     unsigned requests (403 verified). byteimg.com serves the same
--     novel-pic objects unsigned (verified) → rewrite the host.
--   • p{N}-novel-sign.byteimg.com — the web site's SIGNED Browse/rank/
--     detail covers (x-expires ≈ 1 month). The unsigned p3-novel pool
--     serves the same object with no query → rewrite + strip.
-- After a host rewrite the x-signature/x-expires query is dropped entirely
-- (byteimg ignores it); byteimg.com URLs pass untouched when clean.
local function coverUrl(u)
  u = tostring(u or "")
  if u == "" then return "" end
  u = string.gsub(u, "^https?://[^/]*bytecdn%.cn/", "https://p6-novel.byteimg.com/")
  u = string.gsub(u, "^https?://[^/]*fqnovelpic%.com/", "https://p3-novel.byteimg.com/")
  u = string.gsub(u, "^https?://p%d+%-novel%-sign%.byteimg%.com/",
                     "https://p3-novel.byteimg.com/")
  if string.find(u, "%.byteimg%.com/") and string.find(u, "x%-signature=") then
    u = string.match(u, "^(https?://[^?#]+)") or u
  end
  return u
end

-- ── camelCase book entry (official site) → catalog item ──────────────────
local function officialBookToItem(b)
  if type(b) ~= "table" then return nil end
  local id = tostring(b.bookId or "")
  if id == "" then return nil end
  local title = dt(tostring(b.bookName or id))
  local sub = ""
  local author = dt(tostring(b.author or ""))
  if author ~= "" then sub = " · " .. author end
  -- Latest Updates entries carry the freshest chapter title — show it.
  if b.title and type(b.title) == "string" then
    local lt = dt(b.title)
    if lt ~= "" then sub = sub .. "  [" .. lt .. "]" end
  end
  return {
    title  = title .. sub,
    url    = SITE .. "/page/" .. id,
    cover  = coverUrl(b.thumbUri or ""),
    rating = nil -- the official site exposes no per-book score
  }
end

-- ── snake_case book entry (mirror search backend) → catalog item ────────────
local function mirrorBookToItem(b)
  if type(b) ~= "table" then return nil end
  local id = tostring(b.book_id or "")
  if id == "" then return nil end
  local title = dt(tostring(b.book_name or b.title or b.original_book_name or id))
  local sub = ""
  local author = dt(tostring(b.author or ""))
  if author ~= "" then sub = " · " .. author end
  local rating = nil
  if b.score and tostring(b.score) ~= "0" and tostring(b.score) ~= "" then
    rating = tostring(b.score)
  end
  local cover = coverUrl(b.thumb_url)
  if cover == "" then -- app-API entries always carry an audio_thumb_uri
    cover = coverUrl(b.thumb_uri or b.audio_thumb_uri or "")
  end
  return {
    title  = title .. sub,
    url    = SITE .. "/page/" .. id,
    cover  = cover,
    rating = rating
  }
end

local function pagedList(items, hasMore)
  translateCatalogItems(items)
  return { items = items, hasNext = hasMore == true }
end

-- ── URL / bare-id paste support ──────────────────────────────────────────────
-- Accepts fanqienovel.com/page/{id}, fanqienovel.com/reader/{id} (resolves
-- the book id through the reader state), fanqietc.com/book/{id},
-- tomatomtl.com/book/{id} (same id space), or a bare 15-20 digit id.
local function tryUrlPaste(query)
  if type(query) ~= "string" then return nil end
  local id = string.match(query, "fanqienovel%.com/page/(%d+)")
      or string.match(query, "fanqietc%.com/book/(%d+)")
      or string.match(query, "tomatomtl%.com/book/(%d+)")
      or string.match(query, "fanqienovel%.com/reader/(%d+)")
  -- bare id: Lua patterns have no {n,m} quantifier — match digits, check length
  if not id then
    local bare = string.match(query, "^%s*(%d+)%s*$")
    if bare and #bare >= 15 and #bare <= 20 then id = bare end
  end
  if not id then return nil end
  -- /reader/{id} → look up the book id via the reader state
  if string.find(query, "/reader/") and not string.match(query, "fanqienovel%.com/page/") then
    local cd = fetchReaderChapter(id)
    if type(cd) == "table" and type(cd.bookId) == "string" then
      id = cd.bookId
    end
  end
  local pg = bookMeta(id)
  if type(pg) ~= "table" then return nil end
  local item = officialBookToItem({ bookId = id, bookName = pg.bookName, author = pg.author,
                                    thumbUri = pg.thumbUri or pg.thumbUrl })
  if not item then return nil end
  return { items = { item }, hasNext = false }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ⚡ Self-Test — live diagnostics as catalog items
-- ═══════════════════════════════════════════════════════════════════════════
local function runSelfTest()
  local items = {}
  local function line(mark, label, detail)
    local d = ""
    if detail ~= nil and detail ~= "" then d = " — " .. detail end
    items[#items + 1] = { title = mark .. " " .. label .. d, url = SITE .. "/", cover = "" }
  end
  local function elapsed(t0)
    local n = nowMs()
    if t0 and n and n >= t0 then return tostring(math.floor(n - t0)) .. "ms" end
    return ""
  end

  line("⚡", "Plugin", "FanqieNovel v1.1.1 — official 番茄小说 source. If you can see this line, you are on the RIGHT source")

  -- 1. settings
  line("✓", "Settings", "mode=" .. getMode() .. ", target=" .. getTl())

  -- 2. environment helpers
  local clock = nowMs()
  line(clock and "✓" or "!", "os_time",
       clock and "available (milliseconds)" or
       "MISSING on this app build — caches degrade to unbounded")
  local j = json_parse('["a","b"]')
  local jOk = type(j) == "table" and j[1] == "a" and j[2] == "b"
  line(jOk and "✓" or "✗", "json_parse",
       jOk and "array → Lua table OK" or ("unexpected result type: " .. type(j)))

  -- 3. PUA font table sanity (offline — proves the decode table loads)
  local probe = "\238\147\179" -- U+E4F3 → 的
  local decoded = decodePua(probe)
  line(decoded == "的" and "✓" or "✗", "PUA font table",
       decoded == "的" and "362 glyphs loaded; U+E4F3 → 的 OK" or
       ("decode returned " .. tostring(decoded)))

  -- 4. rank page (SSR state parse)
  local t0 = nowMs()
  local rankState = fetchSitePage("/rank", true)
  if type(rankState) == "table" and type(rankState.rank) == "table"
     and type(rankState.rank.book_list) == "table" and #rankState.rank.book_list > 0 then
    local first = rankState.rank.book_list[1]
    line("✓", "Official site (rank)", elapsed(t0) .. " → " .. #rankState.rank.book_list ..
         " books; #" .. tostring(first.currentPos or 1) .. ": " ..
         dt(tostring(first.bookName or "?")))
  else
    line("✗", "Official site (rank)", elapsed(t0) .. " unreachable — fanqienovel.com down or blocked on this network")
  end

  -- 5. book page + TOC (one request answers both)
  local PROBE_ID = "7077516958534470656" -- 凡骨 (4051 ch — stress-tested canary)
  local t1 = nowMs()
  local pg = fetchBookState(PROBE_ID)
  if type(pg) == "table" and type(pg.bookName) == "string" then
    local toc = tocFromBookState(pg)
    line("✓", "Book page + TOC", elapsed(t1) .. " → " .. dt(pg.bookName) .. " · " ..
         tostring(pg.author or "?") .. " · " .. (toc and (#toc .. " chapters") or "TOC missing"))
    line("✓", "State extraction (v1.1.1)", "served via the " .. lastStatePath ..
         " path — multi-anchor + scored-discovery fallbacks armed")
  else
    line("✗", "Book page", elapsed(t1) .. " failed")
  end

  -- 6. chapter content + font check (official path)
  local contentOk, fontOk = false, nil
  if type(pg) == "table" then
    local toc = tocFromBookState(pg)
    if toc and toc[1] then
      local t2 = nowMs()
      local readerState = fetchSitePage("/reader/" .. toc[1].itemId, true)
      local cd = chapterDataFromState(readerState)
      local fh = fontHashFromState(readerState)
      fontOk = (fh == KNOWN_FONT_HASH)
      if fontOk == false then
        line("!", "Anti-scrape font", "site rotated the font (" .. tostring(fh) ..
             ") — the PUA table no longer matches; chapters fall back to the mirror backend")
      else
        line("✓", "Anti-scrape font", "still " .. KNOWN_FONT_HASH .. " — PUA decode valid")
      end
      local text = cd and contentToText(cd.content)
      if text and not isLockedPreview(cd, text) then
        contentOk = true
        line("✓", "Chapter content (official)", elapsed(t2) .. " → " ..
             #text .. " bytes, " .. tostring(cd and cd.title or "?"))
      elseif text then
        line("!", "Chapter content (official)", elapsed(t2) .. " → locked preview only (VIP chapter); trying mirror fallback…")
      else
        line("✗", "Chapter content (official)", elapsed(t2) .. " failed")
      end
    end
  end

  -- 7. locked-chapter fallback (mirror backend content)
  if type(pg) == "table" then
    local toc = tocFromBookState(pg)
    if toc and toc[200] then
      local t3 = nowMs()
      local full = mirrorChapterText(toc[200].itemId)
      if full then
        line("✓", "Mirror fallback (VIP ch)", elapsed(t3) .. " → " .. #full ..
             " bytes for " .. toc[200].title)
      else
        line(contentOk and "!" or "✗", "Mirror fallback (VIP ch)",
             elapsed(t3) .. " unavailable — mirror backend down; free chapters still work")
      end
    end
  end

  -- 8. mirror search backend
  local t4 = nowMs()
  local books = mirrorSearch("斗罗大陆")
  if type(books) == "table" and #books > 0 then
    line("✓", "Search backend (mirror)", elapsed(t4) .. " → " .. #books ..
         " hits for 斗罗大陆; first: " .. dt(tostring(books[1].book_name or "?")))
  else
    line("!", "Search backend (mirror)", elapsed(t4) ..
         " unavailable — browse and URL-paste still work; retry later")
  end

  -- 8b. mirror detail (book-screen metadata fallback, v1.0.7)
  local t8 = nowMs()
  local md = mirrorBookDetail(PROBE_ID)
  if type(md) == "table" and tostring(md.book_name or "") ~= "" then
    line("✓", "Mirror detail (book meta)", elapsed(t8) .. " → " ..
         dt(tostring(md.book_name)) .. " · " ..
         (tostring(md.thumb_url or md.audio_thumb_uri or "") ~= "" and "cover OK" or "NO cover"))
  else
    line("!", "Mirror detail (book meta)", elapsed(t8) ..
         " unavailable — the book screen then depends on the book-page HTML")
  end

  -- 9. translation engines (probed directly, regardless of mode)
  local tl = getTl()
  local probeWords = { "玄幻", "都市" }
  local t5 = nowMs()
  local r1 = trRequestGoogle(probeWords, "zh-CN", tl)
  line(r1 and "✓" or "✗", "Google batch (POST/GET, 2 hosts)",
       r1 and ((elapsed(t5) .. " → ") .. table.concat(r1, " / ")) or
       (elapsed(t5) .. " unreachable"))
  local t6 = nowMs()
  local r2 = trChunkMyMemory(probeWords, tl)
  local mmOk = r2 ~= nil and r2[1] ~= probeWords[1]
  line(mmOk and "✓" or "✗", "MyMemory fallback",
       mmOk and (elapsed(t6) .. " → " .. table.concat(r2, " / ")) or
       (elapsed(t6) .. " unreachable"))
  local t7 = nowMs()
  local r3 = trGtxSingle("玄幻", tl)
  line(r3 and "✓" or "✗", "Google gtx single",
       r3 and (elapsed(t7) .. " → " .. r3) or
       (elapsed(t7) .. " unreachable (fine when the batch engine works)"))

  -- 10. verdict
  if type(pg) ~= "table" then
    line("→", "Verdict", "fanqienovel.com unreachable — book screens fall back to the mirror backend; check your network (VPN/DNS) or try again later")
  elseif fontOk == false and not (type(books) == "table" and #books > 0) then
    line("→", "Verdict", "font rotated AND mirror backend down — chapters cannot be decoded right now; everything else works")
  elseif getMode() ~= "translate" then
    line("→", "Verdict", "site OK — switch Mode to Translator in this source's settings to translate, then pull-to-refresh the catalog")
  elseif r1 or mmOk or r3 then
    line("→", "Verdict", "site + translator OK — if titles still show Chinese: pull-to-refresh the catalog (already-loaded pages are not retranslated)")
  else
    line("→", "Verdict", "site OK but ALL translator engines unreachable — your network/region is blocking Google & MyMemory. Try another network or disable the VPN")
  end

  return { items = items, hasNext = false }
end

-- ── Default catalog → Editors' Picks ────────────────────────────────────────
function getCatalogList(index)
  currentSurface = "editors"
  if index > 0 then return { items = {}, hasNext = false } end
  local home = fetchSitePage("/")
  if type(home) ~= "table" or type(home.home) ~= "table" then
    return failedPage("browse lists")
  end
  local list = home.home.editorList
  if type(list) ~= "table" or #list == 0 then return failedPage("browse lists") end
  local items = {}
  for i = 1, #list do
    local it = officialBookToItem(list[i])
    if it then items[#items + 1] = it end
  end
  if #items == 0 then return failedPage("browse lists") end
  return pagedList(items)
end

-- ── Search ───────────────────────────────────────────────────────────────────
-- Official search API (pages 2+): plain GET, aid=1967, offset-paginated
-- (the mirror /search drops every pagination parameter — verified live
-- 2026-11-11). Returns the ret_data array (snake_case books, same shape
-- as the mirror) + has_more, or nil,false when both endpoints fail.
local function officialSearch(q, offset)
  if type(q) ~= "string" or q == "" then return nil, false end
  local urls = {
    SEARCH_EP_PRIMARY .. "?device_platform=android" ..
      "&parent_enterfrom=novel_channel_search.tab.&aid=" .. SEARCH_AID ..
      "&offset=" .. tostring(offset) .. "&q=" .. url_encode(q),
    SEARCH_EP_BACKUP .. "?aid=" .. SEARCH_AID ..
      "&offset=" .. tostring(offset) .. "&q=" .. url_encode(q)
  }
  for i = 1, #urls do
    local r = http_get(urls[i], { headers = {
      ["User-Agent"] = BROWSER_HEADERS["User-Agent"],
      ["Accept"]     = "application/json"
    }})
    if r and r.success and type(r.body) == "string"
       and string.sub(r.body, 1, 1) == "{" then
      local ok, j = pcall(json_parse, r.body)
      if ok and type(j) == "table" and j.code == 0
         and type(j.data) == "table" and type(j.data.ret_data) == "table" then
        return j.data.ret_data, j.data.has_more == true
      end
    end
  end
  return nil, false
end

-- Search pagination state: the query + the book ids page 1 served,
-- persisted like the translation cache (NoveLA reloads the plugin between
-- "load more" taps). Capped hard — urls only, ≤60, JSON ≤4 KB; persistence
-- is an optimization, never a correctness requirement.
-- v1.0.5 BUG FIX: the state used to store the bare 19-digit book ids. Those
-- are pure-digit strings, and both the real engine and this harness treat a
-- pure-digit LuaString as a NUMBER when JSON-encoding (LuaString.isnumber()
-- == true) — 7.6e18 is far beyond double's exact-integer range, so the ids
-- round-tripped as 7.659…E18 scientific notation and the loaded dedup set
-- matched NOTHING (search page 2 re-served page-1 books whenever the
-- official offset window overlapped the mirror's page-1 list). Storing the
-- full book URLs instead: a URL can never be mistaken for a number.
-- v1.0.6: the state is keyed by the RAW (user-typed) query — the previous
-- effective-query key made page 2+ lose its dedup set whenever the query
-- translator returned a different/nil result on the later tap (NoveLA
-- reloads the plugin between taps). The state also carries the effective
-- (translated) query used on page 1 (zh), so pages 2+ query the official
-- API with the exact same keyword instead of re-translating, and it
-- accumulates EVERY served url (page 1 AND pages 2+) so page 3 can never
-- re-serve a page-2 book. Legacy v1.0.5 states ({q=<effective>} key) no
-- longer match — at worst one load-more tap after the upgrade dedupes
-- only via the engine's own url-dedupe; the next page-1 save overwrites
-- the state with the raw-keyed format.
local SEARCH_STATE_MAX_URLS = 60

-- Merge one backend batch of raw book objects into the page's items list
-- (skips already-seen urls). Shared by the mirror and official search paths.
local function collectBooks(books, items, seen)
  if type(books) ~= "table" then return end
  for i = 1, #books do
    local it = mirrorBookToItem(books[i])
    if it and not seen[it.url] then
      seen[it.url] = true
      items[#items + 1] = it
    end
  end
end

-- ── Filtered search machinery (v1.0.9) ───────────────────────────────────────
-- Candidate-pool caps for the filter panel's secondary search (see the
-- filteredSearch flow below getCatalogSearch for the full rationale).
local SEARCH_FPOOL  = 100 -- candidate pool cap (mirror window + official walk)
local SEARCH_FSTEPS = 10  -- official batches per walk (SEARCH_FPOOL / SEARCH_PAGE)
local SEARCH_FMAX   = 50  -- max items served per apply

-- Collect RAW book tables (NOT yet mapped to items — the filter search must
-- inspect category/creation_status before mapping). Dedup by book_id; both
-- backends deliver the app-API shape, so ids are shared and the mirror's
-- page-1 window overlaps the official walk's low offsets exactly like the
-- plain-search mirror/official handoff (SEARCH_MIRROR_WIN comment).
local function poolAdd(books, pool, seen)
  if type(books) ~= "table" then return end
  for i = 1, #books do
    local b = books[i]
    local bid = type(b) == "table" and tostring(b.book_id or "") or ""
    if bid ~= "" and not seen[bid] then
      seen[bid] = true
      pool[#pool + 1] = b
    end
  end
end

-- creationStatus mapping verified against live finished/ongoing book pages
-- (2026-10-01): "0" = 已完结 Finished, "1" = 连载中 Ongoing. Search results
-- deliver it as a JSON number OR string — tostring() normalizes both; nil
-- (field absent) must stay out of both buckets.
local function fstatusZh(st)
  if st == "0" then return "完结" end
  if st == "1" then return "连载" end
  return nil
end

local function searchStateSave(rawQuery, effectiveQuery, urls, nextOff)
  -- Collect the freshest LAST SEARCH_STATE_MAX_URLS urls (pages grow
  -- 50 → 60 → 70…; the official-offset walk only ever overlaps the one or
  -- two previous pages, so when the cap bites, the OLDEST urls (deep page-1
  -- tail) are the safe ones to drop. Trimming from the front kept stale
  -- page-1 urls while dropping the newest page's urls — the live audit
  -- caught page 3 re-serving a page-2 book exactly because of that.)
  local all = {}
  local n = 0
  for i = 1, #(urls or {}) do
    local u = tostring(urls[i] or "")
    if string.match(u, "/page/%d+$") then
      n = n + 1
      all[n] = u
    end
  end
  local first = 1
  if n > SEARCH_STATE_MAX_URLS then first = n - SEARCH_STATE_MAX_URLS + 1 end
  local kept = {}
  local m = 0
  for i = first, n do
    m = m + 1
    kept[m] = all[i]
  end
  if m == 0 then return end
  local ok, s = pcall(json_stringify, { q = rawQuery, zh = effectiveQuery, urls = kept, next = nextOff })
  if ok and type(s) == "string" and #s <= 4096 then
    pcall(set_preference, PREF_SEARCH_STATE, s)
  end
end

-- Returns { seen = {url=true,…}, zh = effectiveQuery|nil } for this RAW
-- query, or nil when the stored state belongs to a different query (or is
-- absent/corrupt) — no dedup then, and pages 2+ fall back to re-translating
-- the query. Accepts the legacy {ids=[…]} format too (its bare-digit ids
-- round-tripped as doubles; string-valued entries still resolve, numeric
-- garbage is skipped — the next page-1 save overwrites the state with urls
-- anyway).
local function searchStateLoad(rawQuery)
  local ok, raw = pcall(get_preference, PREF_SEARCH_STATE)
  if not ok or type(raw) ~= "string" or raw == "" then return nil end
  local ok2, j = pcall(json_parse, raw)
  if not ok2 or type(j) ~= "table" or j.q ~= rawQuery then return nil end
  local seen = {}
  if type(j.urls) == "table" then
    for _, u in ipairs(j.urls) do
      if type(u) == "string" and string.match(u, "/page/%d+$") then seen[u] = true end
    end
  elseif type(j.ids) == "table" then
    for _, id in ipairs(j.ids) do
      if type(id) == "string" and string.match(id, "^%d+$") then
        seen[SITE .. "/page/" .. id] = true
      end
    end
  else
    return nil
  end
  if next(seen) == nil then return nil end
  return { seen = seen,
           zh = type(j.zh) == "string" and j.zh ~= "" and j.zh or nil,
           next = type(j.next) == "number" and j.next > 0 and j.next or nil }
end

-- Official site search is client-side-only; queries go through the mirror
-- backend (same catalog, same ids). Pasted URLs/bare ids resolve directly.
function getCatalogSearch(index, query)
  if type(query) ~= "string" or query == "" then
    return { items = {}, hasNext = false }
  end

  -- 0. pasted URL / bare book id → open the book directly (first page only)
  if index <= 0 then
    local pasted = tryUrlPaste(query)
    if pasted then return pasted end
  end

  -- 1. translate non-Chinese queries to zh-CN (the catalog is Simplified)
  local q = query
  if trActive() and not hasCJK(query) then
    local zh = translateQueryToZh(query, "zh-CN")
    if zh then q = zh end
  end

  -- ── page 1: mirror backend (fast, ~50 hits) → official API fallback ──────
  if index <= 0 then
    local items = {}
    local seen = {}
    local page1Next = SEARCH_MIRROR_WIN
    collectBooks(mirrorSearch(q), items, seen)

    -- translated query found nothing → retry with the raw query (pinyin /
    -- English titles, author names and book ids still match server-side)
    if q ~= query and #items == 0 then
      collectBooks(mirrorSearch(query), items, seen)
      if #items > 0 then q = query end
    end

    -- mirror down/empty → the official ByteDance search API from offset 0
    -- (the same endpoint "load more" pages 2+ use — verified live during
    -- the 2026-11-30 mirror outage, which took search page 1 down with it
    -- while this endpoint kept answering). page1Next records where page 2
    -- must resume: the mirror window end (50) when the mirror served, else
    -- the offset after the last official batch fetched here.
    if #items == 0 then
      local nextOff = 0
      for step = 0, 4 do
        local batch, more = officialSearch(q, step * SEARCH_PAGE)
        nextOff = (step + 1) * SEARCH_PAGE
        collectBooks(batch, items, seen)
        if #items >= SEARCH_PAGE or not more then break end
      end
      if #items == 0 and q ~= query then
        for step = 0, 4 do
          local batch, more = officialSearch(query, step * SEARCH_PAGE)
          nextOff = (step + 1) * SEARCH_PAGE
          collectBooks(batch, items, seen)
          if #items >= SEARCH_PAGE or not more then break end
        end
        if #items > 0 then q = query end
      end
      page1Next = nextOff
    end

    if #items == 0 then
      return { items = {{
        title = "⚠ FanqieNovel: no results for \"" .. query .. "\"" ..
                (q ~= query and (" (tried \"" .. q .. "\" too)") or "") ..
                " — both the mirror and the official search APIs are unreachable right now " ..
                "(Browse and pasted fanqienovel.com links keep working). " ..
                "Live health: Browse → Page → ⚡ Self-Test.",
        url   = SITE .. "/",
        cover = ""
      }}, hasNext = false }
    end

    -- remember what page 1 served so "load more" can skip those books
    -- (keyed by the RAW query; carries the effective query, the urls and
    -- the offset page 2 resumes at)
    local served = {}
    for i = 1, #items do served[i] = tostring(items[i].url or "") end
    searchStateSave(query, q, served, page1Next)
    return pagedList(items, true)
  end

  -- ── pages 2+ ("load more"): official ByteDance search API ────────────────
  -- The mirror /search drops every pagination parameter, so deeper pages
  -- come from the offset-paginated official endpoints, starting where the
  -- mirror's page-1 window ends. Batches that land wholly on already-served
  -- books walk forward (up to 5 × 10); the served-so-far urls (page 1 AND
  -- pages 2+) come from the persisted search state, keyed by the RAW query,
  -- which also carries the effective (translated) keyword — no re-translation
  -- flake between taps. If the official API is unreachable the page
  -- ends honestly (empty, hasNext=false) — re-serving page 1 would only
  -- duplicate it.
  local st = searchStateLoad(query)
  local seen = (st and st.seen) or {}
  local q = (st and st.zh) or query
  if not (st and st.zh) and trActive() and not hasCJK(query) then
    local zh = translateQueryToZh(query, "zh-CN")
    if zh then q = zh end
  end
  -- where page 2 starts is recorded by page 1 in the state (`next`): the
  -- mirror window end (50) when the mirror served page 1, else the offset
  -- after page 1's last official batch (10, 20, …). Legacy states have no
  -- `next` and were always mirror-served, so they keep the old formula.
  local base = (st and st.next) or (SEARCH_MIRROR_WIN + (index - 1) * SEARCH_PAGE)
  local items = {}
  local hasMore = false
  local lastStep = 0
  for step = 0, 4 do
    local batch, more = officialSearch(q, base + step * SEARCH_PAGE)
    hasMore = more
    lastStep = step
    collectBooks(batch, items, seen)
    if #items >= SEARCH_PAGE or not hasMore then break end
  end

  -- raw-query retry when the translated query matched nothing here
  if q ~= query and #items == 0 then
    for step = 0, 4 do
      local batch, more = officialSearch(query, base + step * SEARCH_PAGE)
      hasMore = more
      lastStep = step
      collectBooks(batch, items, seen)
      if #items >= SEARCH_PAGE or not hasMore then break end
    end
  end

  if #items == 0 then
    return { items = {}, hasNext = false }
  end
  -- merge every url served so far (state + this page) back into the state
  -- so deeper pages can never re-serve them
  local merged = {}
  local m = 0
  for u in pairs(seen) do
    m = m + 1
    merged[m] = u
  end
  for i = 1, #items do
    m = m + 1
    merged[m] = tostring(items[i].url or "")
  end
  searchStateSave(query, q, merged, base + (lastStep + 1) * SEARCH_PAGE)
  translateCatalogItems(items)
  return { items = items, hasNext = hasMore }
end

-- ── Filtered search flow (v1.0.9 — lives in the filter panel) ────────────────
-- The app search bar sends a bare query and the reader apps render no filter
-- UI in search, while the official Fanqie app filters its results. Server-
-- side filtering does not exist on any reachable endpoint (verified live
-- 2026-12-05: creation_status/category/sort/word_count params change nothing
-- in the response), and the response itself carries no word_number with
-- score/shelf/click as placeholders/empty — so the filter search filters
-- CLIENT-SIDE over an enlarged candidate pool (mirror page-1 window ~50 +
-- official offset batches until SEARCH_FPOOL or the server runs dry). Single
-- page per apply: every apply rebuilds the pool from scratch — no persisted
-- pagination state, nothing to corrupt, pages 2+ are empty (the wtrlab
-- novel-finder filter precedent, same shape; fanqietc/oop single-page
-- catalogs, same honest hasNext=false).
local function filteredSearch(index, filters, rawQuery)
  if index > 0 then return { items = {}, hasNext = false } end

  -- translate non-Chinese queries exactly like plain search does
  local q = rawQuery
  if trActive() and not hasCJK(rawQuery) then
    local zh = translateQueryToZh(rawQuery, "zh-CN")
    if zh then q = zh end
  end

  -- 1. candidate pool: mirror window first, official walk behind it. When
  --    the mirror served, the walk starts PAST the mirror window — those
  --    books are the official API's own low offsets, so starting at 0 would
  --    spend half the walk re-learning duplicates.
  local pool, seen = {}, {}
  poolAdd(mirrorSearch(q), pool, seen)
  if #pool == 0 and q ~= rawQuery then poolAdd(mirrorSearch(rawQuery), pool, seen) end
  local walkBase = #pool > 0 and SEARCH_MIRROR_WIN or 0
  if #pool < SEARCH_FPOOL then
    for step = 0, SEARCH_FSTEPS - 1 do
      local batch, more = officialSearch(q, walkBase + step * SEARCH_PAGE)
      poolAdd(batch, pool, seen)
      if #pool >= SEARCH_FPOOL or not more then break end
    end
    if #pool == 0 and q ~= rawQuery then
      for step = 0, SEARCH_FSTEPS - 1 do
        local batch, more = officialSearch(rawQuery, walkBase + step * SEARCH_PAGE)
        poolAdd(batch, pool, seen)
        if #pool >= SEARCH_FPOOL or not more then break end
      end
      if #pool > 0 then q = rawQuery end
    end
  end

  -- 2. client-side filters. STRICT: a book whose category/creation_status
  --    is absent cannot confirm the requested family/status and is dropped
  --    — an honest empty page beats silently leaking non-matching books.
  --    Category matching is a PLAIN substring find (no patterns): the site's
  --    labels are compound (玄幻脑洞/传统玄幻/都市种田…), so the family
  --    selects survive label drift by construction.
  local wantCat = string_trim(tostring(filters["search_cat"] or "any"))
  if wantCat == "" then wantCat = "any" end
  local wantSt  = string_trim(tostring(filters["search_status"] or "any"))
  if wantSt == "" then wantSt = "any" end

  local items = {}
  for i = 1, #pool do
    local b = pool[i]
    local cat = tostring(b.category or "")
    if wantCat ~= "any" and (cat == "" or not string.find(cat, wantCat, 1, true)) then
      -- category family mismatch (or unknown category) → out
    else
      local st = b.creation_status == nil and "" or tostring(b.creation_status)
      if wantSt ~= "any" and st ~= wantSt then
        -- status mismatch (or unknown) → out
      else
        local it = mirrorBookToItem(b)
        if it then
          -- show WHY the book matched: category + status marker suffix
          local stz = fstatusZh(st)
          if cat ~= "" or stz then
            local mark = cat
            if stz then mark = mark .. (mark ~= "" and "·" or "") .. stz end
            it.title = it.title .. " 〈" .. mark .. "〉"
          end
          items[#items + 1] = it
        end
      end
    end
  end

  -- 3. serve: one capped page, honest ends
  if #items == 0 then
    return { items = {{
      title = "⚠ FanqieNovel: no books match the applied filters for \"" .. rawQuery ..
              "\" — widen Category/Status (or clear them) and re-apply. " ..
              "(#" .. #pool .. " candidates scanned)",
      url   = SITE .. "/",
      cover = ""
    }}, hasNext = false }
  end
  if #items > SEARCH_FMAX then
    local trimmed = {}
    for i = 1, SEARCH_FMAX do trimmed[i] = items[i] end
    items = trimmed
  end
  translateCatalogItems(items)
  return { items = items, hasNext = false }
end

-- ── Filtered browse ──────────────────────────────────────────────────────────
function getCatalogFiltered(index, filters)
  filters = filters or {}
  local browse = filters["browse"] or "editors"
  if not surfaceDef(browse) then browse = "editors" end
  currentSurface = browse

  -- ── secondary search: the filter panel's text box (v1.0.9) ──────────────
  -- The app's global search bar carries no filters, so a filterable search
  -- lives HERE (the wtrlab novel-finder precedent): a query combined with
  -- the Category/Status selects in one applied query. Empty text → the
  -- normal browse branches below.
  local fq = string_trim(tostring(filters["search_q"] or ""))
  if fq ~= "" then
    return filteredSearch(index, filters, fq)
  end

  if index > 0 then return { items = {}, hasNext = false } end

  if browse == "selftest" then
    local ok, res = pcall(runSelfTest)
    if ok and type(res) == "table" then return res end
    return { items = {{
      title = "Self-test failed: " .. tostring(res),
      url   = SITE .. "/", cover = ""
    }}, hasNext = false }
  end

  if browse == "rank" then
    local st = fetchSitePage("/rank")
    if type(st) ~= "table" or type(st.rank) ~= "table"
       or type(st.rank.book_list) ~= "table" or #st.rank.book_list == 0 then
      return failedPage("rank board")
    end
    local items = {}
    for i = 1, #st.rank.book_list do
      local it = officialBookToItem(st.rank.book_list[i])
      if it then items[#items + 1] = it end
    end
    if #items == 0 then return failedPage("rank board") end
    return pagedList(items)
  end

  -- homepage lists
  local def = surfaceDef(browse)
  local home = fetchSitePage("/")
  if type(home) ~= "table" or type(home.home) ~= "table" then
    return failedPage(def.en)
  end
  local list = home.home[def.list]
  if type(list) ~= "table" or #list == 0 then return failedPage(def.en) end
  local items = {}
  for i = 1, #list do
    local it = officialBookToItem(list[i])
    if it then items[#items + 1] = it end
  end
  if #items == 0 then return failedPage(def.en) end
  return pagedList(items)
end

-- ── Filter list (page-scoped) ────────────────────────────────────────────────
function getFilterList()
  local surface = currentSurface
  if not surfaceDef(surface) then surface = "editors" end

  local options = {}
  for _, s in ipairs(SURFACES) do
    options[#options + 1] = { value = s.value, label = flLabel(s.en, s.zh) }
  end

  -- Secondary search + its filters (v1.0.9). The app search bar has no
  -- filter UI, so the filter panel carries a second search: a text box plus
  -- Category/Status selects applied in one query over an enlarged candidate
  -- pool (client-side — the search API takes no filter parameters, see
  -- filteredSearch). Category options are SUBSTRING families matched against
  -- the site's compound labels (玄幻脑洞/传统玄幻/东方仙侠…), so label
  -- drift cannot orphan an option. No word-count filter: the search response
  -- carries no word_number (documented in filteredSearch).
  return {
    {
      type = "select", key = "browse",
      label = flLabel("Page", "頁面"),
      defaultValue = surface, -- follows the page being browsed
      options = options
    },
    {
      type = "text", key = "search_q",
      label = flLabel("Search (filtered)", "搜索（带筛选）"),
      defaultValue = ""
    },
    {
      type = "select", key = "search_cat",
      label = flLabel("Category", "分类"),
      defaultValue = "any",
      options = {
        { value = "any",    label = flLabel("Any", "全部") },
        { value = "都市",   label = flLabel("Urban", "都市") },
        { value = "玄幻",   label = flLabel("Eastern Fantasy", "玄幻") },
        { value = "仙侠",   label = flLabel("Xianxia", "仙侠") },
        { value = "历史",   label = flLabel("History", "历史") },
        { value = "科幻",   label = flLabel("Sci-Fi", "科幻") },
        { value = "悬疑",   label = flLabel("Mystery", "悬疑") },
        { value = "现言",   label = flLabel("Modern Romance", "现言") },
        { value = "总裁",   label = flLabel("CEO", "总裁") },
        { value = "衍生",   label = flLabel("Fanfic", "衍生") },
        { value = "精品",   label = flLabel("Featured", "精品") },
        { value = "现实",   label = flLabel("Realistic", "现实") },
        { value = "婚恋",   label = flLabel("Marriage", "婚恋") },
        { value = "双男主", label = flLabel("Dual Male Lead", "双男主") },
        { value = "影视",   label = flLabel("Film/TV Novelization", "影视") },
        { value = "种田",   label = flLabel("Farming", "种田") }
      }
    },
    {
      type = "select", key = "search_status",
      label = flLabel("Status", "状态"),
      defaultValue = "any",
      options = {
        { value = "any", label = flLabel("Any", "全部") },
        { value = "0",   label = flLabel("Completed", "完结") },
        { value = "1",   label = flLabel("Ongoing", "连载") }
      }
    }
  }
end

-- ══ source part: part5_book.lua ══════════════════════════════

-- ═══════════════════════════════════════════════════════════════════════════
-- Book details, chapter list, chapter text, settings
-- ═══════════════════════════════════════════════════════════════════════════

-- ── URL → ids ────────────────────────────────────────────────────────────────
-- Book URLs are the site's own: https://fanqienovel.com/page/{bookId}.
-- Legacy/compatible shapes also resolve (fanqietc.com/book/{id},
-- tomatomtl.com/book/{id} — same id space).
local function bookIdFromUrl(url)
  return string.match(url or "", "fanqienovel%.com/page/(%d+)")
      or string.match(url or "", "fanqietc%.com/book/(%d+)")
      or string.match(url or "", "tomatomtl%.com/book/(%d+)")
      or string.match(url or "", "/page/(%d+)")
      or string.match(url or "", "/book/(%d+)")
end

-- ── Book details (one cached /page/{id} request answers them all) ───────────

function getBookTitle(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  local title = dt(tostring(d.bookName or ""))
  if title == "" then return nil end
  if trActive() then
    local tr = translateOne(title)
    if tr and tr ~= title then return tr .. " (" .. title .. ")" end
  end
  return title
end

function getBookCoverImageUrl(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  -- v1.0.4: normalized via coverUrl — signed byteimg/fqnovelpic URLs are
  -- rewritten to the unsigned byteimg pool (never-expiring; x-expires made
  -- library/detail covers vanish once the signature passed). Image loaders
  -- are exempt from the WebView bypass and that pool never challenges
  -- image requests.
  local u = coverUrl(d.thumbUri or d.thumbUrl or "")
  if u == "" then return nil end
  return u
end

function getBookDescription(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  local desc = dt(tostring(d.abstract or ""))
  if desc == "" then return nil end
  if trActive() then
    if #desc > 4000 then desc = string.sub(desc, 1, 4000) end
    desc = translateOne(desc)
  end
  return desc
end

-- Category tags. On live pages categoryV2 is a JSON ARRAY STRING nested in
-- the page state ([{"ObjectId":…,"Name":"Xianxia",…},…]) — v1.0.1 and
-- earlier comma-split it into ~100 junk "tags" per book that were even fed
-- to the translator. Now the JSON is parsed and only human-readable Name
-- fields survive; plain comma-separated strings (older shape / `category`
-- field) still go through the splitter. The sanitizer drops anything over
-- 40 chars or containing JSON/HTML machinery, then dedupes.
local function tagsFromCategoryValue(v)
  local tags = {}
  if type(v) == "string" and string.sub(v, 1, 1) == "[" then
    local ok, arr = pcall(json_parse, v)
    if ok and type(arr) == "table" then
      for _, c in ipairs(arr) do
        if type(c) == "table" and type(c.Name) == "string" then
          tags[#tags + 1] = c.Name
        elseif type(c) == "string" then
          tags[#tags + 1] = c
        end
      end
    end
  elseif type(v) == "table" then
    for _, c in ipairs(v) do
      if type(c) == "table" and type(c.Name) == "string" then
        tags[#tags + 1] = c.Name
      elseif type(c) == "string" then
        tags[#tags + 1] = c
      end
    end
  elseif type(v) == "string" and v ~= "" then
    for _, t in ipairs(string_split(v, ",")) do
      tags[#tags + 1] = string_trim(t)
    end
  end
  return tags
end

local function sanitizeTag(t, seen)
  t = string_trim(dt(tostring(t or "")))
  if t == "" or #t > 40 then return nil end          -- tag, not a data blob
  if string.find(t, "%{") or string.find(t, "%}")
      or string.find(t, "%[") or string.find(t, "%]")
      or string.find(t, '"') or string.find(t, "\\", 1, true) then
    return nil                                       -- JSON/HTML machinery
  end
  if seen[t] then return nil end
  seen[t] = true
  return t
end

function getBookGenres(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return {} end
  local genres, seen = {}, {}
  for _, t in ipairs(tagsFromCategoryValue(d.categoryV2)) do
    local g = sanitizeTag(t, seen)
    if g then genres[#genres + 1] = translateVocab(g) end
  end
  if #genres == 0 then -- `category` fallback (older pages)
    for _, t in ipairs(tagsFromCategoryValue(d.category)) do
      local g = sanitizeTag(t, seen)
      if g then genres[#genres + 1] = translateVocab(g) end
    end
  end
  return genres
end

-- creationStatus: '0' = 已完结 Finished, '1' = 连载中 Ongoing (both verified
-- against live finished/ongoing book pages on 2026-10-01).
function getBookStatus(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  local s = tostring(d.creationStatus or "")
  if s == "" then return nil end
  if s == "0" then return translateVocab("已完结") end
  return translateVocab("连载中")
end

-- lastPublishTime = unix seconds (string) → "YYYY-MM-DD".
function getBookLastUpdate(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  return epochToDate(d.lastPublishTime)
end

-- The official page state has no per-book score; the mirror detail does
-- (e.g. "9.3") — surfaced here since v1.0.7 so the book screen still shows
-- a rating when the metadata comes from the mirror fallback.
function getBookRating(bookUrl)
  local d = bookMeta(bookIdFromUrl(bookUrl) or bookUrl)
  if type(d) ~= "table" then return nil end
  local s = tostring(d.score or "")
  if s == "" or s == "0" then return nil end
  return s
end

-- ── Chapter list ─────────────────────────────────────────────────────────────
-- The book page embeds the COMPLETE chapterListWithVolume — the same cached
-- request that answered the detail calls answers the TOC. The directory API
-- is a fallback for the rare page whose state lacks the list.

local function fetchToc(bookId)
  local pg = fetchBookState(bookId)
  local toc = pg and tocFromBookState(pg)
  if toc then return toc end
  local api = fetchDirectoryApi(bookId)
  if api then return api end
  return mirrorDirectory(bookId)
end

function getChapterList(bookUrl)
  local bookId = bookIdFromUrl(bookUrl)
  if not bookId then return {} end
  local items = fetchToc(bookId)
  if type(items) ~= "table" then return {} end

  local chapters = {}
  for i = 1, #items do
    chapters[#chapters + 1] = {
      title = dt(items[i].title),
      url   = SITE .. "/reader/" .. items[i].itemId
    }
  end

  if trActive() and trChaptersEnabled() and #chapters > 0 then
    local titles = {}
    for i = 1, #chapters do titles[i] = chapters[i].title end
    local tr = translateBatch(titles)
    for i = 1, #chapters do chapters[i].title = tr[i] end
  end

  return chapters
end

-- Change hash from the (cached) book page: chapter count + last publish
-- time. Both move whenever a new chapter drops — enough for the app's
-- "this book has updates" check without re-downloading the whole page.
function getChapterListHash(bookUrl)
  local bookId = bookIdFromUrl(bookUrl)
  if not bookId then return nil end
  local d = fetchBookState(bookId)
  if type(d) ~= "table" then return nil end
  local h = tostring(d.chapterTotal or "") .. "|" ..
            tostring(d.lastPublishTime or "")
  if h == "|" then return nil end
  return h
end

-- ── Chapter text ─────────────────────────────────────────────────────────────
-- The app downloads the chapter URL itself — fanqienovel.com serves the
-- SSR reader page to every user agent (verified: browser, okhttp, curl,
-- none) — and hands the HTML + URL to this function. The chapter body is
-- embedded in that very page; only when it is missing, locked (VIP) or the
-- font has rotated does the plugin fetch again / fall back to the mirror.
--
-- Order of attempts:
--   1. parse the PASSED html (zero extra requests)
--   2. fetch /reader/{itemId} ourselves (if the passed html was unusable)
--   3. font rotated or locked preview → mirror backend content (full text)
--   4. still nothing → the preview if we have one (marked), else show_error

function getChapterText(html, url)
  local itemId = string.match(url or "", "/reader/(%d+)")
              or string.match(url or "", "/book/%d+/(%d+)")
  if not itemId then return nil end

  local cd = chapterDataFromState(parseStateHtml(html))
  local readerState = nil

  -- 1-2. get a usable chapterData (prefer the passed page, fetch on miss)
  if type(cd) ~= "table" or type(cd.content) ~= "string" or cd.content == "" then
    readerState = fetchSitePage("/reader/" .. itemId, true)
    cd = chapterDataFromState(readerState)
  end

  local text = cd and contentToText(cd.content)

  -- font check (only when we have the full state around; the passed html's
  -- state works too — reparse only if needed)
  local fontHash = fontHashFromState(readerState)
  if not fontHash and type(html) == "string" then
    local st = parseStateHtml(html)
    fontHash = fontHashFromState(st)
    if st and not readerState then readerState = st end
  end
  local fontRotated = (fontHash ~= nil and fontHash ~= KNOWN_FONT_HASH)

  -- 3. locked preview / rotated font / missing text → mirror fallback
  if fontRotated or text == nil or isLockedPreview(cd, text) then
    local full = mirrorChapterText(itemId)
    if full then
      return full
    end
    -- 4. mirror down: return the (decoded) preview, clearly marked
    if text and not fontRotated then
      return "(⚠ preview only — the full text needs the mirror backend, " ..
             "which is down right now; retry in a minute)\n\n" .. text
    end
    show_error("FanqieNovel: chapter unavailable",
               "fanqienovel.com returned no text for this chapter and the " ..
               "mirror backend (used for VIP chapters) refused the request.\n\n" ..
               "Try again in a minute. Live health: Browse → Page → ⚡ Self-Test.")
    return nil
  end

  if not text then
    show_error("FanqieNovel: chapter unavailable",
               "The reader page for this chapter could not be parsed.\n\n" ..
               "Try again in a minute. Live health: Browse → Page → ⚡ Self-Test.")
    return nil
  end

  return text
end

-- ── Settings schema ─────────────────────────────────────────────────────────

function getSettingsSchema()
  return {
    {
      key = PREF_MODE,
      type = "select",
      label = "Mode (模式)",
      current = getMode(),
      options = {
        { value = "raw",       label = "Raw (原文) — Chinese UI, no translation" },
        { value = "translate", label = "Translator (翻譯模式) — translate everything except chapter text" }
      }
    },
    {
      key = PREF_TLANG,
      type = "select",
      label = "Translate To (目標語言)",
      current = getTl(),
      options = {
        { value = "en", label = "English" },
        { value = "es", label = "Español" },
        { value = "pt", label = "Português" },
        { value = "ru", label = "Русский" },
        { value = "fr", label = "Français" },
        { value = "de", label = "Deutsch" },
        { value = "tr", label = "Türkçe" },
        { value = "ar", label = "العربية" },
        { value = "id", label = "Bahasa Indonesia" },
        { value = "th", label = "ไทย" },
        { value = "vi", label = "Tiếng Việt" },
        { value = "ja", label = "日本語" },
        { value = "ko", label = "한국어" },
        { value = "hi", label = "हिन्दी" },
        { value = "ur", label = "اردو" }
      }
    },
    {
      key = PREF_TR_CH,
      type = "select",
      label = "Translate Chapter Titles (章節標題)",
      current = trChaptersEnabled() and "1" or "0",
      options = {
        { value = "1", label = "On (開)" },
        { value = "0", label = "Off (關)" }
      }
    }
  }
end
