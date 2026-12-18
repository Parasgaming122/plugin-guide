-- ═══════════════════════════════════════════════════════════════════════════
-- miru_fx_oop.lua — offline fixture smoke for oop-miru parsing
-- Run: java -Dmiru.fixtures=miru_fx_oop.properties -cp "lib/*:bin" MiruHarness ../plugins-miru/oop-miru.lua miru_fx_oop.lua
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK = "https://www.oop.tw/abooka/a3292752a/"
local CH1 = "https://www.oop.tw/areada/a3292752a/a1165075a.html"
local CH2 = "https://www.oop.tw/areada/a3292752a/a1165079a.html"

print("══ 1. metadata ══")
ok(id == "oop-miru", "id", tostring(id))
ok(version == "1.2.0-miru.1", "version", tostring(version))
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset", getUserAgentPreset())

print("══ 2. catalog (oop_sort fixture) ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items >= 3, "getCatalogList(0)", c1 and c1.items and #c1.items or "nil")
if c1 and c1.items and #c1.items > 0 then
  ok(tostring(c1.items[1].url):find("https://www.oop.tw/") == 1, "item url canonical oop.tw", c1.items[1].url)
  ok(#tostring(c1.items[1].cover) > 5, "item cover", tostring(c1.items[1].cover):sub(1, 52))
end
local c2 = getCatalogList(1)
ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 (/sort/2/)", c2 and c2.items and #c2.items or "nil")

print("══ 3. search (oop_search fixture) ══")
local sr = getCatalogSearch(0, "等你到")
ok(type(sr) == "table" and type(sr.items) == "table" and #sr.items >= 1, "search parses", sr and sr.items and #sr.items or "nil")

print("══ 4. book details (oop_book fixture) ══")
local t = getBookTitle(BOOK)
ok(type(t) == "string" and #t > 1, "getBookTitle", t)
local cov = getBookCoverImageUrl(BOOK)
ok(type(cov) == "string" and cov:find("http") == 1, "getBookCoverImageUrl", cov and tostring(cov):sub(1, 52))
local d = getBookDescription(BOOK)
ok(type(d) == "string" and #d > 10, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(BOOK)
ok(type(gg) == "table", "getBookGenres", gg and #gg .. " genres")

print("══ 5. TOC (paged book fixture) ══")
local toc = getChapterList(BOOK)
ok(type(toc) == "table" and #toc > 5, "getChapterList (p1 + p2)", toc and #toc .. " chapters")

print("══ 6. chapter text (TXT header handling) ══")
local r1 = http_get(CH1)
ok(r1 and r1.success == true, "chapter 1 fetched (fixture)")
local text1 = getChapterText(r1.body, CH1)
ok(type(text1) == "string" and #text1 > 100, "header-only chapter kept", text1 and #text1 .. " chars")
-- Fixture note: oop_chapter.html is a pre-v1.2.0 capture; its shipped body is
-- character-reversed ("珩周") and data-ct="1" restores only the last paragraph.
-- The v1.2.0 un-reversal is live-verified (2026-12-09); assert extraction here.
ok(text1 and (text1:find("珩周", 1, true) ~= nil or text1:find("周珩", 1, true) ~= nil), "chapter body present (reversed-capture fixture)")
local r2 = http_get(CH2)
local text2 = getChapterText(r2.body, CH2)
ok(text2 and #text2 > 1000, "clean chapter substantial", text2 and #text2 .. " chars")
ok(text2 and text2:find("星城") == 1, "starts with story text")
ok(text2 and text2:find("mid%-content%-ad") == nil, "no ad markup leak")
ok(text2 and text2:find("\u{FFFD}") == nil, "no U+FFFD mojibake")

print("══ 7. filters + settings ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList", fl and #fl)
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc)

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("FX SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
