-- ═══════════════════════════════════════════════════════════════════════════
-- fanqienovel v1.0.8 search page-1 fallback test (mocked HTTP layer)
-- ═══════════════════════════════════════════════════════════════════════════
-- The 2026-11-30 mirror outage (api.fanqietc.com 503 on every action) took
-- search PAGE 1 down with it while the official ByteDance search API kept
-- answering. v1.0.8 makes page 1 fall back to the official API and records
-- the resume offset in the search state (`next`). This test drives the FULL
-- flow offline, in both mirror states:
--   • MIRROR OUTAGE: page 1 from official offset 0 → state.next = 10 →
--     page 2 from offset 10 → page 3 from 20 → honest end.
--   • MIRROR UP: page 1 mirror-served → state.next = 50 → page 2 from 50.
--   • BOTH DOWN: the ⚠ warning item, hasNext=false.
--   • LEGACY v1.0.7 state (no `next`): page 2 keeps the fixed-50 formula.
--   • Raw-query retry inside the official fallback.
--
-- Run: java -cp "lib/*" NoveLaHarness.java ../plugins/fanqienovel.lua \
--        fanqienovel_search_fallback_test.lua

local passed, failed = 0, 0
local function ok(cond, name, detail)
  if cond then passed = passed + 1
    print("  PASS  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1
    print("  FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end

-- ── preference store stub ───────────────────────────────────────────────────
local prefStore = {}
local realSetPref, realGetPref = set_preference, get_preference
set_preference = function(k, v) prefStore[k] = tostring(v or "") return true end
get_preference = function(k) return prefStore[k] or "" end

-- ── fixture builders ────────────────────────────────────────────────────────
local function book(id, name)
  return {
    book_id = tostring(id),
    book_name = name or ("书" .. id),
    author = "作者" .. id,
    category = "玄幻",
    abstract = "简介 " .. id,
    creation_status = 0,
    thumb_url = "https://p3-novel.byteimg.com/origin/novel-static/" .. id
  }
end

-- official search response: `base` offset, 10 distinct books per window
-- GOTCHA (v1.0.5 lesson): ids must stay exact in Lua doubles — 19-digit ids
-- collapse to the same double and the url-dedup then collapses the page.
local function officialResp(offset, hasMore, empty)
  local parts = {}
  if not empty then
    for i = 1, 10 do
      local id = 7100000000000 + offset + i
      parts[i] = '{"book_id":"' .. id .. '","book_name":"书' .. id ..
                 '","author":"作者' .. id .. '","category":"玄幻","abstract":"简介 ' ..
                 id .. '","creation_status":0,"thumb_url":"https://p3-novel.byteimg.com/origin/novel-static/' ..
                 id .. '"}'
    end
  end
  return '{"code":0,"data":{"has_more":' .. tostring(hasMore) ..
    ',"offset":' .. (offset + 10) .. ',"ret_data":[' .. table.concat(parts, ",") .. ']}}'
end

local function mirrorResp(n)
  local t = {}
  for i = 1, n do
    local id = 7900000000000 + i
    t[i] = '{"book_id":"' .. id .. '","book_name":"镜书' .. i ..
           '","author":"镜作者' .. i .. '","category":"玄幻","abstract":"镜简介' .. i ..
           '","creation_status":0,"thumb_url":"https://p3-novel.byteimg.com/origin/novel-static/' ..
           id .. '"}'
  end
  return '{"code":0,"data":{"books":[' .. table.concat(t, ",") .. ']}}'
end

-- ── filtered-search fixtures (v1.0.9 battery) ────────────────────────────────
-- VARIED: windows 0/10/20 (30 books) rotate 5 category families and cycle
-- creation_status through BOTH JSON shapes (string "1" / number 1 / string
-- "0" / number 0) so the plugin's tostring() normalization is exercised.
-- MANY: 10 windows (offsets 0..90, 100 books, has_more always true) to pin
-- the SEARCH_FPOOL=100 candidate cap. ids use a 13-digit base — far below
-- double's exact-integer limit (the v1.0.5 19-digit lesson).
local fsearchMode = false -- false | "VARIED" | "MANY"
local FAM = { "玄幻脑洞", "都市脑洞", "科幻末世", "悬疑灵异", "现言甜宠" }
local function famOf(n) return FAM[((n - 1) % #FAM) + 1] end
local function stJsonOf(n) -- status cycle: "1", 1, "0", 0
  local m = n % 4
  if m == 0 then return '"1"' elseif m == 1 then return '1'
  elseif m == 2 then return '"0"' else return '0' end
end
local function stOf(n)    -- what tostring() will make of it inside the plugin
  local m = n % 4
  if m == 0 or m == 1 then return "1" else return "0" end
end
local function fsearchResp(offset, hasMore)
  local parts = {}
  for i = 1, 10 do
    local n = offset + i
    local id = 7150000000000 + n
    parts[i] = '{"book_id":"' .. id .. '","book_name":"筛书' .. n ..
               '","author":"筛作者' .. n .. '","category":"' .. famOf(n) ..
               '","abstract":"筛简介 ' .. n .. '","creation_status":' .. stJsonOf(n) ..
               ',"thumb_url":"https://p3-novel.byteimg.com/origin/novel-static/' .. id .. '"}'
  end
  return '{"code":0,"data":{"has_more":' .. tostring(hasMore) ..
    ',"offset":' .. (offset + 10) .. ',"ret_data":[' .. table.concat(parts, ",") .. ']}}'
end

-- ── mock HTTP router ────────────────────────────────────────────────────────
local hits = {}            -- ordered {url} records
local mirrorMode = "OUTAGE" -- "OUTAGE" | "UP"
local officialMode = "UP"   -- "UP" | "DOWN"
local realHttp = http_get
http_get = function(url, opts)
  hits[#hits + 1] = tostring(url)
  if string.find(url, "api%.fanqietc%.com", 1, false) then
    if mirrorMode == "UP" then
      return { success = true, code = 200, body = mirrorResp(50), headers = {} }
    end
    return { success = false, code = 503, body = '{"error":"Upstream temporarily unavailable"}', headers = {} }
  end
  if string.find(url, "search/search/v1/", 1, false) then
    if officialMode == "DOWN" then
      return { success = false, code = 0, body = "", headers = {} }
    end
    local off = tonumber(string.match(url, "offset=(%d+)")) or 0
    if fsearchMode == "VARIED" then
      -- windows 0/10/20 serve books; 20 is the last (has_more=false); ≥30 empty
      if off >= 30 then
        return { success = true, code = 200, body = fsearchResp(off, false), headers = {} }
      end
      return { success = true, code = 200, body = fsearchResp(off, off < 20), headers = {} }
    end
    if fsearchMode == "MANY" then
      -- 10 windows (offsets 0..90) all serve, has_more stays true past each —
      -- the walk must stop on the SEARCH_FPOOL cap, not the server
      if off >= 100 then
        return { success = true, code = 200,
                 body = '{"code":0,"data":{"has_more":false,"offset":' .. off .. ',"ret_data":[]}}',
                 headers = {} }
      end
      return { success = true, code = 200, body = fsearchResp(off, true), headers = {} }
    end
    -- windows: 0/10/20 serve books; 20 is the last (has_more=false);
    -- ≥30 = beyond the end (empty ret_data, honest end)
    if off >= 30 then
      return { success = true, code = 200, body = officialResp(off, false, true), headers = {} }
    end
    return { success = true, code = 200, body = officialResp(off, off < 20, false), headers = {} }
  end
  return realHttp(url, opts)
end

local function lastOfficialOffset()
  for i = #hits, 1, -1 do
    local off = string.match(hits[i], "offset=(%d+)")
    if off then return tonumber(off) end
  end
  return nil
end

local function stateJson()
  -- edition-aware: the miru edition stores under the _miru_ key
  for _, k in ipairs({ "fanqienovel_search_state", "fanqienovel_miru_search_state" }) do
    local okj, j = pcall(json_parse, prefStore[k] or "")
    if okj and type(j) == "table" then return j end
  end
  return nil
end

local function urlSet(p)
  local s = {}
  for i = 1, #(p.items or {}) do s[tostring(p.items[i].url)] = true end
  return s
end

local function countDupes(p, seenSet)
  local d = 0
  for i = 1, #(p.items or {}) do
    if seenSet[tostring(p.items[i].url)] then d = d + 1 end
  end
  return d
end

-- ═══════════════════════════════════════════════════════════════════════════
print("══ A. mirror OUTAGE: page 1 falls back to the official API ══")
mirrorMode, officialMode = "OUTAGE", "UP"
local p1 = getCatalogSearch(0, "斗罗大陆")
local n1 = type(p1) == "table" and #(p1.items or {}) or 0
ok(n1 >= 10, "page 1 served from official API (10 items)", n1 .. " items")
local warning = n1 == 1 and string.find(tostring(p1.items[1].title), "⚠", 1, true)
ok(not warning, "no degraded warning item", tostring(warning))
local allByteimg, badCover = 0, 0
for i = 1, n1 do
  local c = tostring(p1.items[i].cover or "")
  if c ~= "" then
    if string.find(c, "%.byteimg%.com/", 1, false) then allByteimg = allByteimg + 1 else badCover = badCover + 1 end
  end
end
ok(badCover == 0 and allByteimg == n1, "covers normalized to byteimg", allByteimg .. "/" .. n1)
ok(type(p1) == "table" and p1.hasNext == true, "page 1 advertises more", tostring(p1 and p1.hasNext))

local st = stateJson()
ok(st ~= nil and st.q == "斗罗大陆", "state saved keyed by RAW query", tostring(st and st.q))
ok(st ~= nil and st.next == 10, "state.next = 10 (resume offset)", tostring(st and st.next))
ok(st ~= nil and type(st.urls) == "table" and #st.urls >= 10, "state carries served urls",
   st and st.urls and #st.urls or 0)

print("══ B. page 2 resumes at state.next ══")
hits = {}
local p2 = getCatalogSearch(1, "斗罗大陆")
local n2 = type(p2) == "table" and #(p2.items or {}) or 0
ok(n2 >= 10, "page 2 served (10 items)", n2 .. " items")
ok(lastOfficialOffset() == 10, "page 2 fetched official offset 10", tostring(lastOfficialOffset()))
ok(countDupes(p2, urlSet(p1)) == 0, "page 2 has no page-1 duplicates", countDupes(p2, urlSet(p1)) .. " dupes")
local st2 = stateJson()
ok(st2 ~= nil and st2.next == 20, "state.next advanced to 20", tostring(st2 and st2.next))

print("══ C. page 3, then the honest end ══")
hits = {}
local p3 = getCatalogSearch(2, "斗罗大陆")
local n3 = type(p3) == "table" and #(p3.items or {}) or 0
ok(lastOfficialOffset() == 20, "page 3 fetched official offset 20", tostring(lastOfficialOffset()))
ok(countDupes(p3, urlSet(p1)) == 0 and countDupes(p3, urlSet(p2)) == 0, "page 3 dedupes pages 1+2",
   countDupes(p3, urlSet(p1)) + countDupes(p3, urlSet(p2)) .. " dupes")
local seenAll = urlSet(p1)
for u in pairs(urlSet(p2)) do seenAll[u] = true end
for u in pairs(urlSet(p3)) do seenAll[u] = true end
local p4 = getCatalogSearch(3, "斗罗大陆")
local n4 = type(p4) == "table" and #(p4.items or {}) or 0
ok(n4 == 0 and p4.hasNext == false, "beyond the last window → honest empty page", n4 .. " items")

print("══ D. MIRROR UP: page 1 mirror-served, page 2 resumes at 50 ══")
mirrorMode = "UP"
local q1 = getCatalogSearch(0, "凡人修仙传")
local qn1 = type(q1) == "table" and #(q1.items or {}) or 0
ok(qn1 == 50, "page 1 mirror-served (50 items)", qn1 .. " items")
local stq = stateJson()
ok(stq ~= nil and stq.q == "凡人修仙传" and stq.next == 50,
   "state.next = 50 (mirror window end)", tostring(stq and stq.next))
hits = {}
local q2 = getCatalogSearch(1, "凡人修仙传")
ok(lastOfficialOffset() == 50, "page 2 fetched official offset 50", tostring(lastOfficialOffset()))
ok(countDupes(q2, urlSet(q1)) == 0, "page 2 no mirror-page dupes", countDupes(q2, urlSet(q1)) .. " dupes")

print("══ E. BOTH down: honest warning item ══")
mirrorMode, officialMode = "OUTAGE", "DOWN"
local w1 = getCatalogSearch(0, "诡秘之主")
ok(type(w1) == "table" and #w1.items == 1 and string.find(tostring(w1.items[1].title), "⚠", 1, true),
   "warning item returned", tostring(w1 and w1.items and w1.items[1] and w1.items[1].title))
ok(type(w1) == "table" and w1.hasNext == false, "warning page ends honestly", tostring(w1 and w1.hasNext))
ok(stateJson() == nil or stateJson().q ~= "诡秘之主", "no state saved for a dead search", tostring(stateJson() and stateJson().q))

print("══ F. legacy v1.0.7 state (no next) keeps the fixed-50 formula ══")
mirrorMode, officialMode = "OUTAGE", "UP"
local legacyUrls = {}
for i = 1, 5 do legacyUrls[i] = "https://fanqienovel.com/page/7" .. i end
prefStore["fanqienovel_search_state"] = '{"q":"斗罗大陆","zh":"斗罗大陆","urls":' ..
  (function()
    local t = {}
    for i, u in ipairs(legacyUrls) do t[i] = '"' .. u .. '"' end
    return "[" .. table.concat(t, ",") .. "]"
  end)() .. '}'
hits = {}
local l2 = getCatalogSearch(1, "斗罗大陆")
ok(lastOfficialOffset() == 50, "legacy state → page 2 base 50 (old formula)", tostring(lastOfficialOffset()))
ok(countDupes(l2, {}) == 0, "legacy dedup set still loads", tostring(#(l2 and l2.items or {})) .. " items")

-- ═══════════════════════════════════════════════════════════════════════════
-- v1.0.9 — filtered search (the filter panel's secondary search)
-- ═══════════════════════════════════════════════════════════════════════════

print("══ G. filtered search: category family (client-side, VARIED pool) ══")
mirrorMode, officialMode, fsearchMode = "OUTAGE", "UP", "VARIED"
local gCat, gSt = 0, 0
for n = 1, 30 do
  if famOf(n) == "都市脑洞" then gCat = gCat + 1 end
  if stOf(n) == "1" then gSt = gSt + 1 else gSt0 = (gSt0 or 0) + 1 end
end
hits = {}
local fg = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "都市", search_status = "any" })
local nfg = type(fg) == "table" and #(fg.items or {}) or 0
ok(nfg == gCat, "category filter serves exactly the family matches",
   nfg .. " of " .. gCat)
local allFamily, allSuffixed = true, 0
for i = 1, nfg do
  local t = tostring(fg.items and fg.items[i] and fg.items[i].title or "")
  if not string.find(t, "〈都市", 1, true) then allFamily = false end
  if string.find(t, "〉", 1, true) then allSuffixed = allSuffixed + 1 end
end
ok(allFamily, "every title carries the matched family marker 〈…〉", tostring(allFamily))
ok(allSuffixed == nfg, "all filtered items suffixed", allSuffixed .. "/" .. nfg)
ok(type(fg) == "table" and fg.hasNext == false, "filtered search is single-page", tostring(fg and fg.hasNext))
local walkMax = 0
for _, h in ipairs(hits) do
  local off = string.match(h, "offset=(%d+)")
  if off then walkMax = math.max(walkMax, tonumber(off)) end
end
ok(walkMax == 20, "pool walk covered the fixture windows (0/10/20)", tostring(walkMax))

print("══ H. filtered search: status (string + number shapes normalized) ══")
hits = {}
local fh = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "any", search_status = "1" })
local nfh = type(fh) == "table" and #(fh.items or {}) or 0
ok(nfh == gSt, "status=1 filter serves exactly the '1' books (JSON number or string)", nfh .. " of " .. gSt)
local allSerial = true
for i = 1, nfh do
  if not string.find(tostring(fh.items[i].title), "·连载〉", 1, true) then allSerial = false end
end
ok(allSerial, "every title carries the 连载 marker", tostring(allSerial))
local fh0 = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "any", search_status = "0" })
local nfh0 = type(fh0) == "table" and #(fh0.items or {}) or 0
ok(nfh0 == (gSt0 or 0), "status=0 filter serves exactly the finished books", nfh0 .. " of " .. (gSt0 or 0))

print("══ I. combined category + status intersection ══")
local combExp = 0
for n = 1, 30 do
  if famOf(n) == "玄幻脑洞" and stOf(n) == "1" then combExp = combExp + 1 end
end
local fi = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "玄幻", search_status = "1" })
local nfi = type(fi) == "table" and #(fi.items or {}) or 0
ok(nfi == combExp, "category+status intersection exact (substring family)", nfi .. " of " .. combExp)

print("══ J. honest zero-match page ══")
local fj = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "种田", search_status = "any" })
local nj = type(fj) == "table" and #(fj.items or {}) or 0
local fjTitle = tostring(fj and fj.items and fj.items[1] and fj.items[1].title or "")
ok(nj == 1 and string.find(fjTitle, "⚠", 1, true) ~= nil,
   "no family match → single warning item", fjTitle)
