-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_wuxiabox.lua — live smoke for the MiruTime edition (wuxiabox-miru)
-- Run: java -cp "lib/*:bin" MiruHarness ../plugins-miru/wuxiabox-miru.lua miru_smoke_wuxiabox.lua
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local NOVEL = "https://www.wuxiabox.com/novel/royal-gold-medal-county-magistrate.html"

print("══ 1. metadata ══")
ok(id == "wuxiabox-miru", "id", tostring(id))
ok(version == "2.3.0-miru.1", "version", tostring(version))
ok(name == "WuxiaBox (Miru)", "name", tostring(name))
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset (valid in MiruTime)", getUserAgentPreset())
ok(type(parsePage) == "function" and type(getChapterText) == "function", "parsePage + getChapterText present")

print("══ 2. catalog ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items >= 3, "getCatalogList(0)", c1 and c1.items and #c1.items or "nil")
if c1 and c1.items and #c1.items > 0 then
  local it = c1.items[1]
  ok(tostring(it.url):find("https://www.wuxiabox.com/novel/") == 1, "item url is novel page", it.url)
  ok(#tostring(it.cover) > 5, "item cover", tostring(it.cover):sub(1, 52))
  ok(c1.hasNext == true, "page 1 hasNext", tostring(c1.hasNext))
end
local c2 = getCatalogList(1)
ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 (pagination)", c2 and c2.items and #c2.items or "nil")

print("══ 3. search (tolerant) ══")
local sr = getCatalogSearch(0, "martial arts")
ok(type(sr) == "table" and type(sr.items) == "table", "getCatalogSearch shape", sr and sr.items and #sr.items .. " items" or "nil")

print("══ 4. book details ══")
local t = getBookTitle(NOVEL)
ok(type(t) == "string" and #t > 3, "getBookTitle", t)
local cov = getBookCoverImageUrl(NOVEL)
ok(type(cov) == "string" and cov:find("http") == 1, "getBookCoverImageUrl", cov and tostring(cov):sub(1, 52))
local d = getBookDescription(NOVEL)
ok(type(d) == "string" and #d > 20, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(NOVEL)
ok(type(gg) == "table" and #gg >= 1, "getBookGenres", gg and #gg .. " genres")
local st = getBookStatus(NOVEL)
ok(st == nil or (type(st) == "string" and #st > 0), "getBookStatus", st)

print("══ 5. paginated TOC (parsePage) ══")
local p1 = parsePage(NOVEL, 1)
ok(type(p1) == "table" and type(p1.chapters) == "table", "parsePage(1) shape")
if p1 and p1.chapters then
  ok(#p1.chapters >= 10, "page 1 chapters", #p1.chapters)
  ok(type(p1.totalPages) == "number" and p1.totalPages >= 1, "totalPages", tostring(p1.totalPages))
  local c1c = p1.chapters[1]
  ok(c1c and #tostring(c1c.title) > 0 and #tostring(c1c.url) > 10, "chapter entry fields", c1c and c1c.url)
end

print("══ 6. chapter text ══")
if p1 and p1.chapters and #p1.chapters > 0 then
  local cu = p1.chapters[1].url
  local r = http_get(cu)
  ok(r and r.success == true, "chapter page fetched", r and r.code)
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
local cat = getCatalogFiltered(0, {})
ok(type(cat) == "table" and type(cat.items) == "table", "getCatalogFiltered(0,{})", cat and cat.items and #cat.items or "nil")
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc)

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
