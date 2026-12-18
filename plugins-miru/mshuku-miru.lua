-- ═══════════════════════════════════════════════════════════════════════════
-- ═══════════════════════════════════════════════════════════════════════════
-- MIRUTIME EDITION — id "mshuku-miru"
-- Ported 1:1 from the NoveLA plugin of this suite (same author lineage,
-- identical site logic, API layer, VIP handling, translator chain, caches).
-- Differences vs the NoveLA build:
--   • id/name/version are distinct ("mshuku-miru") so this file installs
--     side-by-side with the NoveLA build and any community source.
--   • preference keys carry a _miru_ segment (e.g. "mshuku_miru_mode")
--     so the two editions never share stored state.
--   • engine API is compatible: MiruTime's http_get follows redirects by
--     default, getUserAgentPreset "Chrome Mobile" resolves to Chrome
--     (Android), getCatalogList/getCatalogSearch/getCatalogFiltered/
--     getChapterText/getSettingsSchema match the MiruTime adapter contract.
-- ═══════════════════════════════════════════════════════════════════════════
-- MShuku 科幻小说 (mshuku.read.qq.com) source plugin for NoveLA
-- Version 1.0.0 (2026-11-22)
--
-- Site: https://mshuku.read.qq.com/ — QQ阅读's free web-reading vertical
-- ("科幻小说", the kehuan channel of Yuewen's m-site family, simplified
-- Chinese, millions of titles from the QQ Reading / 起点中文网 catalogue).
-- Part of the same Nuxt 3 codebase as every read.qq.com vertical: the HTML
-- pages are SSR'd but BIG pages stall on slow links, while the site's own
-- JSON API (the exact endpoints the SPA calls, discovered in
-- useApi.97e518c2.js) is small, fast and stable. This plugin is API-FIRST:
-- every datum comes from /api/* JSON; only the chapter text additionally
-- parses the SSR HTML that the engine itself downloads.
--
-- HOW THIS PLUGIN WORKS (architecture, live-verified 2026-11-22):
--   GET /api/book/rank?columnId={id}&pageIndex={n}&pageSize=20
--       → data.column.books (20/page, data.pages bound) — 9 boards
--         (热门榜 553428, 月票榜 553426, 完本榜 553446, 新书榜 553448,
--          飙升榜 553430, 封神榜 553433, 会员榜 553444, 比心榜 553449,
--          免费爆款 553451)
--   GET /api/book/category?cid={id}&pageIndex={n}&pageSize=20
--       → data.novels (20/page, data.pages bound) — the 15 top-level
--         categories from /api/book/categoryTab (玄幻 20001 … 短篇 20076)
--   GET /api/search?keywords={q}&pageIndex={n}&pageSize=20
--       → data.books, data.pages (≤10 for common words, 20/page).
--         Empty match → HTTP 200 body {code:404, msg:"不在关键词库中"} —
--         handled as a clean empty page, NOT an error.
--   GET /api/book/detail?bid={id}
--       → data.book{title,author,intro,cover,categories,finished,
--                    totalWords,bookUpdatetime,brand,lastChapterName,...}
--   GET /api/book/chapter-list?bid={id}
--       → data.chapters — the COMPLETE list in ONE call (verified with a
--         1998-chapter book), each {free, publishTime, seq, title, uuid}.
--         seq is contiguous 1..N and is the URL parameter: the chapter
--         page is /read/{bid}/{seq}.
--   GET /api/book/read?bid={id}&cid={seq}
--       → data{title, content, vip, isAuth, wordsTotal} — the API twin of
--         the chapter page (used as the fallback text source).
--   All API calls work with or without the platform: m-kehuan header; the
--   plugin sends it anyway (faithful to the SPA).
--
-- THE VIP MODEL (the honest limit of an anonymous reader):
--   QQ Reading books open with a free window (typically the first ~20-100
--   chapters; the test book 1051238230 has 96 free of 168) and gate the
--   rest behind login/membership. Both the /read/ page and /api/book/read
--   serve a SHORT PREVIEW (a few paragraphs ending in "...") for VIP
--   chapters — never the full text. This plugin:
--     • marks preview-only chapters "[VIP]" in the TOC (setting, default on)
--     • serves the preview text PLUS a clear bilingual note appended
--     • never pretends a gated chapter failed to load
--   Free chapters come through complete (verified live end-to-end).
--
-- Chapter text pipeline (getChapterText):
--   1. The engine downloads /read/{bid}/{seq} (SSR HTML, any UA) — the
--      plugin extracts .chapter-content <p> paragraphs. A "part un-login"
--      wall div in that HTML marks VIP preview pages.
--   2. If the HTML yielded no paragraphs (engine fetch degraded), the
--      plugin falls back to /api/book/read for the same chapter and splits
--      data.content on CRLF.
--   3. Still nothing → show_error with the chapter URL (the app's error
--      card opens it in the WebView).
--
--   Translator mode (the battle-tested suite engine, zh-CN source):
--     Google free dict endpoint (client=dict-chrome-ex, POST then GET,
--     two hosts) → MyMemory → gtx singles; persistent FIFO cache via
--     preferences (per target language, ≤2000 entries) so a re-opened
--     book re-translates nothing; circuit breaker (3 failed batches →
--     10-minute pass-through); search queries typed in a non-Chinese
--     language are translated to Simplified Chinese first.
--
--   Covers: ccstatic/wfqqreader .myqcloud.com (Tencent CDN) — verified
--   fast and globally reachable; direct by default, wsrv.nl proxy option.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Metadata ────────────────────────────────────────────────────────────────
local VERSION = "1.0.0"
id       = "mshuku-miru"
name     = "MShuku 科幻小说 (QQ阅读) (Miru)"
version  = "1.0.0-miru.1"  -- literal: the extension manager's regex only parses quoted values
baseUrl  = "https://mshuku.read.qq.com/"
language = "zh"
icon     = "https://static.xiaoshuo.qq.com/common/static/favicon.ico"

-- ── Constants ────────────────────────────────────────────────────────────────
local SITE = "https://mshuku.read.qq.com"

-- Settings preference keys
local PREF_MODE    = "mshuku_miru_mode"        -- raw | translate
local PREF_TLANG   = "mshuku_miru_tlang"       -- target language code, default "en"
local PREF_TR_CH   = "mshuku_miru_tr_chapters" -- "1" | "0" (translate chapter titles)
local PREF_COVERS  = "mshuku_miru_covers"      -- direct (default) | proxy
local PREF_VIPMARK = "mshuku_miru_vipmark"     -- "1" | "0" ([VIP] prefix on previews)
local PREF_TR_CACHE = "mshuku_miru_trcache"    -- + "_" .. tl → persistent tr cache

-- ── Site taxonomy (live-verified 2026-11-22 via /api/book/categoryTab) ──────
local CATEGORIES = {
  { value = "20001", en = "Eastern Fantasy",    zh = "玄幻" },
  { value = "20005", en = "Western Fantasy",    zh = "奇幻" },
  { value = "20010", en = "Wuxia",              zh = "武侠" },
  { value = "20014", en = "Xianxia",            zh = "仙侠" },
  { value = "20019", en = "Urban",              zh = "都市" },
  { value = "20065", en = "Realistic",          zh = "现实" },
  { value = "20028", en = "History",            zh = "历史" },
  { value = "20032", en = "Military",           zh = "军事" },
  { value = "20050", en = "Games",              zh = "游戏" },
  { value = "20054", en = "Sports",             zh = "体育" },
  { value = "20042", en = "Sci-Fi",             zh = "科幻" },
  { value = "20037", en = "Mystery",            zh = "悬疑" },
  { value = "20059", en = "Light Novel",        zh = "轻小说" },
  { value = "20109", en = "Infinite Worlds",    zh = "诸天无限" },
  { value = "20076", en = "Short Stories",      zh = "短篇" }
}

local RANKS = {
  { value = "553428", en = "Hot Board",         zh = "热门榜" },
  { value = "553426", en = "Monthly Tickets",   zh = "月票榜" },
  { value = "553446", en = "Completed",         zh = "完本榜" },
  { value = "553448", en = "New Arrivals",      zh = "新书榜" },
  { value = "553430", en = "Rising",            zh = "飙升榜" },
  { value = "553433", en = "Legends",           zh = "封神榜" },
  { value = "553444", en = "Membership",        zh = "会员榜" },
  { value = "553449", en = "Reader Love",       zh = "比心榜" },
  { value = "553451", en = "Free Hits",         zh = "免费爆款" }
}
local DEFAULT_RANK = "553428" -- 热门榜

-- Static English lookups for fixed site vocabulary (English target only).
local STATIC_EN = {
  ["小说"] = "Novels",        ["玄幻"] = "Eastern Fantasy",
  ["奇幻"] = "Western Fantasy", ["武侠"] = "Wuxia",
  ["仙侠"] = "Xianxia",       ["都市"] = "Urban",
  ["现实"] = "Realistic",     ["历史"] = "History",
  ["军事"] = "Military",      ["游戏"] = "Games",
  ["体育"] = "Sports",        ["科幻"] = "Sci-Fi",
  ["悬疑"] = "Mystery",       ["轻小说"] = "Light Novel",
  ["诸天无限"] = "Infinite Worlds", ["短篇"] = "Short Stories",
  ["完结"] = "Completed",     ["连载"] = "Ongoing",
  ["会员"] = "VIP"
}

-- ── Generic helpers ──────────────────────────────────────────────────────────

local function absUrl(href)
  if not href or href == "" then return "" end
  if string_starts_with(href, "http") then return href end
  if string_starts_with(href, "//") then return "https:" .. href end
  return url_resolve(baseUrl, href)
end

local function hasCJK(s)
  return type(s) == "string" and string.find(s, "[\228-\233]") ~= nil
end

local function nowMs()
  local ok, v = pcall(os_time)
  if ok and type(v) == "number" and v > 0 then
    if v < 100000000000 then v = v * 1000 end
    return v
  end
  return nil
end

-- ── Cover images ─────────────────────────────────────────────────────────────
-- Covers live on Tencent Cloud CDN (ccstatic/wfqqreader .myqcloud.com) —
-- verified live: 200 in under a second, no referer/hotlink wall, globally
-- reachable. DIRECT is the default; the wsrv.nl proxy stays as an option
-- for networks where myqcloud is degraded.

local COVER_PROXY = "https://wsrv.nl/?url="

local function coversViaProxy()
  return get_preference(PREF_COVERS) == "proxy"
end

local function coverUrl(u)
  if not u or u == "" then return u end
  if not coversViaProxy() then return u end
  if not string_starts_with(u, "http") then return u end
  return COVER_PROXY .. url_encode(u) .. "&w=450&we&output=jpg&q=80"
end

-- ── Book / chapter URL helpers ───────────────────────────────────────────────
-- Book:    https://mshuku.read.qq.com/detail/{bid}
-- Chapter: https://mshuku.read.qq.com/read/{bid}/{seq}

local function bookBid(bookUrl)
  if type(bookUrl) ~= "string" then return nil end
  local id = string.match(bookUrl, "/detail/(%d+)")
  if not id then id = string.match(bookUrl, "/read/(%d+)") end
  if not id then id = string.match(bookUrl, "bid=(%d+)") end
  return id
end

local function detailUrl(bid)   return SITE .. "/detail/" .. bid end
local function chapterUrl(b, s) return SITE .. "/read/" .. b .. "/" .. s end

-- ── HTTP + JSON API layer ────────────────────────────────────────────────────

local function apiGet(pathWithQuery)
  return http_get(SITE .. pathWithQuery, {
    headers = {
      ["Referer"]  = SITE .. "/",
      ["Accept"]   = "application/json",
      ["platform"] = "m-kehuan"
    }
  })
end

-- Fetch + parse an API endpoint. Returns (jsonTable, httpOk).
-- A body that is valid JSON but a transport failure (success=false) yields
-- (nil, false); valid JSON yields (table, true). Non-JSON bodies → (nil, true).
local function apiGetJson(pathWithQuery)
  local r = apiGet(pathWithQuery)
  if not (r and r.success and type(r.body) == "string" and r.body ~= "") then
    return nil, false
  end
  local ok, j = pcall(json_parse, r.body)
  if ok and type(j) == "table" then return j, true end
  return nil, true
end

-- Short-lived response caches: opening one book fires getBookTitle /
-- Cover / Description / Genres / Status / LastUpdate / ChapterListHash in
-- quick succession — the cache collapses them into ONE /api/book/detail
-- call. 60 s TTL, 12 entries. Chapter text is NEVER cached.
local apiCache, apiCacheOrder = {}, {}
local API_CACHE_TTL_MS = 60000
local API_CACHE_MAX    = 12

local function fetchApiCached(pathWithQuery)
  local now = nowMs()
  if not now then
    local j, ok = apiGetJson(pathWithQuery)
    return j, ok
  end
  local e = apiCache[pathWithQuery]
  if e and (now - e.t) < API_CACHE_TTL_MS then return e.j, true end
  local j, ok = apiGetJson(pathWithQuery)
  if ok and j ~= nil then
    if apiCache[pathWithQuery] == nil then
      apiCacheOrder[#apiCacheOrder + 1] = pathWithQuery
      if #apiCacheOrder > API_CACHE_MAX then
        apiCache[table.remove(apiCacheOrder, 1)] = nil
      end
    end
    apiCache[pathWithQuery] = { j = j, t = now }
  end
  return j, ok
end

-- /api/book/detail — returns the data table (data.book lives inside) or nil.
local function fetchBookDetail(bookUrl)
  local bid = bookBid(bookUrl)
  if not bid then return nil end
  local j = fetchApiCached("/api/book/detail?bid=" .. bid)
  if type(j) == "table" and j.code == 0 and type(j.data) == "table" then
    return j.data
  end
  return nil
end

-- /api/book/chapter-list — returns the chapters array or nil.
local function fetchChapterList(bookUrl)
  local bid = bookBid(bookUrl)
  if not bid then return nil end
  local j = fetchApiCached("/api/book/chapter-list?bid=" .. bid)
  if type(j) == "table" and j.code == 0 and type(j.data) == "table"
     and type(j.data.chapters) == "table" then
    return j.data.chapters
  end
  return nil
end

local function siteUnreachable(what)
  if type(show_error) == "function" then
    pcall(show_error, "mshuku.read.qq.com unreachable",
      "Could not load " .. (what or "this page") .. " from mshuku.read.qq.com. " ..
      "The site is a Tencent/Yuewen property and can be slow or briefly " ..
      "throttled on some networks — wait a moment and retry.")
  end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Translator core (the suite's battle-tested engine, zh-CN source)
-- ═══════════════════════════════════════════════════════════════════════════
-- Google's free dict endpoint (client=dict-chrome-ex) — POST with repeated
-- q params returns one translation per q. With sl=auto the shape nests the
-- detected source: [["t1","zh-CN"]] — both shapes are parsed. No API key.
-- Request chain, each step only on failure:
--   1. POST translate.googleapis.com/translate_a/t
--   2. POST clients5.google.com/translate_a/t
--   3. GET  translate.googleapis.com/translate_a/t (q in the URL, chunked)
--   4. GET  clients5.google.com/translate_a/t
--   5. MyMemory (api.mymemory.translated.net, anonymous)
--   6. Google gtx single — per item, first 6 of a failed chunk
-- EVERY failure path returns the original text, and every public entry point
-- is pcall-armored — browsing must never break because of the translator.

local TR_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
local TR_HOSTS = {
  "https://translate.googleapis.com",
  "https://clients5.google.com"
}
local TR_FAIL_LIMIT     = 3       -- consecutive failed batches before pass-through
local TR_RETRY_AFTER_MS = 600000  -- breaker half-opens after 10 minutes
local TR_CACHE_MAX      = 2000    -- cache entries (FIFO-evicted; also persisted)

local trCache, trCacheCount = {}, 0
local trRing, trRingHead, trRingFill = {}, 1, 0
local trLoaded, trLoadedTl, trDirty = false, nil, false
local trFailStreak, trDisabledAt, trProbeCount = 0, 0, 0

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

local function vipMarkEnabled()
  local ok, v = pcall(get_preference, PREF_VIPMARK)
  if ok and v == "0" then return false end
  return true -- default on
end

-- Filter label builder:
--   raw mode       → "English (中文)"
--   translate mode → "English"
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
    return (now - trDisabledAt) >= TR_RETRY_AFTER_MS -- half-open after 10 min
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
-- preference store survives plugin reloads — an update check that re-opens
-- the plugin finds the book's TOC translations already cached and makes
-- zero translate API calls. Keyed per target language.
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

-- Parse the /t endpoint response. Accepted shapes (Lua 1-based):
--   {"t1","t2"}                 (explicit sl)
--   {{"t1","src"},{"t2","src"}} (sl=auto)
-- Returns an array of exactly `want` strings, or nil when malformed.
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

-- GET variant with q params in the URL, split to keep URLs under ~1400 chars.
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

-- Steps 1-4: Google dict endpoint, POST then GET, on both hosts.
local function trRequestGoogle(texts, sl, tl)
  local qs = {}
  for _, t in ipairs(texts) do qs[#qs + 1] = "q=" .. url_encode(t) end
  local qstr = table.concat(qs, "&")
  for _, host in ipairs(TR_HOSTS) do
    local url = host .. "/translate_a/t?client=dict-chrome-ex&sl=" .. sl .. "&tl=" .. url_encode(tl)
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
    local res = trGetChunk(host, texts, sl, tl)
    if res then return res end
  end
  return nil
end

-- Step 6: classic gtx single endpoint — one text per request.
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

-- MyMemory fallback — per-item GET, short texts only.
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

-- Translate an array of strings; ALWAYS returns an array of the same length.
local function translateBatchImpl(texts)
  local n = #texts
  if n == 0 then return texts end
  if not trActive() then
    trProbeCount = trProbeCount + 1
    return texts
  end
  trCacheLoad()

  -- cache pass
  local out, pending, pIdx = {}, {}, {}
  for i = 1, n do
    local c = trCache[texts[i]]
    if c ~= nil then out[i] = c
    else pending[#pending + 1] = texts[i]; pIdx[#pIdx + 1] = i end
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
      if not usedFallback then trFailStreak = 0 end
      for k = 1, #chunk do
        local v = res[k]
        if v == nil or v == "" then v = chunk[k] end
        out[pIdx[base + k - 1]] = v
        trCachePut(chunk[k], v)
      end
    else
      local anyOk = false
      local cap = #chunk
      if cap > 6 then cap = 6 end
      for k = 1, cap do
        local v = nil
        if #chunk[k] <= 400 then v = trGtxSingle(chunk[k], tl) end
        if v and v ~= "" then
          out[pIdx[base + k - 1]] = v
          trCachePut(chunk[k], v)
          anyOk = true
        else
          out[pIdx[base + k - 1]] = chunk[k]
        end
      end
      for k = cap + 1, #chunk do
        out[pIdx[base + k - 1]] = chunk[k]
      end
      if not anyOk then
        trFailStreak = trFailStreak + 1
        if trFailStreak >= TR_FAIL_LIMIT then
          trDisabledAt = nowMs() or 0
          log_info("mshuku: translator disabled for 10 min (3 failed batches)")
        end
      end
    end
  end
  trCacheSave()
  return out
end

local function translateBatch(texts)
  if type(texts) ~= "table" then return texts end
  local ok, res = pcall(translateBatchImpl, texts)
  if ok and type(res) == "table" and #res == #texts then return res end
  if not ok then log_info("mshuku: translator error: " .. tostring(res)) end
  return texts
end

-- Translate a single string (cached; original on failure).
local function translateOne(text)
  if type(text) ~= "string" or text == "" or not trActive() then return text end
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

-- Reverse direction for search: user-language query → Simplified Chinese
-- (the site indexes zh-CN titles — queries must be Chinese to match).
local function translateQueryToZhCn(query, srcLang)
  if not trActive() then return nil end
  local ok, res = pcall(trRequestGoogle, { query }, srcLang or "auto", "zh-CN")
  if ok and type(res) == "table" and res[1] and res[1] ~= query then return res[1] end
  return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Item builders + catalog browse (rank boards & categories)
-- ═══════════════════════════════════════════════════════════════════════════
-- Every list surface (/api/book/rank, /api/book/category, /api/search)
-- returns the SAME book shape (title, id, cover, author, intro, finished,
-- totalChapters, totalWords, categories, lastChapterName). One mapper.

local function numToString(v)
  if type(v) == "string" then return v end
  if type(v) == "number" then return string.format("%d", v) end
  return nil
end

local function bookToItem(b)
  if type(b) ~= "table" then return nil end
  local id = numToString(b.id) or numToString(b.bid)
  local title = b.title
  if type(title) ~= "string" or title == "" or not id then return nil end
  local cover = b.cover
  if type(cover) ~= "string" then cover = "" end
  return {
    title = title,
    url   = detailUrl(id),
    cover = coverUrl(cover)
  }
end

local function mapBooks(list)
  local items = {}
  if type(list) ~= "table" then return items end
  for _, b in ipairs(list) do
    local it = bookToItem(b)
    if it then items[#items + 1] = it end
  end
  return items
end

local function translateCatalogItems(items)
  if not trActive() or #items == 0 then return items end
  local titles = {}
  for i = 1, #items do titles[i] = items[i].title end
  local tr = translateBatch(titles)
  for i = 1, #items do items[i].title = tr[i] end
  return items
end

-- hasNext contract: index is 0-based; the API pageIndex is 1-based.
-- A page is the last one when the returned pageIndex reached `pages`
-- (rank boards cap at 10, category pages cap at ~3 — server-side bounds)
-- or when fewer than pageSize books came back.
local function listHasNext(j, got)
  if type(j) ~= "table" then return false end
  local pages = tonumber(j.pages) or 1
  local idx = tonumber(j.pageIndex) or 1
  if got < 20 then return false end
  return idx < pages
end

-- ── Rank board browse: /api/book/rank?columnId=… ────────────────────────────
local function rankList(index, columnId)
  local pageIdx = index + 1
  local j = fetchApiCached("/api/book/rank?columnId=" .. columnId
    .. "&pageIndex=" .. tostring(pageIdx) .. "&pageSize=20")
  if type(j) ~= "table" or j.code ~= 0 or type(j.data) ~= "table" then
    siteUnreachable("this rank board")
    return { items = {}, hasNext = false }
  end
  local books = {}
  local d = j.data
  if type(d.column) == "table" and type(d.column.books) == "table" then
    books = d.column.books
  elseif type(d.books) == "table" then
    books = d.books
  end
  local items = mapBooks(books)
  translateCatalogItems(items)
  return { items = items, hasNext = listHasNext(d, #items) }
end

-- ── Category browse: /api/book/category?cid=… ───────────────────────────────
local function categoryList(index, cid)
  local pageIdx = index + 1
  local j = fetchApiCached("/api/book/category?cid=" .. cid
    .. "&pageIndex=" .. tostring(pageIdx) .. "&pageSize=20")
  if type(j) ~= "table" or j.code ~= 0 or type(j.data) ~= "table" then
    siteUnreachable("this category")
    return { items = {}, hasNext = false }
  end
  local novels = type(j.data.novels) == "table" and j.data.novels or {}
  local items = mapBooks(novels)
  translateCatalogItems(items)
  return { items = items, hasNext = listHasNext(j.data, #items) }
end

-- ── Catalog entry points ─────────────────────────────────────────────────────
-- Default surface = the 热门榜 (Hot Board) — a stable, deep (10-page)
-- "what's hot" list, refreshed by the site. Filters switch to any of the
-- 15 categories or the other 8 rank boards.

function getCatalogList(index)
  return rankList(index, DEFAULT_RANK)
end

function getCatalogFiltered(index, filters)
  local cat  = filters and filters.category
  local rank = filters and filters.rank
  if cat and cat ~= "" and cat ~= "all" then
    return categoryList(index, cat)
  end
  if rank and rank ~= "" then
    return rankList(index, rank)
  end
  return rankList(index, DEFAULT_RANK)
end

function getFilterList()
  local catOptions = { { value = "all", label = flLabel("Rank Boards (default)", "排行榜") } }
  for _, c in ipairs(CATEGORIES) do
    catOptions[#catOptions + 1] = { value = c.value, label = flLabel(c.en, c.zh) }
  end
  local rankOptions = { { value = "", label = flLabel("None (use Category)", "无") } }
  for _, r in ipairs(RANKS) do
    rankOptions[#rankOptions + 1] = { value = r.value, label = flLabel(r.en, r.zh) }
  end
  return {
    {
      type = "select",
      key = "category",
      label = "Category (分类)",
      options = catOptions
    },
    {
      type = "select",
      key = "rank",
      label = "Rank Board (榜单) — ignored when a Category is selected",
      options = rankOptions
    }
  }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Search — GET /api/search?keywords=…&pageIndex=…&pageSize=20 (20/page,
-- up to 10 pages for common words). No match → code 404 + no data key
-- ("不在关键词库中") → clean empty page.
-- ═══════════════════════════════════════════════════════════════════════════

function getCatalogSearch(index, query)
  if type(query) ~= "string" or query == "" then
    return { items = {}, hasNext = false }
  end

  local q = query
  if not hasCJK(q) then
    local tq = translateQueryToZhCn(q, "auto")
    if tq then q = tq end
  end

  local pageIdx = index + 1
  local j = fetchApiCached("/api/search?keywords=" .. url_encode(q)
    .. "&pageIndex=" .. tostring(pageIdx) .. "&pageSize=20")

  -- No-match response: valid JSON, code 404, no data table — NOT an error.
  if type(j) == "table" and j.code == 404 then
    return { items = {}, hasNext = false }
  end
  if type(j) ~= "table" or j.code ~= 0 or type(j.data) ~= "table" then
    siteUnreachable("the search")
    return { items = {}, hasNext = false }
  end

  local books = type(j.data.books) == "table" and j.data.books or {}
  local items = mapBooks(books)
  translateCatalogItems(items)
  return { items = items, hasNext = listHasNext(j.data, #items) }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Book info — one /api/book/detail call serves every getter (cached 60 s)
-- ═══════════════════════════════════════════════════════════════════════════

local function fmtWords(w)
  w = tonumber(w)
  if not w or w <= 0 then return nil end
  -- NOTE: luaj's string.format("%.1f") does NOT truncate (verified live) —
  -- round manually and format via tostring.
  local function trim(v)
    if v == math.floor(v) then return string.format("%d", v) end
    return tostring(v)
  end
  if w >= 100000000 then return trim(math.floor(w / 100000000 * 10 + 0.5) / 10) .. "亿字" end
  if w >= 10000 then return trim(math.floor(w / 10000 * 10 + 0.5) / 10) .. "万字" end
  return string.format("%d", w) .. "字"
end

function getBookTitle(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  local title = d.book.title
  if type(title) ~= "string" or title == "" then return nil end
  if trActive() then
    local tr = translateOne(title)
    if tr ~= title then return tr .. " (" .. title .. ")" end
  end
  return title
end

function getBookCoverImageUrl(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  local cover = d.book.cover
  if type(cover) ~= "string" or cover == "" then return nil end
  return coverUrl(cover)
end

function getBookDescription(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  local b = d.book

  -- header: author / genre / status / words / updated
  local head = {}
  if type(b.author) == "string" and b.author ~= "" then
    head[#head + 1] = "作者 Author: " .. b.author
  end
  local cats = {}
  if type(b.categories) == "table" then
    for _, c in ipairs(b.categories) do
      if type(c) == "table" and type(c.name) == "string"
         and c.name ~= "" and c.name ~= "小说" then
        cats[#cats + 1] = c.name
      end
    end
  end
  if #cats > 0 then head[#head + 1] = "分类 Genre: " .. table.concat(cats, " / ") end
  local statusBits = {}
  if b.finished == true then statusBits[#statusBits + 1] = "完结 Completed"
  elseif b.finished == false then statusBits[#statusBits + 1] = "连载 Ongoing" end
  local words = fmtWords(b.totalWords)
  if words then statusBits[#statusBits + 1] = words end
  if tonumber(b.totalChapters) then
    statusBits[#statusBits + 1] = tostring(b.totalChapters) .. "章"
  end
  if #statusBits > 0 then head[#head + 1] = table.concat(statusBits, " · ") end
  if type(b.bookUpdatetime) == "string" and b.bookUpdatetime ~= "" then
    head[#head + 1] = "更新 Updated: " .. b.bookUpdatetime
  end

  local intro = type(b.intro) == "string" and b.intro or ""
  local introOut = intro
  if trActive() and intro ~= "" then introOut = translateOne(intro) end
  local desc = table.concat(head, "\n") .. "\n\n" .. introOut
  if type(b.brand) == "string" and b.brand ~= "" then
    desc = desc .. "\n\n版权 Copyright: " .. b.brand
  end
  if #desc > 4000 then desc = string.sub(desc, 1, 4000) end
  return desc
end

function getBookGenres(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table" and type(d.book.categories) == "table") then
    return {}
  end
  local out, seen = {}, {}
  for _, c in ipairs(d.book.categories) do
    if type(c) == "table" and type(c.name) == "string"
       and c.name ~= "" and c.name ~= "小说" and not seen[c.name] then
      seen[c.name] = true
      out[#out + 1] = translateVocab(c.name)
    end
  end
  return out
end

function getBookStatus(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  if d.book.finished == true then return translateVocab("完结") end
  if d.book.finished == false then return translateVocab("连载") end
  return nil
end

function getBookRating(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.bookScore) == "table") then return nil end
  local s = tonumber(d.bookScore.score)
  if s and s > 0 then return s end
  return nil
end

function getBookLastUpdate(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  local t = d.book.bookUpdatetime
  if type(t) == "string" then
    local date = string.match(t, "(%d%d%d%d%-%d%d%-%d%d)")
    if date then return date end
  end
  return nil
end

function getChapterListHash(bookUrl)
  local d = fetchBookDetail(bookUrl)
  if not (d and type(d.book) == "table") then return nil end
  local b = d.book
  local t = type(b.bookUpdatetime) == "string" and b.bookUpdatetime or ""
  local n = tonumber(b.totalChapters) or 0
  local last = type(b.lastChapterName) == "string" and b.lastChapterName or ""
  if t ~= "" or n > 0 or last ~= "" then
    return t .. "|" .. tostring(n) .. "|" .. last
  end
  return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Chapter list — ONE /api/book/chapter-list call returns the COMPLETE TOC
-- (verified: 1998-chapter book in a single response). Chapter URLs are
-- /read/{bid}/{seq} with seq = position (1-based, contiguous).
-- VIP chapters (free=false) get a "[VIP]" title prefix (setting, default on)
-- so readers can see which chapters are preview-only before opening them.
-- ═══════════════════════════════════════════════════════════════════════════

function getChapterList(bookUrl)
  local bid = bookBid(bookUrl)
  if not bid then return {} end
  local chapters = fetchChapterList(bookUrl)
  if type(chapters) ~= "table" or #chapters == 0 then
    siteUnreachable("the chapter list")
    return {}
  end

  -- Collect raw titles + VIP flags first, translate the RAW titles, then
  -- apply the [VIP] prefix AFTER translation (a translated "[VIP] 第97章…"
  -- would not necessarily keep the marker).
  local raws, vips, urls = {}, {}, {}
  for _, ch in ipairs(chapters) do
    if type(ch) == "table" then
      local seq = tonumber(ch.seq)
      local title = type(ch.title) == "string" and ch.title or ""
      if seq and title ~= "" then
        raws[#raws + 1] = title
        vips[#vips + 1] = (ch.free == false)
        urls[#urls + 1] = chapterUrl(bid, seq)
      end
    end
  end

  local titles = raws
  if trActive() and trChaptersEnabled() and #raws > 0 then
    titles = translateBatch(raws)
  end

  local markVip = vipMarkEnabled()
  local out = {}
  for i = 1, #raws do
    local t = titles[i] or raws[i]
    if markVip and vips[i] then t = "[VIP] " .. t end
    out[i] = { title = t, url = urls[i] }
  end
  return out
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Chapter text
-- ═══════════════════════════════════════════════════════════════════════════
-- Primary: the SSR HTML the engine downloaded from /read/{bid}/{seq} —
--   h1.chapter-title + div.isTxt.chapter-content <p>…</p> paragraphs.
--   A VIP preview page carries a "part un-login" wall (后续精彩内容…) right
--   after the preview paragraphs.
-- Fallback: /api/book/read?bid=&cid={seq} → data.content (CRLF text), with
--   data.vip=1 + data.isAuth=false marking the same preview case.
-- VIP previews get a bilingual note appended — never a silent truncation.

local VIP_NOTE =
  "\n\n[VIP 章节预览 — 完整内容需登录QQ阅读App或开通会员]\n" ..
  "[VIP chapter preview — the full text requires a QQ Reading account " ..
  "or membership; the website serves only this opening to anonymous readers]"

local function parasFromHtml(html)
  local paras = {}
  local el = html_select_first(html, ".chapter-content")
  if not el then el = html_select_first(html, ".chapter-box") end
  if not el then return paras end
  for _, p in ipairs(html_select(el.html, "p")) do
    local t = string_clean(p.text or "")
    paras[#paras + 1] = t
  end
  return paras
end

local function parasFromApi(bid, seq)
  local j = apiGetJson("/api/book/read?bid=" .. bid .. "&cid=" .. tostring(seq))
  if type(j) ~= "table" or j.code ~= 0 or type(j.data) ~= "table" then
    return nil
  end
  local d = j.data
  local content = type(d.content) == "string" and d.content or ""
  if content == "" then
    return nil, (d.vip == 1) and (d.isAuth ~= true)
  end
  local paras = {}
  for line in string.gmatch(content, "[^\r\n]+") do
    local t = string_clean(line)
    if t ~= "" then paras[#paras + 1] = t end
  end
  return paras, (d.vip == 1) and (d.isAuth ~= true)
end

function getChapterText(html, url)
  if type(url) ~= "string" or url == "" then return "" end
  local bid, seq = string.match(url, "/read/(%d+)/(%d+)")
  if not bid or not seq then return "" end

  local paras, isVip = {}, false

  -- Primary: SSR HTML the engine fetched.
  if type(html) == "string" and html ~= "" then
    paras = parasFromHtml(html)
    -- VIP preview pages carry the un-login wall right after the preview.
    if string.find(html, "un-login", 1, true) ~= nil
       or string.find(html, "后续精彩内容", 1, true) ~= nil then
      isVip = true
    end
  end

  -- Fallback: the JSON API twin of the chapter page.
  if #paras == 0 then
    local apiParas, apiVip = parasFromApi(bid, seq)
    if apiParas and #apiParas > 0 then
      paras = apiParas
      isVip = apiVip or isVip
    end
  end

  -- Nothing readable at all → actionable error card (the app renders an
  -- open-in-browser button for the chapter URL).
  if #paras == 0 then
    if isVip then
      -- gated with no preview served at all
      return VIP_NOTE:sub(3)
    end
    if type(show_error) == "function" then
      pcall(show_error, "Chapter unreachable",
        "mshuku.read.qq.com did not serve this chapter. The site can be " ..
        "slow or briefly throttled — wait a moment and retry. If it keeps " ..
        "failing, open the chapter in the browser once, then come back.",
        url)
    end
    return ""
  end

  local out = {}
  for _, p in ipairs(paras) do
    if p ~= "" then out[#out + 1] = p end
  end
  if #out == 0 then return "" end
  local text = table.concat(out, "\n\n")
  if isVip then text = text .. VIP_NOTE end
  return text
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Engine hooks + settings
-- ═══════════════════════════════════════════════════════════════════════════

function getUserAgentPreset()
  return "Chrome Mobile"
end

function getSettingsSchema()
  local coverPref = get_preference(PREF_COVERS)
  if coverPref ~= "proxy" then coverPref = "direct" end
  return {
    {
      key = PREF_COVERS,
      type = "select",
      label = "Cover Images",
      current = coverPref,
      options = {
        { value = "direct", label = "Direct from Tencent CDN (recommended — fast, no hotlink wall)" },
        { value = "proxy",  label = "Via wsrv.nl image proxy (use if covers fail on your network)" }
      }
    },
    {
      key = PREF_VIPMARK,
      type = "select",
      label = "Mark VIP Chapters (VIP标注)",
      current = vipMarkEnabled() and "1" or "0",
      options = {
        { value = "1", label = "On (開) — preview-only chapter titles get an [VIP] prefix" },
        { value = "0", label = "Off (關) — plain titles" }
      }
    },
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

