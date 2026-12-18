-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_bixiange.lua — live smoke for the MiruTime edition (bixiange-miru)
-- Run: java -cp "lib/*:bin" MiruHarness ../plugins-miru/bixiange-miru.lua miru_smoke_bixiange.lua
-- Site is GBK: verifies the metadata charset flows through http responses.
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK = "https://www.bixiange.top/jsls/23825/"

print("══ 1. metadata ══")
ok(id == "bixiange-miru", "id", tostring(id))
ok(version == "1.0.1-miru.1", "version", tostring(version))
ok(name == "Bixiange 笔仙阁 (Miru)", "name", tostring(name))
ok(charset == "GBK", "metadata charset GBK", tostring(charset))
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset", getUserAgentPreset())

print("══ 2. catalog ══")
local c1 = getCatalogList(0)
ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items >= 3, "getCatalogList(0)", c1 and c1.items and #c1.items or "nil")
if c1 and c1.items and #c1.items > 0 then
  local it = c1.items[1]
  ok(tostring(it.url):find("https://www.bixiange.top/") == 1, "item url canonical", it.url)
  ok(#tostring(it.cover) > 5, "item cover", tostring(it.cover):sub(1, 52))
end
local c2 = getCatalogList(1)
ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 (pagination)", c2 and c2.items and #c2.items or "nil")

print("══ 3. search (tolerant) ══")
local sr = getCatalogSearch(0, "剑")
ok(type(sr) == "table" and type(sr.items) == "table", "getCatalogSearch shape", sr and sr.items and #sr.items .. " items" or "nil")

print("══ 4. book details (GBK decode quality) ══")
local t = getBookTitle(BOOK)
ok(type(t) == "string" and #t > 2, "getBookTitle", t)
ok(t and t:find("\u{FFFD}") == nil, "title decodes cleanly (GBK→UTF-8)", t)
local cov = getBookCoverImageUrl(BOOK)
ok(type(cov) == "string" and cov:find("http") == 1, "getBookCoverImageUrl", cov and tostring(cov):sub(1, 52))
local d = getBookDescription(BOOK)
ok(type(d) == "string" and #d > 20, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(BOOK)
ok(type(gg) == "table" and #gg >= 1, "getBookGenres", gg and #gg .. " genres")

print("══ 5. TOC ══")
local toc = getChapterList(BOOK)
ok(type(toc) == "table" and #toc > 10, "getChapterList", toc and #toc .. " chapters")
local h = getChapterListHash(BOOK)
ok(h ~= nil and type(h) == "string", "getChapterListHash", h)

print("══ 6. chapter text ══")
if type(toc) == "table" and #toc > 0 and toc[1].url then
  local r = http_get(toc[1].url)
  ok(r and r.success == true, "chapter page fetched", r and r.code)
  if r and r.success then
    local text = getChapterText(r.body, toc[1].url)
    ok(type(text) == "string" and #text > 300, "chapter text substantial", text and #text .. " chars")
    local cjk = 0
    if text then for _ in text:gmatch("[\228-\233]") do cjk = cjk + 1 end end
    ok(cjk > 50, "CJK body present", cjk .. " lead bytes")
    ok(text:find("\u{FFFD}") == nil, "no U+FFFD mojibake (GBK decode)")
    print("  preview: " .. string.sub(string_clean(text), 1, 48) .. "…")
  end
else
  print("  SKIP")
end

print("══ 7. filters + settings ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList", fl and #fl)
local cat = getCatalogFiltered(0, {})
ok(type(cat) == "table" and type(cat.items) == "table", "getCatalogFiltered(0,{})", cat and cat.items and #cat.items or "nil")
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc)

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
