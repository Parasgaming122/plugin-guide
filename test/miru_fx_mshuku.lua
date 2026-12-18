-- ═══════════════════════════════════════════════════════════════════════════
-- miru_fx_mshuku.lua — offline fixture smoke for mshuku-miru
-- Run: java -Dmiru.fixtures=miru_fx_mshuku.properties -cp "lib/*:bin" \
--        MiruHarness ../plugins-miru/mshuku-miru.lua miru_fx_mshuku.lua
-- Same captured fixtures as the NoveLA offline suite (MshukuTest).
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK = "https://mshuku.read.qq.com/detail/1051238230"
local CH2  = "https://mshuku.read.qq.com/read/1051238230/2"
local CH120 = "https://mshuku.read.qq.com/read/1051238230/120"

print("══ 1. metadata ══")
ok(id == "mshuku-miru", "id", tostring(id))
ok(version == "1.0.0-miru.1", "version", tostring(version))
ok(name:find("Miru", 1, true) ~= nil, "name carries (Miru)")
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset", getUserAgentPreset())

print("══ 2. catalog (hot board fixture) ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items == 20, "getCatalogList(0) = 20", c1 and c1.items and #c1.items or "nil")
if c1 and c1.items and #c1.items > 0 then
  ok(c1.items[1].title == "夜无疆", "first title", tostring(c1.items[1].title))
  ok(c1.items[1].url == "https://mshuku.read.qq.com/detail/1050765373", "first url", tostring(c1.items[1].url))
  ok(tostring(c1.items[1].cover):find("myqcloud%.com") ~= nil, "cover on myqcloud")
  ok(c1.hasNext == true, "hasNext (10 pages)")
end
local c10 = getCatalogList(9)
ok(c10 and c10.hasNext == false, "page 10 hasNext=false")

print("══ 3. filters + category ══")
local cat = getCatalogFiltered(0, { category = "20028" })
ok(type(cat) == "table" and #cat.items == 20, "category 历史 = 20 items", cat and cat.items and #cat.items or "nil")
local fl = getFilterList()
ok(#fl == 2 and #fl[1].options == 16 and #fl[2].options == 10, "filters: 16 cat + 10 rank")

print("══ 4. search ══")
local sr = getCatalogSearch(0, "大唐")
ok(type(sr) == "table" and #sr.items == 20, "search = 20", sr and sr.items and #sr.items or "nil")
if sr and sr.items and #sr.items > 0 then
  ok(sr.items[1].title == "大唐李二：恁祖宗来了！", "first result", tostring(sr.items[1].title))
end

print("══ 5. detail getters ══")
ok(getBookTitle(BOOK) == "MC仙人：我在大唐呼风唤雨", "title", tostring(getBookTitle(BOOK)))
ok(tostring(getBookCoverImageUrl(BOOK)):find("myqcloud%.com") ~= nil, "cover")
local desc = getBookDescription(BOOK)
ok(type(desc) == "string" and desc:find("梦枕冰河") ~= nil, "description author")
local g = getBookGenres(BOOK)
ok(#g == 2 and g[1] == "历史", "genres", table.concat(g, "/"))
ok(getBookStatus(BOOK) == "连载", "status")
ok(math.abs(tonumber(getBookRating(BOOK)) - 6.7) < 0.01, "rating 6.7", tostring(getBookRating(BOOK)))
ok(getBookLastUpdate(BOOK) == "2024-10-04", "lastUpdate")
ok(type(getChapterListHash(BOOK)) == "string", "hash")

print("══ 6. TOC + VIP marks ══")
local toc = getChapterList(BOOK)
ok(#toc == 168, "TOC 168", #toc)
ok(toc[1].url == CH2:gsub("/2$", "/1"), "ch1 url", tostring(toc[1].url))
ok(toc[96].title:sub(1, 5) == "[VIP]", "ch96 [VIP]", tostring(toc[96].title))
ok(toc[95].title:sub(1, 5) ~= "[VIP]", "ch95 free")
ok(toc[168].title == "请假条", "ch168 请假条")
local big = getChapterList("https://mshuku.read.qq.com/detail/1033922296")
ok(#big == 1998, "big TOC 1998", #big)

print("══ 7. chapter text (API fallback via fixtures) ══")
local t2 = getChapterText("", CH2)
ok(type(t2) == "string" and #t2 > 500 and t2:find("贞观") ~= nil, "free chapter text", #tostring(t2) .. " chars")
ok(t2:find("VIP 章节预览") == nil, "no VIP note on free")
local t120 = getChapterText("", CH120)
ok(type(t120) == "string" and t120:find("VIP 章节预览") ~= nil, "VIP preview + note", #tostring(t120) .. " chars")

print("══ 8. settings ══")
local sc = getSettingsSchema()
ok(#sc == 5, "5 settings", #sc)
local keys = {}
for i = 1, #sc do keys[sc[i].key] = true end
ok(keys["mshuku_miru_mode"] == true, "miru-segmented pref keys", "mshuku_miru_mode")

print()
print("FX " .. (FAIL == 0 and "GREEN" or "RED") .. ": " .. PASS .. " PASS, " .. FAIL .. " FAIL")
if FAIL > 0 then os.exit(1) end