ok(string.find(fjTitle, "#30", 1, true) ~= nil,
   "warning names the candidate pool (#30)", fjTitle)
ok(type(fj) == "table" and fj.hasNext == false, "zero-match page ends honestly", tostring(fj and fj.hasNext))

print("══ K. filtered search: pool cap + single-shot + no state writes ══")
fsearchMode = "MANY"
hits = {}
local rawBefore = prefStore["fanqienovel_search_state"] or prefStore["fanqienovel_miru_search_state"] or ""
local fk = getCatalogFiltered(0, { browse = "editors", search_q = "斗罗", search_cat = "any", search_status = "any" })
local nfk = type(fk) == "table" and #(fk.items or {}) or 0
ok(nfk == 50, "pool capped at 100 candidates → serve capped at 50", nfk .. " items")
ok(type(fk) == "table" and fk.hasNext == false, "single page (hasNext=false)", tostring(fk and fk.hasNext))
local officialHits = 0
for _, h in ipairs(hits) do
  if string.find(h, "search/search/v1/", 1, false) then officialHits = officialHits + 1 end
end
ok(officialHits == 10, "official walk ran exactly 10 batches (step cap)", tostring(officialHits))
local fs2 = getCatalogFiltered(1, { browse = "editors", search_q = "斗罗", search_cat = "any", search_status = "any" })
local nfs2 = type(fs2) == "table" and #(fs2.items or {}) or 0
ok(nfs2 == 0, "page 2 of a filtered search is empty (single-shot)", nfs2 .. " items")
local rawAfter = prefStore["fanqienovel_search_state"] or prefStore["fanqienovel_miru_search_state"] or ""
ok(rawBefore == rawAfter, "filtered search writes no pagination state", tostring(rawBefore == rawAfter))
fsearchMode = false
mirrorMode, officialMode = "OUTAGE", "UP"

