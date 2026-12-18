-- ═══════════════════════════════════════════════════════════════════════════
-- miru_fx_wuxiabox.lua — offline fixture smoke for wuxiabox-miru parsing
-- (live run is CF-blocked from datacenter IPs; parsing proven against the
--  recorded site fixtures the WuxiaboxTest suite uses)
-- Run: java -Dmiru.fixtures=miru_fx_wuxiabox.properties -cp "lib/*:bin" MiruHarness ../plugins-miru/wuxiabox-miru.lua miru_fx_wuxiabox.lua
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local NOVEL2 = "https://www.wuxiabox.com/novel/trxs11010.html"

print("══ 1. metadata ══")
ok(id == "wuxiabox-miru", "id", tostring(id))
ok(version == "2.3.0-miru.1", "version", tostring(version))
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset", getUserAgentPreset())

print("══ 2. catalog (fixture list pages) ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items >= 3, "getCatalogList(0) parses fixture list", c1 and c1.items and #c1.items or "nil")
if c1 and c1.items and #c1.items > 0 then
  local it = c1.items[1]
  ok(tostring(it.url):find("https://www.wuxiabox.com/novel/") == 1, "item url is novel page", it.url)
  ok(#tostring(it.title) > 1, "item title", it.title)
end
local c2 = getCatalogList(1)
ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 parses", c2 and c2.items and #c2.items or "nil")

print("══ 3. search (fixture result page) ══")
local sr = getCatalogSearch(0, "martial arts")
ok(type(sr) == "table" and type(sr.items) == "table" and #sr.items >= 1, "search parses result fixture", sr and sr.items and #sr.items or "nil")

print("══ 4. book details (novel_page fixture) ══")
local t = getBookTitle(NOVEL2)
ok(type(t) == "string" and #t > 2, "getBookTitle", t)
local cov = getBookCoverImageUrl(NOVEL2)
ok(type(cov) == "string" and cov:find("http") == 1, "getBookCoverImageUrl", cov and tostring(cov):sub(1, 52))
local d = getBookDescription(NOVEL2)
ok(type(d) == "string" and #d > 10, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(NOVEL2)
ok(type(gg) == "table", "getBookGenres", gg and #gg .. " genres")

print("══ 5. paginated TOC (parsePage) ══")
local p1 = parsePage(NOVEL2, 1)
ok(type(p1) == "table" and type(p1.chapters) == "table" and #p1.chapters >= 10, "parsePage(1) chapters", p1 and p1.chapters and #p1.chapters or "nil")
ok(p1 and type(p1.totalPages) == "number" and p1.totalPages >= 1, "totalPages", tostring(p1 and p1.totalPages))

print("══ 6. chapter text (chapter_1 fixture) ══")
if p1 and p1.chapters and #p1.chapters > 0 then
  local cu = p1.chapters[1].url
  local r = http_get(cu)
  ok(r and r.success == true, "chapter fetched (fixture)", cu)
  if r and r.success then
    local text = getChapterText(r.body, cu)
    ok(type(text) == "string" and #text > 300, "chapter text substantial", text and #text .. " chars")
    ok(text:find("\u{FFFD}") == nil, "no U+FFFD mojibake")
    print("  preview: " .. string.sub(string_clean(text), 1, 48) .. "…")
  end
else
  print("  SKIP")
end

print("══ 7. filters + settings ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl == 5, "getFilterList (5 sections)", fl and #fl)
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc)

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("FX SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
