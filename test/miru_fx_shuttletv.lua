-- ═══════════════════════════════════════════════════════════════════════════
-- shuttletv-miru.lua OFFLINE fixture test — CineSrc embed extraction.
-- Runs inside MiruHarness with NO network: webview_fetch is stubbed with
-- synthetic rendered-embed DOMs and getVideoList's extraction layer is
-- asserted end-to-end (URL normalize incl. &amp;, quality labels, mime,
-- referer, subtitle tracks, blob exclusion, TV embed construction, the
-- m3u8/.mp4 expect passes, the session cache, and the febbox: search
-- token entry). Runs against BOTH editions (MiruHarness + NoveLaHarness).
-- Usage: java -cp "lib/*:bin" MiruHarness ../plugins-miru/shuttletv-miru.lua miru_fx_shuttletv.lua
-- Usage: java -cp "lib/*:bin" NoveLaHarness ../plugins/shuttletv.lua miru_fx_shuttletv.lua
-- ═══════════════════════════════════════════════════════════════════════════

local passed, failed = 0, 0
local function ok(cond, name, detail)
  if cond then
    passed = passed + 1
    print("  PASS  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  else
    failed = failed + 1
    print("  FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  end
end

ok(type(getVideoList) == "function", "plugin loaded, getVideoList defined")

local BS = string.char(92) -- backslash (JSON escape char in flight payloads)

-- Stub webview_fetch (feature-detected by the plugin at call time).
-- Faithful to AndroidWebviewFetcher semantics: fixture is a string (the
-- rendered DOM) or a table keyed by the expect marker; a non-blank expect
-- that the html does NOT contain yields nil (the fetcher polls until the
-- marker appears — it never returns a document that lacks it).
local calls, lastUrl, lastOpts, fixture = 0, nil, nil, nil
webview_fetch = function(url, opts)
  calls = calls + 1
  lastUrl, lastOpts = url, opts
  local html
  if type(fixture) == "table" then
    html = fixture[opts and opts.expect or ""]
  else
    html = fixture
  end
  if type(html) ~= "string" then return nil end
  local expect = opts and opts.expect
  if type(expect) == "string" and expect ~= "" and not html:find(expect, 1, true) then
    return nil
  end
  return html
end

-- Edition-aware token preference key (miru edition re-prefixes the keys).
local TOKEN_KEY
if id == "shuttletv-miru" then TOKEN_KEY = "shuttletv_miru_febbox_token"
else TOKEN_KEY = "shuttletv_febbox_token" end

print("══ 1. Movie embed + full extraction (clean src + JSON-escaped HLS + track) ══")
local mp4  = "https://cdn.example.net/file/1080.mp4?tok=abc&x=1"
local hls  = "https://edge.example.org/hls/movie/550/master.m3u8?tag=7&t=xyz"
local hlsEscaped = hls:gsub("/", BS .. "/"):gsub("&", BS .. "u0026")
fixture =
  '<html><body><media-controller class="notflix-controller">' ..
  '<video slot="media" src="' .. mp4 .. '" playsinline></video>' ..
  '</media-controller>' ..
  '<script>self.__next_f.push([1,"14:{' .. BS .. '"sources' .. BS .. '":[{"url' ..
    BS .. '":' .. BS .. '"' .. hlsEscaped .. BS .. '"}]}"])</script>' ..
  '<track src="https://cinesrc.st/api/subtitles/123.vtt?lang=en" label="English" srclang="en" kind="subtitles">' ..
  '</body></html>'
calls = 0
local streams = getVideoList("https://shuttletv.pk/watch?type=movie&id=550")

ok(type(streams) == "table" and #streams == 2, "2 streams extracted", streams and #streams or -1)
ok(calls == 1, "one webview pass suffices when an m3u8 is present", tostring(calls))
ok(lastOpts ~= nil and lastOpts.expect == "m3u8", "first pass waits for marker 'm3u8'",
  tostring(lastOpts and lastOpts.expect))
local byMime = {}
for _, s in ipairs(streams or {}) do byMime[s.mime] = s end
ok(byMime.mp4 ~= nil and byMime.mp4.url == mp4, "mp4 extracted clean", tostring(byMime.mp4 and byMime.mp4.url))
ok(byMime.hls ~= nil and byMime.hls.url == hls, "JSON-escaped m3u8 unescaped", tostring(byMime.hls and byMime.hls.url))
ok(byMime.mp4.quality:find("1080p", 1, true) ~= nil, "quality 1080p from path", tostring(byMime.mp4.quality))
ok(byMime.mp4.quality:find("cdn%.example%.net", 1, false) ~= nil, "quality carries host", tostring(byMime.mp4.quality))
ok(byMime.hls.quality:find("HLS", 1, true) ~= nil, "unlabeled hls → HLS tag", tostring(byMime.hls.quality))
ok(byMime.mp4.headers ~= nil and byMime.mp4.headers["Referer"] == "https://cinesrc.st/",
  "Referer = cinesrc origin", tostring(byMime.mp4.headers and byMime.mp4.headers.Referer))
local subs = byMime.hls.subtitles
ok(type(subs) == "table" and #subs == 1, "track attached to last stream", subs and #subs or -1)
if subs and subs[1] then
  ok(subs[1].url:find(".vtt", 1, true) ~= nil, "subtitle url .vtt", tostring(subs[1].url))
  ok(subs[1].label == "English", "subtitle label", tostring(subs[1].label))
  ok(subs[1].lang == "en", "subtitle lang", tostring(subs[1].lang))
end

print("══ 2. Session cache: repeat call reuses the resolution ══")
calls = 0
local cached = getVideoList("https://shuttletv.pk/watch?type=movie&id=550")
ok(calls == 0, "cached episode makes NO webview call", tostring(calls))
ok(type(cached) == "table" and #cached == 2, "cached streams returned", cached and #cached or -1)

print("══ 3. TV embed URL construction ══")
fixture = '<video src="https://d.example.net/stream/master.m3u8"></video>'
lastUrl, lastOpts = nil, nil
getVideoList("https://shuttletv.pk/watch?type=tv&id=1396&s=2&e=5")
ok(lastUrl == "https://cinesrc.st/embed/tv/1396?s=2&e=5",
  "tv embed carries tmdb id + s/e", tostring(lastUrl))
ok(type(lastOpts) == "table" and lastOpts.expect == "m3u8",
  "tv pass also waits for 'm3u8'", tostring(lastOpts and lastOpts.expect))

print("══ 4. &amp; entity in attribute urls is unescaped ══")
fixture = '<video src="https://e.example.net/f.mp4?tok=1&amp;x=2"></video>'
local ent = getVideoList("https://shuttletv.pk/watch?type=movie&id=5600")
ok(type(ent) == "table" and #ent == 1, "entity test stream extracted", ent and #ent or -1)
ok(ent[1] ~= nil and ent[1].url == "https://e.example.net/f.mp4?tok=1&x=2",
  "&amp; → &", tostring(ent[1] and ent[1].url))

print("══ 5. Blob-only resolution (hls.js/MSE) → two passes, honest empty ══")
fixture =
  '<html><body><media-controller>' ..
  '<video slot="media" src="blob:https://cinesrc.st/9f2a-xyz"></video>' ..
  '</media-controller></body></html>'
calls = 0
local none = getVideoList("https://shuttletv.pk/watch?type=movie&id=5610")
ok(type(none) == "table" and #none == 0,
  "blob: URLs never surface as streams", none and #none or -1)
ok(calls == 2, "blob-only DOM burns both passes (m3u8, then .mp4)", tostring(calls))
ok(lastOpts ~= nil and lastOpts.expect == ".mp4", "second pass waits for '.mp4'",
  tostring(lastOpts and lastOpts.expect))

print("══ 6. webview_fetch failure → empty, no error ══")
fixture = nil
calls = 0
local none2 = getVideoList("https://shuttletv.pk/watch?type=movie&id=5620")
ok(type(none2) == "table" and #none2 == 0, "nil DOM → empty list", none2 and #none2 or -1)
ok(calls == 2, "nil first pass → second pass attempted", tostring(calls))

print("══ 7. mp4-only server: second pass finds it ══")
fixture = { ["m3u8"] = nil, [".mp4"] = '<video src="https://f.example.net/video.mp4"></video>' }
calls = 0
local mp4only = getVideoList("https://shuttletv.pk/watch?type=movie&id=5630")
ok(type(mp4only) == "table" and #mp4only == 1, "mp4-only server resolved on pass 2",
  mp4only and #mp4only or -1)
ok(calls == 2, "two passes used", tostring(calls))
ok(lastOpts ~= nil and lastOpts.expect == ".mp4", "pass 2 marker", tostring(lastOpts and lastOpts.expect))

print("══ 8. Decoy URLs are ignored (subtitles/trailers/no-extension) ══")
fixture =
  '<video src="https://decoy.example.com/trailer.mp4"></video>' ..
  '<video src="https://real.example.com/main.mp4"></video>' ..
  '<img src="https://image.tmdb.org/t/p/w1280/backdrop.jpg">'
local decoy = getVideoList("https://shuttletv.pk/watch?type=movie&id=5640")
ok(type(decoy) == "table" and #decoy == 2, "only real media urls kept", decoy and #decoy or -1)
local urls = {}
for _, s in ipairs(decoy or {}) do urls[#urls + 1] = s.url end
local joined = table.concat(urls, "|")
ok(joined:find("real%.example%.com/main%.mp4", 1, false) ~= nil, "real mp4 kept", joined)
ok(joined:find("decoy%.example%.com/trailer%.mp4", 1, false) ~= nil, "trailer mp4 also a stream (both are mp4 files)", joined)

print("══ 9. Quality variants dedupe + labels ══")
fixture =
  '<video src="https://a.example.com/v/720/file.mp4"></video>' ..
  '<video src="https://a.example.com/v/1080/file.mp4"></video>'
local q = getVideoList("https://shuttletv.pk/watch?type=movie&id=5650")
ok(type(q) == "table" and #q == 2, "two variants", q and #q or -1)
local labels = {}
for _, s in ipairs(q or {}) do labels[s.quality] = true end
ok(labels["CineSrc · 720p · a.example.com"] == true, "720p label from path segment",
  tostring(next(labels)))
ok(labels["CineSrc · 1080p · a.example.com"] == true, "1080p label")

print("══ 10. Movie URL with s/e params (still parsed as movie) ══")
fixture = '<video src="https://c.example.com/x.mp4"></video>'
lastUrl = nil
local m2 = getVideoList("https://shuttletv.pk/watch?type=movie&id=999&s=1&e=1")
ok(lastUrl == "https://cinesrc.st/embed/movie/999",
  "movie embed has no s/e suffix", tostring(lastUrl))
ok(#m2 == 1, "movie stream resolved", m2 and #m2 or -1)

print("══ 11. Febbox token entry via the search box ══")
local saved = getCatalogSearch(0, "febbox:TESTTOKEN123")
ok(type(saved) == "table" and #saved.items == 1, "febbox: search returns one confirmation entry",
  saved.items and #saved.items or -1)
ok(saved.items[1] ~= nil and saved.items[1].title:find("saved", 1, true) ~= nil,
  "confirmation title", tostring(saved.items[1] and saved.items[1].title))
ok(get_preference(TOKEN_KEY) == "TESTTOKEN123", "token stored via set_preference",
  tostring(get_preference(TOKEN_KEY)))
local paged = getCatalogSearch(1, "febbox:TESTTOKEN123")
ok(type(paged) == "table" and #paged.items == 1, "page 2 of a febbox: query is intercepted too",
  paged.items and #paged.items or -1)
ok(get_preference(TOKEN_KEY) == "TESTTOKEN123", "page-2 intercept re-saves the same token")
local cleared = getCatalogSearch(0, "febbox:clear")
ok(type(cleared) == "table" and #cleared.items == 1 and cleared.items[1].title:find("cleared", 1, true) ~= nil,
  "febbox:clear confirmation", tostring(cleared.items[1] and cleared.items[1].title))
ok(get_preference(TOKEN_KEY) == "", "token wiped", "[" .. tostring(get_preference(TOKEN_KEY)) .. "]")

print("══════════════════════════════════════════════")
print(string.format("RESULT: passed=%d failed=%d", passed, failed))
if failed > 0 then error("SHUTTLETIV FIXTURE FAILED", 0) end