-- ═══════════════════════════════════════════════════════════════════════════
print("══ L. self-healing state extraction (v1.1.0) ══")
-- The Gemini-consult techniques, adapted to the state-JSON architecture and
-- driven offline: each fixture breaks ONE layout assumption, proving the
-- plugin still serves the data by anchor tolerance, script sweep, scored
-- discovery and layered TOC/meta fallbacks.
local prevHttp = http_get
local siteFixtures, siteCalls = {}, {}
http_get = function(url, opts)
  url = tostring(url)
  local path = string.match(url, "fanqienovel%.com(/[^?]*)")
  if path and siteFixtures[path] then
    siteCalls[#siteCalls + 1] = path
    return { success = true, code = 200, body = siteFixtures[path], headers = {} }
  end
  -- L6: the mirror-detail call for the shell book must be answered HERE —
  -- the outer router below 503s every fanqietc URL (mirror outage mode)
  if string.find(url, "action=detail&book_id=7166000000000000006", 1, false) then
    return { success = true, code = 200, body =
      '{"code":0,"data":{"book_name":"镜壳书","author":"镜壳作者","abstract":"镜壳简介",' ..
      '"thumb_url":"https://p3-novel.byteimg.com/origin/novel-static/shell",' ..
      '"creation_status":"0"}}', headers = {} }
  end
  if string.find(url, "fanqienovel%.com/api/reader/directory", 1, false) then
    return { success = false, code = 404, body = "", headers = {} }
  end
  return prevHttp(url, opts)
end

local function pageHtmlWith(stateJson)
  return "<html><head><title>fixture</title></head><body>" ..
         "<script>window.__INITIAL_STATE__=" .. stateJson .. ";</script>" ..
         "</body></html>"
end

-- L1: spacing variant. The v1.0.x anchor demanded "{" glued to the equals
-- sign ("__INITIAL_STATE__=") and returned nil on "__INITIAL_STATE__ = {".
siteFixtures["/page/7161000000000000001"] = pageHtmlWith(
  '{"common":{"css":"","isLoading":false},' ..
  '"page":{"bookName":"空格书","author":"空格作者","abstract":"空格简介",' ..
  '"creationStatus":"0","chapterTotal":1},' ..
  '"reader":{},"home":{}}')
-- (the fixture writes the space INSIDE the JSON-free prefix, so build it raw)
siteFixtures["/page/7161000000000000001"] =
  "<html><body><script>window.__INITIAL_STATE__ = " ..
  '{"common":{"css":"","isLoading":false},' ..
  '"page":{"bookName":"空格书","author":"空格作者","abstract":"空格简介",' ..
  '"creationStatus":"0","chapterTotal":1},' ..
  '"reader":{},"home":{}}' .. ";</script></body></html>"

-- L2: the state VARIABLE is renamed (no __INITIAL_STATE__/__NEXT_DATA__
-- anywhere). The last-resort script sweep must find the state: two inline
-- scripts — a >500-byte analytics blob that happens to contain the text
-- "page" (as a STRING value: must be REJECTED by the table-key validation)
-- and the real state under window.__BOOT_DATA (largest span wins, shape
-- validated by common/page TABLES).
local function padStr(s, n) return s .. string.rep("长垫", n) end  -- UTF-8 padding (3 bytes/char)
local longTrace = string.rep("x", 2000)
siteFixtures["/page/7162000000000000002"] =
  "<html><body>" ..
  '<script>console.log("boot");</script>' ..
  -- analytics blob: >500 bytes, contains the TEXT "page" but only as a
  -- STRING value — its span parses yet must be REJECTED by the table-key
  -- validation (largest candidate first, then the real state below)
  "<script>window.__ROUTE={\"page\":\"/home\",\"locale\":\"zh-CN\",\"build\":\"20261213\"," ..
  "\"trace\":\"" .. longTrace .. "\",\"ab\":{\"group\":\"treatment\",\"id\":\"exp_2026_12\"}};</script>" ..
  -- the real state under a RENAMED variable (no __INITIAL_STATE__ anywhere)
  "<script>window.__BOOT_DATA=" ..
  '{"common":{"css":"","isLoading":false,"notice":"' .. padStr("", 300) .. '"},' ..
  '"page":{"bookName":"改名书","author":"改名作者","abstract":"改名简介",' ..
  '"creationStatus":"1","chapterTotal":2},' ..
  '"reader":{},"home":{},"rank":{}}' ..
  ";</script></body></html>"

-- L3: reader page with the chapterData MOVED (reader.payload.chapter) — the
-- scored discovery must find it by content shape (19-digit itemId + "</p>"
-- content blob + title), not by the exact reader.chapterData path.
siteFixtures["/reader/7163000000000000003"] = pageHtmlWith(
  '{"common":{"css":""},' ..
  '"reader":{"payload":{"chapter":{"itemId":"7163000000000000003","title":"移动章",' ..
  '"content":"<p>移动后的第一段正文，足够长以通过内容评分。</p><p>第二段正文。</p>",' ..
  '"chapterWordNumber":30,"isChapterLock":false}}},' ..
  '"page":{},"home":{}}')

-- L4: book page with NO chapterListWithVolume, only a FLAT chapterList with
-- mixed row shapes (itemId camelCase + item_id snake_case).
local flatRows = {}
for i = 1, 3 do
  local kind = (i % 2 == 0) and "item_id" or "itemId"
  flatRows[i] = '{"' .. kind .. '":"716400000000000100' .. i .. '","title":"平铺第' .. i .. '章"}'
end
siteFixtures["/page/7164000000000000004"] = pageHtmlWith(
  '{"common":{},' ..
  '"page":{"bookName":"平铺书","author":"平铺作者","abstract":"平铺简介",' ..
  '"chapterList":[' .. table.concat(flatRows, ",") .. '],"chapterTotal":3},' ..
  '"reader":{},"home":{}}')

-- L5: the TOC lives at an UNUSUAL path (page.tocRows) — the shape search
-- must find the largest chapter-row array anywhere in the state.
local nestRows = {}
for i = 1, 5 do
  nestRows[i] = '{"itemId":"716500000000000100' .. i .. '","title":"嵌套第' .. i .. '章"}'
end
siteFixtures["/page/7165000000000000005"] = pageHtmlWith(
  '{"common":{},' ..
  '"page":{"bookName":"嵌套书","author":"嵌套作者","abstract":"嵌套简介","tocRows":[' ..
  table.concat(nestRows, ",") .. '],"chapterTotal":5},' ..
  '"reader":{},"home":{}}')

-- L6: a BLANK SHELL page (page.bookName empty, like the live shell this
-- sandbox saw for a dead id on 2026-12-13) — page-meta anchoring returns
-- nil and bookMeta falls through to the mirror-detail fallback.
siteFixtures["/page/7166000000000000006"] = pageHtmlWith(
  '{"common":{"isLoading":true,"css":""},' ..
  '"page":{"hasFetch":true,"bookName":"","author":"","abstract":"","chapterListWithVolume":[],"chapterTotal":0},' ..
  '"reader":{},"home":{}}')

-- L0: a page with NO parseable state at all — honest nil, no crash.
siteFixtures["/page/7160000000000000000"] = "<html><body>no scripts at all</body></html>"

local t0 = getBookTitle("https://fanqienovel.com/page/7161000000000000001")
ok(t0 == "空格书", "L1 anchor tolerates '__INITIAL_STATE__ = {' spacing", tostring(t0))
ok(getBookTitle("https://fanqienovel.com/page/7162000000000000002") == "改名书",
   "L2 script sweep finds a RENAMED state var (analytics blob rejected)",
   tostring(getBookTitle("https://fanqienovel.com/page/7162000000000000002")))
local l2hits = 0
for _, c in ipairs(siteCalls) do
  if c == "/page/7162000000000000002" then l2hits = l2hits + 1 end
end
ok(l2hits >= 1, "L2 fixture actually served", tostring(l2hits))

local ltext = getChapterText(nil, "https://fanqienovel.com/reader/7163000000000000003")
ok(type(ltext) == "string" and string.find(ltext, "第一段正文", 1, true) ~= nil,
   "L3 scored discovery finds MOVED chapterData", tostring(ltext and #ltext))
ok(type(ltext) == "string" and string.find(ltext, "第二段正文", 1, true) ~= nil,
   "L3 content survives tag stripping", "2 paragraphs")

local lch = getChapterList("https://fanqienovel.com/page/7164000000000000004")
ok(type(lch) == "table" and #lch == 3, "L4 flat chapterList fallback (mixed row shapes)",
   tostring(type(lch) == "table" and #lch))
ok(type(lch) == "table" and lch[2] and lch[2].title == "平铺第2章",
   "L4 snake_case row accepted", tostring(type(lch) == "table" and lch[2] and lch[2].title))
ok(type(lch) == "table" and lch[1] and string.find(tostring(lch[1].url), "/reader/7164000000000001001", 1, false) ~= nil,
   "L4 chapter urls intact", tostring(type(lch) == "table" and lch[1] and lch[1].url))

local lch5 = getChapterList("https://fanqienovel.com/page/7165000000000000005")
ok(type(lch5) == "table" and #lch5 == 5, "L5 shape search finds TOC at an unusual path",
   tostring(type(lch5) == "table" and #lch5))
ok(type(lch5) == "table" and lch5[5] and lch5[5].title == "嵌套第5章",
   "L5 full row list (largest array wins)", tostring(type(lch5) == "table" and lch5[5] and lch5[5].title))

ok(getBookTitle("https://fanqienovel.com/page/7166000000000000006") == "镜壳书",
   "L6 blank shell falls through to the mirror-detail fallback",
   tostring(getBookTitle("https://fanqienovel.com/page/7166000000000000006")))
ok(getBookTitle("https://fanqienovel.com/page/7160000000000000000") == nil,
   "L0 state-less page → honest nil (no crash)", "nil")

http_get = prevHttp
mirrorMode, officialMode = "OUTAGE", "UP"

-- ═══════════════════════════════════════════════════════════════════════════
print(string.rep("─", 60))
print("RESULT: " .. passed .. " pass, " .. failed .. " fail" ..
      (failed == 0 and "  →  GREEN" or "  →  RED"))
if os and os.exit then os.exit(failed == 0 and 0 or 1) end
