-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_novel543.lua — live smoke for the MiruTime edition (novel543-miru)
-- Run: java -cp "lib/*:bin" MiruHarness ../plugins-miru/novel543-miru.lua miru_smoke_novel543.lua
-- Contract checks for catalog/search/details/TOC/chapter text on novel543.com.
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK_URL = "https://www.novel543.com/0205702733/" -- 和死對頭領證后，真香了

print("══ 1. metadata ══")
ok(id == "novel543-miru", "id", tostring(id))
ok(version == "1.0.6-miru.1", "version", tostring(version))
ok(name == "Novel543 (Miru)", "name", tostring(name))
ok(baseUrl == "https://www.novel543.com/", "baseUrl", tostring(baseUrl))
ok(type(getCatalogList) == "function" and type(getCatalogSearch) == "function"
   and type(getBookTitle) == "function" and type(getChapterList) == "function"
   and type(getChapterText) == "function", "required functions present")

print("══ 2. catalog (page 1 + page 2) ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table", "getCatalogList(0) shape")
if type(c1) == "table" and type(c1.items) == "table" then
  ok(#c1.items >= 3, "page 1 has items", #c1.items .. " items")
  local it = c1.items[1]
  ok(type(it) == "table" and #tostring(it.title) > 1, "item title", it and it.title)
  ok(it and tostring(it.url):match("https://www%.novel543%.com/%d+/$") ~= nil, "item url is /NNNN/ book page", it and it.url)
  ok(it and #tostring(it.cover) > 5, "item cover present", it and tostring(it.cover):sub(1, 48))
  ok(c1.hasNext == true, "page 1 hasNext=true", tostring(c1.hasNext))
end
local c2 = getCatalogList(1)
ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 loads (pagination)", c2 and c2.items and #c2.items or "nil")

print("══ 3. search (CF-degraded tolerated) ══")
local sr = getCatalogSearch(0, "martial arts")
ok(type(sr) == "table" and type(sr.items) == "table", "getCatalogSearch returns page shape",
   sr and sr.items and (#sr.items .. " items") or "nil")

print("══ 4. book details ══")
local t = getBookTitle(BOOK_URL)
ok(type(t) == "string" and #t > 3, "getBookTitle", t)
local cov = getBookCoverImageUrl(BOOK_URL)
ok(type(cov) == "string" and cov:find("http") == 1, "getBookCoverImageUrl", cov and cov:sub(1, 52))
local d = getBookDescription(BOOK_URL)
ok(type(d) == "string" and #d > 20, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(BOOK_URL)
ok(type(gg) == "table" and #gg >= 1, "getBookGenres", gg and #gg .. " genres")
local st = getBookStatus(BOOK_URL)
ok(st == nil or (type(st) == "string" and #st > 0), "getBookStatus", st)
local lu = getBookLastUpdate(BOOK_URL)
ok(lu == nil or tostring(lu):match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "getBookLastUpdate format", lu)

print("══ 5. TOC ══")
local toc = getChapterList(BOOK_URL)
ok(type(toc) == "table" and #toc > 10, "getChapterList substantial", toc and #toc .. " chapters")
if type(toc) == "table" and #toc > 0 then
  ok(type(toc[1].title) == "string" and #toc[1].title > 0, "chapter 1 title", toc[1].title)
  ok(tostring(toc[1].url):find("https://www.novel543.com/") == 1, "chapter url absolute", toc[1].url)
end
local h = getChapterListHash(BOOK_URL)
ok(h ~= nil and type(h) == "string", "getChapterListHash", h)

print("══ 6. chapter text ══")
if type(toc) == "table" and #toc > 0 and toc[1].url then
  local r = http_get(toc[1].url)
  ok(r and r.success == true, "chapter page fetched", r and r.code)
  if r and r.success then
    local text = getChapterText(r.body, toc[1].url)
    ok(type(text) == "string" and #text > 200, "chapter text substantial", text and #text .. " chars")
    local cjk = 0
    if text then for _ in text:gmatch("[\228-\233]") do cjk = cjk + 1 end end
    ok(cjk > 50, "CJK body present", cjk .. " cjk lead bytes")
    ok(text:find("\u{FFFD}") == nil, "no U+FFFD mojibake")
    ok(text:find("\u{E000}") == nil, "no private-use glyphs")
    print("  preview: " .. string.sub(string_clean(text), 1, 48) .. "…")
  end
else
  print("  SKIP — no TOC")
end

print("══ 7. filters + settings ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList entries", fl and #fl)
local cat = getCatalogFiltered(0, {})
ok(type(cat) == "table" and type(cat.items) == "table" and #cat.items >= 1, "getCatalogFiltered(0,{})",
   cat and cat.items and #cat.items or "nil")
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema entries", sc and #sc)

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
