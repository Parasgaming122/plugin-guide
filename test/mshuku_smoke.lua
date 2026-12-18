-- ═══════════════════════════════════════════════════════════════════════════
-- mshuku.lua live smoke test — runs inside NoveLaHarness (luaj sandbox with
-- REAL networking against mshuku.read.qq.com).
-- Usage: java -cp "lib/*:bin" NoveLaHarness plugins/mshuku.lua mshuku_smoke.lua
--
-- The site throttles datacenter IPs INTERMITTENTLY (some requests 0.3 s,
-- some stall for minutes), so every network section retries up to 3 times
-- and reports latency. Battery: metadata · hot board · category · rank ·
-- search (p1/p2) · detail getters · TOC + VIP marks · free chapter text
-- (real /read/ SSR HTML, engine path) · VIP preview · API fallback ·
-- settings schema.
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
local function skip(name, why)
  print("  SKIP  " .. name .. (why and ("  — " .. why) or ""))
end

local PROBE_BOOK_URL = "https://mshuku.read.qq.com/detail/1051238230" -- MC仙人 (168 ch, 96 free)
local PROBE_BIG_URL  = "https://mshuku.read.qq.com/detail/1033922296" -- 大唐：神级熊孩子 (1998 ch)

-- retry helper: fn() -> result table with .items/.hasNext (catalog/search
-- shapes) or nil. Retries when the result is empty-but-networky (the site
-- throttles randomly — a retry usually rides through).
local function retryList(fn, attempts)
  attempts = attempts or 3
  local last
  for i = 1, attempts do
    local t0 = os_time()
    last = fn()
    local ms = os_time() - t0
    if type(last) == "table" and type(last.items) == "table" and #last.items > 0 then
      return last, ms, i
    end
    print("    (attempt " .. i .. " empty/failed after " .. math.floor(ms) .. "ms)")
  end
  return last, 0, attempts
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
ok(version == "1.0.0", "version is string literal", tostring(version))
ok(id == "mshuku", "id", tostring(id))
ok(baseUrl == "https://mshuku.read.qq.com/", "baseUrl")

