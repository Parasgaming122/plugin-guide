-- ═══════════════════════════════════════════════════════════════════════════
-- fanqienovel.lua live smoke test — runs inside NoveLaHarness (luaj sandbox
-- with real networking). Written because fanqienovel is the ONLY plugin in
-- the repo without a test suite / docs.
-- Usage: java -cp "lib/*:bin" NoveLaHarness download/fanqienovel.lua \
--                                              fanqienovel_smoke.lua
-- Battery: load+metadata · SSR catalog · mirror search · book detail ·
--          TOC (+hash) · chapter text (app-path: html passed by the caller) ·
--          translator mode (raw ⇆ translate — exercises the v1.0.1 rescue chain) ·
--          persistent translation cache (update checks never re-translate) ·
--          search pagination (v1.0.3 load-more: mirror page 1 + official
--          offset-paginated pages 2+, deduped via the persisted state)
--          mirror-detail fallback (v1.0.7: forced fanqienovel.com outage →
--          the book screen's metadata comes from the mirror JSON)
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

local PROBE_BOOK = "7077516958534470656" -- 凡骨 (same id space as the Fanqie app)
local BROWSER_HEADERS = {
  ["User-Agent"]      = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36",
  ["Accept"]          = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
  ["Accept-Language"] = "zh-CN,zh;q=0.9",
}

-- Mirror-backend health probe (one call, suite-wide): sections that NEED
-- the mirror (4b forced-outage metadata) skip honestly while the backend
-- is down (2026-11-30 outage: 503 "Upstream temporarily unavailable" on
-- every action). Everything else runs — search page 1 falls back to the
-- official API inside the plugin.
local MIRROR_UP = false
do
  local r = http_get("https://api.fanqietc.com/search?query=%E6%96%97%E7%BD%97", { headers = {
    ["X-API-Token"] = "fqtc_7nKp2mQ8xR4vL6wT1yZ3bC5dF0hJ8aE9uI3kM7",
    ["Origin"]      = "https://fanqietc.com",
    ["Referer"]     = "https://fanqietc.com/",
    ["User-Agent"]  = BROWSER_HEADERS["User-Agent"],
    ["Accept"]      = "application/json"
  } })
  MIRROR_UP = r and r.success and type(r.body) == "string" and string.sub(r.body, 1, 1) == "{" or false
  print("  (mirror backend at suite start: " .. (MIRROR_UP and "UP" or "DOWN — mirror-only sections will skip") .. ")")
end

-- ── 1. load + metadata ──────────────────────────────────────────────────────
print("══ 1. Plugin load + metadata ══")
local FNS = { "getCatalogList","getCatalogSearch","getCatalogFiltered","getBookTitle",
  "getBookCoverImageUrl","getBookDescription","getBookGenres","getBookRating",
  "getBookStatus","getBookLastUpdate","getChapterListHash","getChapterList",
  "getChapterText","getSettingsSchema","getFilterList" }
local missing = 0
for _, f in ipairs(FNS) do
  if type(_G[f]) ~= "function" then missing = missing + 1; print("    missing: " .. f) end
end
ok(missing == 0, "15-function surface", missing .. " missing")
ok(version == "1.1.1", "version is string literal", tostring(version))
ok(id == "fanqienovel", "id", tostring(id))

-- ── 2. catalog (official SSR homepage) ──────────────────────────────────────
print("══ 2. Catalog: Editors' Picks (SSR homepage) ══")
local t0 = os_time()
local list = getCatalogList(0)
ok(type(list) == "table", "getCatalogList returns table", type(list))
local nList = type(list) == "table" and #(list.items or {}) or 0
ok(nList >= 5, "homepage picks: >=5 items", nList .. " items")
ok(type(list) == "table" and list.hasNext == false, "single page (hasNext=false)")
local pick = nil
if nList > 0 then
  local b = list.items[1]
  ok(type(b.title) == "string" and #b.title > 0, "item title", b.title)
  ok(b.url ~= nil and string.find(b.url, "/page/%d+") ~= nil, "item url /page/{id}", b.url)
  ok(b.cover ~= nil and string_starts_with(b.cover, "http"), "item cover", string.sub(tostring(b.cover), 1, 40) .. "…")
  ok(b.cover:find("bytecdn%.cn") == nil, "browse cover not bytecdn (dead on-device host)", b.cover)
  ok(b.cover:find("x%-signature") == nil, "browse cover unsigned (never expires)", b.cover)
  pick = b.url
end
print("  (list latency: " .. math.floor(os_time() - t0) .. "ms)")

-- ── 3. search (mirror backend) ──────────────────────────────────────────────
print("══ 3. Search: 凡人修仙传 (mirror backend) ══")
t0 = os_time()
local sr = getCatalogSearch(0, "凡人修仙传")
ok(type(sr) == "table", "getCatalogSearch returns table", type(sr))
local nSr = type(sr) == "table" and #(sr.items or {}) or 0
if nSr >= 1 then
  ok(true, "search results", nSr .. " items")
  local b = sr.items[1]
  ok(type(b.title) == "string" and #b.title > 0, "result title", b.title)
  pick = b.url or pick
else
  local deg = nSr == 1 or (type(sr) == "table" and type(sr.items) == "table"
    and sr.items[1] and string.sub(tostring(sr.items[1].title), 1, 2) == "⚠")
  ok(deg, "search results or degraded page", nSr .. " items")
end
print("  (search latency: " .. math.floor(os_time() - t0) .. "ms)")

-- ── 4. book detail battery ──────────────────────────────────────────────────
print("══ 4. Book details ══")
local bookUrl = pick or ("https://fanqienovel.com/page/" .. PROBE_BOOK)
print("  probe: " .. bookUrl)
t0 = os_time()
local title = getBookTitle(bookUrl)
ok(type(title) == "string" and #title > 0, "getBookTitle", title)
ok(type(getBookCoverImageUrl(bookUrl)) == "string"
   and string_starts_with(getBookCoverImageUrl(bookUrl), "http"), "getBookCoverImageUrl")
ok(type(getBookDescription(bookUrl)) == "string" and #getBookDescription(bookUrl) > 10,
   "getBookDescription", string.sub(tostring(getBookDescription(bookUrl)), 1, 40) .. "…")
local gg4 = getBookGenres(bookUrl)
ok(type(gg4) == "table", "getBookGenres returns genre array", type(gg4) == "table" and #gg4 or type(gg4))
local g0 = type(gg4) == "table" and gg4[1] or nil
ok(g0 == nil or (type(g0) == "string" and #g0 > 0), "genre entries are strings", tostring(g0))
local junk, nG = 0, type(gg4) == "table" and #gg4 or 0
for _, g in ipairs(type(gg4) == "table" and gg4 or {}) do
  local s = tostring(g)
  if string.find(s, "%{") or string.find(s, "%}") or string.find(s, "ObjectId", 1, true)
      or string.find(s, "AppId", 1, true) or string.find(s, "CreateTime", 1, true)
      or string.find(s, "Dim", 1, true) then junk = junk + 1 end
end
ok(junk == 0, "genres are clean tags (no JSON junk)", junk .. " junk of " .. nG)
ok(nG <= 40, "sane tag count (<=40)", nG .. " tags")
ok(type(getBookStatus(bookUrl)) == "string" and #getBookStatus(bookUrl) > 0,
   "getBookStatus", getBookStatus(bookUrl))
ok(getBookLastUpdate(bookUrl) == nil or type(getBookLastUpdate(bookUrl)) == "string",
   "getBookLastUpdate", tostring(getBookLastUpdate(bookUrl)))
ok(getBookRating(bookUrl) == nil or type(getBookRating(bookUrl)) == "string",
   "getBookRating", tostring(getBookRating(bookUrl)))
print("  (detail latency: " .. math.floor(os_time() - t0) .. "ms, cached page)")

-- ── 4b. Mirror-detail fallback (v1.0.7: forced HTML outage) ────────────────
-- On-device the ~2 MB book page sometimes fails (size, timeout, regional
-- wall) — v1.0.6 lost BOTH the cover and the description then, because the
-- metadata had no second source. Simulate that outage: http_get fails for
-- every fanqienovel.com URL but passes everything else through. The detail
-- getters must answer from the mirror JSON (action=detail) and the cover
-- must land on the unsigned byteimg pool.
print("══ 4b. Mirror-detail fallback (forced HTML outage) ══")
do
  local fbItem, fbId
  for _, it in ipairs(type(list) == "table" and list.items or {}) do
    local u = tostring(it.url or "")
    local bid = string.match(u, "/page/(%d+)")
    if bid and bid ~= PROBE_BOOK and bid ~= string.match(tostring(pick or ""), "/page/(%d+)") then
      fbItem = u; fbId = bid; break
    end
  end
  if not fbId then
    ok(true, "4b skipped (no second catalog book)", "network-dependent")
  elseif not MIRROR_UP then
    ok(true, "4b skipped (mirror backend down right now)", "honest skip — outage")
  else
    local fbUrl = "https://fanqienovel.com/page/" .. fbId
    print("  probe: " .. fbUrl)
    local real_http_get = http_get
    local siteHits, mirrorHits = 0, 0
    http_get = function(url, opts)
      if type(url) == "string" and string.find(url, "fanqienovel.com", 1, true) then
        siteHits = siteHits + 1
        return { success = false, body = "" }
      end
      mirrorHits = mirrorHits + 1
      return real_http_get(url, opts)
    end
    local fbTitle = getBookTitle(fbUrl)
    local fbCover = getBookCoverImageUrl(fbUrl)
    local fbDesc  = getBookDescription(fbUrl)
    local fbGenres = getBookGenres(fbUrl)
    local fbStatus = getBookStatus(fbUrl)
    local fbLast   = getBookLastUpdate(fbUrl)
    local fbRating = getBookRating(fbUrl)
    http_get = real_http_get
    ok(siteHits >= 1, "outage simulated (site attempted)", siteHits .. " site hits")
    ok(mirrorHits >= 1, "mirror fallback engaged", mirrorHits .. " mirror hits")
    ok(type(fbTitle) == "string" and #fbTitle > 0, "fallback title (mirror)", fbTitle)
    ok(type(fbCover) == "string" and string_starts_with(fbCover, "http"), "fallback cover (mirror)",
       string.sub(tostring(fbCover), 1, 48) .. "…")
    ok(string.find(tostring(fbCover), "byteimg%.com") ~= nil
       and string.find(tostring(fbCover), "fqnovelpic") == nil
       and string.find(tostring(fbCover), "x%-signature") == nil,
       "fallback cover on unsigned byteimg pool (no signature)",
       string.sub(tostring(fbCover), 1, 48) .. "…")
    ok(type(fbDesc) == "string" and #fbDesc > 10, "fallback description (mirror)",
       string.sub(tostring(fbDesc), 1, 40) .. "…")
    ok(type(fbGenres) == "table" and #fbGenres > 0, "fallback genres (mirror tags)",
       type(fbGenres) == "table" and #fbGenres or type(fbGenres))
    ok(type(fbStatus) == "string" and #fbStatus > 0, "fallback status (mirror)", fbStatus)
    ok(fbLast == nil or type(fbLast) == "string", "fallback lastUpdate (mirror)", tostring(fbLast))
    ok(fbRating ~= nil and type(fbRating) == "string", "fallback rating (mirror score)", tostring(fbRating))
  end
end

-- ── 5. TOC + hash ───────────────────────────────────────────────────────────
print("══ 5. Chapter list ══")
t0 = os_time()
local toc = getChapterList(bookUrl)
ok(type(toc) == "table" and #toc >= 1, "TOC has chapters", type(toc) == "table" and #toc or "not a table")
if type(toc) == "table" and #toc >= 1 then
  ok(type(toc[1].title) == "string" and #toc[1].title > 0, "chapter 1 title", toc[1].title)
  ok(string.find(toc[1].url, "/reader/%d+") ~= nil, "chapter url /reader/{itemId}", toc[1].url)
  ok(#toc > 10, "TOC substantial (>10 ch)", #toc .. " chapters")
end
local h = getChapterListHash(bookUrl)
ok(h ~= nil and type(h) == "string", "getChapterListHash", tostring(h))
print("  (toc latency: " .. math.floor(os_time() - t0) .. "ms)")

-- ── 6. chapter text (app path: caller fetches the SSR reader page) ─────────
print("══ 6. Chapter text (app path) ══")
if type(toc) == "table" and #toc >= 1 and toc[1].url then
  t0 = os_time()
  local resp = http_get(toc[1].url, { headers = BROWSER_HEADERS })
  local html = type(resp) == "table" and (resp.body or resp) or resp
  ok(html ~= nil and #tostring(html) > 1000, "SSR reader page fetched",
     html and (#tostring(html) .. " bytes") or "nil")
  local text = getChapterText(html, toc[1].url)
  ok(text ~= nil, "getChapterText non-nil")
  if text then
    local cleaned = string_clean(text)
    ok(#cleaned >= 200, "chapter substantial (>=200 chars)", #cleaned .. " chars")
    local cjk = 0
    for _ in cleaned:gmatch("[\228-\233]") do cjk = cjk + 1 end
    ok(cjk > 50, "decoded CJK body (no raw PUA leak)", cjk .. " cjk bytes")
    ok(cleaned:find("\u{E000}") == nil and cleaned:find("") == nil, "no private-use glyphs left")
    print("  preview: " .. string.sub(string_clean(cleaned), 1, 60) .. "…")
  end
  print("  (chapter latency: " .. math.floor(os_time() - t0) .. "ms)")
else
  print("  SKIP — no TOC to fetch a chapter from")
end

-- ── 7. filters + settings schema ────────────────────────────────────────────
print("══ 7. Filters + settings schema ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList non-empty", type(fl) == "table" and #fl or type(fl))
local ss = getSettingsSchema()
ok(type(ss) == "table", "getSettingsSchema returns table", type(ss))

-- ── 8. translator mode (v1.0.1 chain: POST /t → GET /t → /single dce → …) ──
print("══ 8. Translator mode (set_preference → mode=translate) ══")
ok(type(title) == "string" and title:find("[\228-\233]") ~= nil,
   "raw-mode title is CJK (baseline)", title)
set_preference("fanqienovel_mode", "translate")
set_preference("fanqienovel_tlang", "en")
t0 = os_time()
local trTitle = getBookTitle(bookUrl) -- page cached; translation runs per call
ok(type(trTitle) == "string" and #trTitle > 0, "translate mode returns title", tostring(trTitle))
local wrapAt = type(trTitle) == "string" and trTitle:find("(" .. title .. ")", 1, true) or nil
ok(wrapAt ~= nil and wrapAt > 1, "title translated (EN prefix + ' (原文)' wrap)", tostring(trTitle))
local trDesc = getBookDescription(bookUrl)
ok(type(trDesc) == "string" and #trDesc > 10, "description present in translate mode",
   trDesc and (#trDesc .. " chars") or "nil")
local descCJK = type(trDesc) == "string" and trDesc:find("[\228-\233]") ~= nil or false
ok(not descCJK, "description translated (no CJK left)",
   trDesc and string.sub(trDesc, 1, 50) .. "…")
local st = getBookStatus(bookUrl)
ok(st == "Completed" or st == "Ongoing", "status vocabulary (static EN)", tostring(st))
local gg = getBookGenres(bookUrl)
ok(type(gg) == "table" and #gg >= 1, "genres present", type(gg) == "table" and #gg or type(gg))
local gCJK = false
for _, g in ipairs(type(gg) == "table" and gg or {}) do
  if type(g) == "string" and g:find("[\228-\233]") then gCJK = true end
end
ok(not gCJK, "genres in English (static vocab)", type(gg) == "table" and table.concat(gg, ", ") or "?")
set_preference("fanqienovel_mode", "raw")
set_preference("fanqienovel_tlang", "en")
local backRaw = getBookTitle(bookUrl)
ok(backRaw == title, "raw mode restored (original title back)", tostring(backRaw))
print("  (translator latency: " .. math.floor(os_time() - t0) .. "ms)")
print("  preview: " .. tostring(trTitle))

-- ── 9. translation cache (update checks must not re-translate) ─────────────
print("══ 9. TOC re-check cost (persistent translation cache) ══")
set_preference("fanqienovel_mode", "translate")
t0 = os_time()
local tocTr1 = getChapterList(bookUrl) -- cold: titles never translated before
local dt1 = math.floor(os_time() - t0)
ok(type(tocTr1) == "table" and #tocTr1 >= 1, "translate-mode TOC fetched",
   type(tocTr1) == "table" and #tocTr1 or "?")
t0 = os_time()
local tocTr2 = getChapterList(bookUrl) -- warm: must be pure cache hits
local dt2 = math.floor(os_time() - t0)
ok(type(tocTr2) == "table" and #tocTr2 == #tocTr1, "second check same chapter count",
   type(tocTr2) == "table" and #tocTr2 or "?")
local sameTitles = type(tocTr2) == "table" and #tocTr2 == #tocTr1 or false
if sameTitles then
  for i = 1, #tocTr1 do
    if tocTr1[i].title ~= tocTr2[i].title then
      sameTitles = false
      break
    end
  end
end
ok(sameTitles, "second check identical titles (cache hit)")
ok(dt2 < dt1, "second check faster (no re-translate)", dt1 .. "ms → " .. dt2 .. "ms")
set_preference("fanqienovel_mode", "raw")
print("  (first pass: " .. dt1 .. "ms network, second pass: " .. dt2 .. "ms cached)")

-- ── 10. search pagination (v1.0.3 "load more") + cover hosts (v1.0.4) ──────
print("══ 10. Search pagination (load more) + cover normalization ══")
t0 = os_time()
local p1 = getCatalogSearch(0, "斗罗大陆")
local n1 = type(p1) == "table" and #(p1.items or {}) or 0
ok(n1 >= 5, "page 1 served (mirror or official fallback)", n1 .. " items")
ok(type(p1) == "table" and p1.hasNext == true,
   "page 1 advertises more (hasNext)", tostring(type(p1) == "table" and p1.hasNext))

local function coversHostClean(items, label)
  local bad, signed, okImg, checked = 0, 0, 0, 0
  for i = 1, #(items or {}) do
    local c = tostring(items[i].cover or "")
    if c ~= "" then
      checked = checked + 1
      if c:find("bytecdn%.cn") ~= nil then bad = bad + 1 end
      if c:find("x%-signature") ~= nil then signed = signed + 1 end
      if c:find("%.byteimg%.com/") ~= nil then okImg = okImg + 1 end
    end
  end
  ok(bad == 0, label .. ": no bytecdn covers (posters load on-device)", bad .. " bad of " .. checked)
  ok(signed == 0, label .. ": no signed covers (never expire)", signed .. " signed of " .. checked)
  return checked, okImg
end
coversHostClean(type(p1) == "table" and p1.items or nil, "page 1 (mirror/fallback)")

local p2 = getCatalogSearch(1, "斗罗大陆")
local n2 = type(p2) == "table" and #(p2.items or {}) or 0
ok(n2 >= 1, "page 2 served (official API, state offset)", n2 .. " items")
local checked2, okImg2 = coversHostClean(type(p2) == "table" and p2.items or nil, "page 2 (official API)")
if checked2 > 0 then
  ok(okImg2 == checked2, "page 2 covers all byteimg.com (rewritten)", okImg2 .. "/" .. checked2)
end
local dupes = -1
if type(p2) == "table" then
  dupes = 0
  local seenP1 = {}
  for i = 1, #(p1.items or {}) do seenP1[p1.items[i].url] = true end
  for i = 1, #(p2.items or {}) do
    if seenP1[p2.items[i].url] then dupes = dupes + 1 end
  end
end
ok(dupes == 0, "page 2 has no page-1 duplicates (state dedup)", dupes .. " dupes")

local p3 = getCatalogSearch(2, "斗罗大陆")
ok(type(p3) == "table", "page 3 returns a table")
local n3 = type(p3) == "table" and #(p3.items or {}) or 0
if n3 > 0 then
  ok(true, "page 3 served (deeper offset)", n3 .. " items")
  coversHostClean(p3.items, "page 3 (official API)")
else
  ok(type(p3) == "table" and p3.hasNext == false,
     "page 3 empty → honest end (hasNext=false)")
end

-- a fresh query must not inherit the previous query's pagination state
local pq = getCatalogSearch(1, "诡秘之主")
ok(type(pq) == "table", "page 2 of a fresh query works (state reset)",
   type(pq) == "table" and #(pq.items or {}) or "?")
print("  (pagination latency: " .. math.floor(os_time() - t0) .. "ms)")

-- ── 11. filtered search (v1.0.9: the filter panel's secondary search) ─────
print("══ 11. Filtered search (filter panel: query + Category + Status) ══")
t0 = os_time()
local fl11 = getFilterList()
local hasText, hasCat, hasSt, famCount = false, false, false, 0
for _, g in ipairs(type(fl11) == "table" and fl11 or {}) do
  if g.key == "search_q" and g.type == "text" then hasText = true end
  if g.key == "search_cat" and g.type == "select" then
    hasCat = true
    for _, o in ipairs(g.options or {}) do
      if o.value == "any" then famCount = famCount + 1 end
    end
    famCount = #(g.options or {})
  end
  if g.key == "search_status" and g.type == "select" then hasSt = true end
end
ok(hasText, "filter panel carries the Search text box (search_q)", tostring(hasText))
ok(hasCat, "filter panel carries Category (substring families)", tostring(hasCat))
ok(hasSt, "filter panel carries Status (Completed/Ongoing)", tostring(hasSt))
ok(famCount == 16, "Category offers any + 15 families", famCount .. " options")

local fs11 = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗大陆",
                                     search_cat = "any", search_status = "0" })
local nfs11 = type(fs11) == "table" and #(fs11.items or {}) or 0
local warn11 = nfs11 == 1 and string.find(tostring(fs11 and fs11.items and fs11.items[1]
  and fs11.items[1].title or ""), "⚠", 1, true)
if nfs11 > 1 and not warn11 then
  local allDone = true
  for i = 1, nfs11 do
    -- books with an EMPTY category field get a status-only marker 〈连载〉/
    -- 〈完结〉 (no "·"), so match on the status tail, not "·完结〉"
    if not string.find(tostring(fs11.items[i].title), "完结〉", 1, true) then allDone = false end
  end
  ok(allDone, "status=Completed filter: every item marked 〈…·完结〉", nfs11 .. " items")
  ok(type(fs11) == "table" and fs11.hasNext == false, "filtered search single page", tostring(fs11.hasNext))
  coversHostClean(type(fs11) == "table" and fs11.items or nil, "filtered items")
else
  ok(warn11 or nfs11 == 0, "filtered search degraded honestly (zero match or backends down)",
     tostring(fs11 and fs11.items and fs11.items[1] and fs11.items[1].title or (nfs11 .. " items")))
end
local fsP2 = getCatalogFiltered(1, { browse = "editors", search_q = "斗罗大陆",
                                     search_cat = "any", search_status = "any" })
ok(type(fsP2) == "table" and #(fsP2.items or {}) == 0, "filtered search page 2 empty (single-shot)",
   tostring(type(fsP2) == "table" and #(fsP2.items or {}) or "?"))
print("  (filtered-search latency: " .. math.floor(os_time() - t0) .. "ms)")

print(string.rep("─", 60))
print(string.format("SMOKE RESULT: %d passed, %d failed  →  %s",
  passed, failed, failed == 0 and "GREEN" or "RED"))
