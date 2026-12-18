-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_wtrlab.lua — LIVE smoke for wtrlab-miru (recreated 2026-12-14)
-- The original untracked suite (23 checks, GREEN 2026-12-12) was lost with the
-- sandbox recycle; this rebuild mirrors its shape: catalog (HTML route), the
-- Honghuang tag end-to-end, book details, TOC with canonical /tts URLs, and
-- chapter text in both URL forms. Drift-tolerant thresholds per the standing
-- wtr-lab site-version convention (docs/wtrlab_site_versions.md).
-- ═══════════════════════════════════════════════════════════════════════════
local passed, failed, skipped = 0, 0, 0
local function ok(cond, name, detail)
  if cond then
    passed = passed + 1
    print("  PASS  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else
    failed = failed + 1
    print("  FAIL  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  end
end
local function skip(name, why)
  skipped = skipped + 1
  print("  SKIP  " .. name .. "  (" .. why .. ")")
end

local BOOK = "https://wtr-lab.com/en/novel/93618/primordial-era-transcending-to-the-heavens-im-not-signing-the-investiture-of-the-gods"
local CH_CANONICAL = "https://wtr-lab.com/en/novel/93618/primordial-era/tts?service=ai#chapter-1"
local CH_LEGACY = "https://wtr-lab.com/en/novel/93618/primordial-era/chapter-1"

print("══ 1. metadata + surfaces ══")
ok(id == "wtrlab-miru", "id", tostring(id))
ok(version == "1.2.5-miru.1", "version", tostring(version))
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc or type(sc))
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList", fl and #fl or type(fl))

print("══ 2. catalog list (HTML novel-list route) ══")
local t0 = os_time()
local cat = getCatalogList(0)
ok(type(cat) == "table" and type(cat.items) == "table" and #cat.items > 0,
   "getCatalogList(0) has items", cat and cat.items and #cat.items or "nil")
local firstOk = false
if cat and cat.items and #cat.items > 0 then
  local it = cat.items[1]
  firstOk = type(it.title) == "string" and #it.title > 0
            and tostring(it.url):find("https://wtr-lab.com/en/novel/", 1, true) == 1
  ok(firstOk, "item 1 title + canonical novel url", it.url)
  ok(type(it.cover) == "string" and #it.cover > 5, "item 1 cover", tostring(it.cover):sub(1, 56))
else
  skip("item 1 title + canonical novel url", "no catalog items")
  skip("item 1 cover", "no catalog items")
end
ok(type(cat) == "table" and cat.hasNext ~= nil, "catalog page 0 carries hasNext", tostring(cat and cat.hasNext))

print("══ 3. Honghuang tag end-to-end (search → tag book → novels) ══")
local sr = getCatalogSearch(0, "honghuang")
local tagItemUrl = nil
if type(sr) == "table" and type(sr.items) == "table" then
  for i = 1, math.min(10, #sr.items) do
    local it = sr.items[i]
    if tostring(it.title):find("Honghuang", 1, true) or tostring(it.url):find("ti=801", 1, true) then
      tagItemUrl = it.url
      break
    end
  end
end
ok(tagItemUrl ~= nil, "search lists the Honghuang tag result", tagItemUrl or "not in first 10")
if tagItemUrl then
  local bt = getBookTitle(tagItemUrl)
  ok(bt and tostring(bt):find("Honghuang", 1, true) ~= nil, "tag book title contains Honghuang", bt)
  local bh = getChapterListHash(tagItemUrl)
  ok(bh and tostring(bh):find("tags:801", 1, true) == 1, "tag book hash tags:801|N", bh)
  local tc = getChapterList(tagItemUrl)
  local nTag = type(tc) == "table" and #tc or 0
  ok(nTag > 0, "tag book chapter list has novels", nTag .. " items")
  if nTag > 0 then
    ok(tostring(tc[1].url):find("chapter-1", 1, true) ~= nil, "novels expose chapter-1 previews", tc[1].url)
  end
else
  skip("tag book title contains Honghuang", "tag item missing")
  skip("tag book hash tags:801|N", "tag item missing")
  skip("tag book chapter list has novels", "tag item missing")
  skip("novels expose chapter-1 previews", "tag item missing")
end

print("══ 4. book details (93618) ══")
local bt2 = getBookTitle(BOOK)
ok(type(bt2) == "string" and #bt2 > 3, "getBookTitle", bt2)
local bd2 = getBookDescription(BOOK)
ok(type(bd2) == "string" and #bd2 > 20, "getBookDescription", bd2 and (#bd2 .. " chars") or "nil")
local gg = getBookGenres(BOOK)
ok(type(gg) == "table", "getBookGenres", gg and #gg .. " genres" or type(gg))
local bh2 = getChapterListHash(BOOK)
ok(type(bh2) == "string" and #bh2 > 3, "getChapterListHash (count|maxUpdated|checksum)", bh2)

print("══ 5. TOC (canonical tts reader URLs) ══")
local toc = getChapterList(BOOK)
local n = type(toc) == "table" and #toc or 0
ok(n >= 300, "TOC size drift-tolerant (site doc: 387 chapters, grew from 70)", n .. " chapters")
if n > 0 then
  ok(tostring(toc[1].url):find("tts?service=ai#chapter-", 1, true) ~= nil,
     "chapter urls use canonical /tts?service=ai#chapter-N form", tostring(toc[1].url))
else
  skip("chapter urls use canonical /tts?service=ai#chapter-N form", "empty TOC")
end

print("══ 6. chapter text (AI mode, both URL forms) ══")
local t1 = os_time()
local text1 = getChapterText("", CH_CANONICAL)
ok(type(text1) == "string" and #text1 > 200, "canonical /tts URL renders", text1 and (#text1 .. " chars") or "nil")
ok(text1 and text1:find("arr:", 1, true) == nil, "no arr: gibberish in AI text")
ok(text1 and text1:find("⛬", 1, true) == nil and text1:find("〓", 1, true) == nil, "no glossary markers left")
local text2 = getChapterText("", CH_LEGACY)
ok(type(text2) == "string" and #text2 > 200, "legacy /chapter-N URL still accepted", text2 and (#text2 .. " chars") or "nil")
print("  (chapter latency: " .. (os_time() - t1) .. "ms)")

print("══ RESULT: " .. passed .. " pass, " .. failed .. " fail, " .. skipped .. " skipped ══")
if failed > 0 then error("SMOKE RED: " .. failed .. " failing checks") end
print("SMOKE GREEN")