-- ── 2. catalog: Hot Board ──────────────────────────────────────────────────
print("══ 2. Catalog: Hot Board (default) ══")
local list, ms, tries = retryList(function() return getCatalogList(0) end)
local nList = type(list) == "table" and #(list.items or {}) or 0
ok(nList >= 15, "hot board page 1: >=15 items", nList .. " items, " .. math.floor(ms) .. "ms, try " .. tries)
if nList > 0 then
  ok(list.hasNext == true, "hasNext = true (board has 10 pages)")
  local b = list.items[1]
  ok(type(b.title) == "string" and #b.title > 0, "item title", b.title)
  ok(b.url ~= nil and string.find(b.url, "/detail/%d+") ~= nil, "item url /detail/{bid}", b.url)
  ok(b.cover ~= nil and string_starts_with(b.cover, "http"), "item cover present",
     string.sub(tostring(b.cover), 1, 48) .. "…")
end

-- ── 3. category filter (历史) ───────────────────────────────────────────────
print("══ 3. Category filter: 历史 (20028) ══")
local cat = retryList(function() return getCatalogFiltered(0, { category = "20028" }) end)
local nCat = type(cat) == "table" and #(cat.items or {}) or 0
ok(nCat >= 15, "category 历史 page 1: >=15 items", nCat .. " items")

-- ── 4. rank filter (月票榜) ─────────────────────────────────────────────────
print("══ 4. Rank filter: 月票榜 (553426) ══")
local rnk = retryList(function() return getCatalogFiltered(0, { rank = "553426" }) end)
local nRnk = type(rnk) == "table" and #(rnk.items or {}) or 0
ok(nRnk >= 15, "rank 月票榜 page 1: >=15 items", nRnk .. " items")

-- ── 5. search ───────────────────────────────────────────────────────────────
print("══ 5. Search: 大唐 ══")
local sr, srMs = retryList(function() return getCatalogSearch(0, "大唐") end)
local nSr = type(sr) == "table" and #(sr.items or {}) or 0
ok(nSr >= 15, "search page 1: >=15 items", nSr .. " items, " .. math.floor(srMs) .. "ms")
local sr2 = retryList(function() return getCatalogSearch(1, "大唐") end)
local nSr2 = type(sr2) == "table" and #(sr2.items or {}) or 0
ok(nSr2 >= 15, "search page 2: >=15 items (real pagination)", nSr2 .. " items")
if nSr > 0 and nSr2 > 0 then
  ok(sr.items[1].title ~= sr2.items[1].title, "page 2 differs from page 1",
     sr2.items[1].title)
end
-- no-match → clean empty (no crash, no error text leaking into items)
local none = getCatalogSearch(0, "zzqqxxxw")
ok(type(none) == "table" and #(none.items or {}) == 0, "no-match query → clean empty page")

-- ── 6. book detail getters ─────────────────────────────────────────────────
print("══ 6. Book detail: " .. PROBE_BOOK_URL .. " ══")
local t0 = os_time()
local title = getBookTitle(PROBE_BOOK_URL)
ok(type(title) == "string" and #title > 0, "title", tostring(title))
local cover = getBookCoverImageUrl(PROBE_BOOK_URL)
ok(cover ~= nil and string_starts_with(cover, "http"), "cover", string.sub(tostring(cover), 1, 48) .. "…")
local desc = getBookDescription(PROBE_BOOK_URL)
ok(type(desc) == "string" and #desc > 50, "description", #tostring(desc) .. " chars")
ok(desc ~= nil and string.find(desc, "作者") ~= nil, "description header has author")
local genres = getBookGenres(PROBE_BOOK_URL)
ok(type(genres) == "table" and #genres >= 1, "genres", table.concat(genres or {}, "/"))
local status = getBookStatus(PROBE_BOOK_URL)
ok(status ~= nil, "status", tostring(status))
local rating = getBookRating(PROBE_BOOK_URL)
ok(rating ~= nil and tonumber(rating) ~= nil, "rating", tostring(rating))
local upd = getBookLastUpdate(PROBE_BOOK_URL)
ok(upd ~= nil and string.find(upd, "^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "lastUpdate YYYY-MM-DD", tostring(upd))
local hash = getChapterListHash(PROBE_BOOK_URL)
ok(type(hash) == "string" and #hash > 0, "TOC hash", tostring(hash))
print("  (detail latency: " .. math.floor(os_time() - t0) .. "ms)")

-- ── 7. TOC ──────────────────────────────────────────────────────────────────
print("══ 7. Chapter list (MC仙人, 168 chapters) ══")
t0 = os_time()
local toc = getChapterList(PROBE_BOOK_URL)
local nToc = type(toc) == "table" and #toc or 0
ok(nToc == 168, "TOC = 168 chapters", nToc .. " chapters, " .. math.floor(os_time() - t0) .. "ms")
if nToc > 0 then
  ok(toc[1].url == "https://mshuku.read.qq.com/read/1051238230/1", "ch1 url", toc[1].url)
  ok(toc[168].url == "https://mshuku.read.qq.com/read/1051238230/168", "ch168 url", toc[168].url)
  ok(toc[168].title == "请假条", "ch168 title", tostring(toc[168].title))
  local vipCount = 0
  for i = 1, nToc do
    if string.sub(toc[i].title, 1, 5) == "[VIP]" then vipCount = vipCount + 1 end
  end
  ok(vipCount == 72, "72 [VIP]-marked chapters (96 free)", vipCount)
end

-- big book
print("══ 7b. Big book TOC (1998 chapters, one call) ══")
t0 = os_time()
local big = getChapterList(PROBE_BIG_URL)
local nBig = type(big) == "table" and #big or 0
ok(nBig == 1998, "big TOC = 1998 chapters", nBig .. " chapters, " .. math.floor(os_time() - t0) .. "ms")

-- ── 8. chapter text: engine path (real SSR HTML) ───────────────────────────
print("══ 8. Chapter text — free chapter 2 via real /read/ HTML ══")
local chUrl = "https://mshuku.read.qq.com/read/1051238230/2"
local html, hms = nil, 0
for i = 1, 2 do
  local t1 = os_time()
  local r = http_get(chUrl, { headers = { ["Referer"] = PROBE_BOOK_URL, ["Accept"] = "text/html" } })
  hms = os_time() - t1
  if r and r.success and type(r.body) == "string" and #r.body > 5000
     and string.find(r.body, "chapter%-content") then
    html = r.body
    break
  end
  print("    (html fetch attempt " .. i .. " failed after " .. math.floor(hms) .. "ms)")
end
if html then
  local txt = getChapterText(html, chUrl)
  ok(type(txt) == "string" and #txt > 500, "free chapter text extracted", #txt .. " chars, html " .. math.floor(hms) .. "ms")
  ok(txt ~= nil and string.find(txt, "贞观") ~= nil, "content spot-check (贞观)")
  ok(txt ~= nil and string.find(txt, "VIP 章节预览") == nil, "no VIP note on free chapter")
else
  skip("free chapter via SSR HTML", "site stalled on /read/ from this network — API fallback covers on-device")
end

-- ── 9. VIP preview (engine path) ────────────────────────────────────────────
print("══ 9. Chapter text — VIP chapter 120 (preview + note) ══")
local vipUrl = "https://mshuku.read.qq.com/read/1051238230/120"
local vhtml = nil
for i = 1, 2 do
  local r = http_get(vipUrl, { headers = { ["Referer"] = PROBE_BOOK_URL, ["Accept"] = "text/html" } })
  if r and r.success and type(r.body) == "string" and #r.body > 5000
     and string.find(r.body, "chapter%-content") then
    vhtml = r.body
    break
  end
  print("    (vip html fetch attempt " .. i .. " failed)")
end
if vhtml then
  local vtxt = getChapterText(vhtml, vipUrl)
  ok(type(vtxt) == "string" and #vtxt > 50, "VIP preview extracted", #vtxt .. " chars")
  ok(vtxt ~= nil and string.find(vtxt, "VIP 章节预览") ~= nil, "VIP note appended")
else
  skip("VIP preview via SSR HTML", "site stalled — verified via API fallback below")
end

-- ── 10. API fallback path (empty html) ─────────────────────────────────────
print("══ 10. Chapter text — API fallback (html unavailable) ══")
local ftxt = getChapterText("", chUrl)
ok(type(ftxt) == "string" and #ftxt > 500, "API fallback: free chapter text", #ftxt .. " chars")
ok(ftxt ~= nil and string.find(ftxt, "VIP 章节预览") == nil, "API fallback: no VIP note")
local vtxt2 = getChapterText("", vipUrl)
ok(type(vtxt2) == "string" and #vtxt2 > 50, "API fallback: VIP preview", #vtxt2 .. " chars")
ok(vtxt2 ~= nil and string.find(vtxt2, "VIP 章节预览") ~= nil, "API fallback: VIP note from flags")

-- ── 11. settings + filter list ──────────────────────────────────────────────
print("══ 11. Settings & filters ══")
local schema = getSettingsSchema()
ok(type(schema) == "table" and #schema == 5, "5 settings entries", #schema)
local fl = getFilterList()
ok(type(fl) == "table" and #fl == 2, "2 filter groups")
if type(fl) == "table" and fl[1] and fl[1].options then
  ok(#fl[1].options == 16, "16 category options", #fl[1].options)
end
if type(fl) == "table" and fl[2] and fl[2].options then
  ok(#fl[2].options == 10, "10 rank options", #fl[2].options)
end

print()
print("SMOKE " .. (failed == 0 and "GREEN" or "RED") .. ": " .. passed .. " PASS, " .. failed .. " FAIL")
if failed > 0 then os.exit(1) end
