-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_znotes.lua — live smoke for the MiruTime edition (znotes-miru)
-- Run: java -cp "lib/*:bin" MiruHarness ../plugins-miru/znotes-miru.lua miru_smoke_znotes.lua
-- Metadata + edition-scoped settings + one live pass over catalog/filter/
-- search/details/TOC/chapter text against api.znotes.org (sequential, cached).
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK2 = "https://znotes.org/caie/a2-level/physics-9702/"
local TOPIC = "https://znotes.org/caie/a2-level/physics-9702/theory/motion-in-a-circle/"

print("══ 1. metadata ══")
ok(id == "znotes-miru", "id", tostring(id))
ok(version == "1.0.0-miru.1", "version", tostring(version))
ok(name == "ZNotes (Miru)", "name", tostring(name))
ok(baseUrl == "https://znotes.org/", "baseUrl", tostring(baseUrl))
ok(type(getCatalogList) == "function" and type(getCatalogSearch) == "function"
   and type(getCatalogFiltered) == "function" and type(getBookTitle) == "function"
   and type(getChapterList) == "function" and type(getChapterText) == "function"
   and type(getSettingsSchema) == "function" and type(getFilterList) == "function",
   "required functions present")

print("══ 2. settings (miru-scoped keys) ══")
local sch = getSettingsSchema()
ok(type(sch) == "table" and #sch == 3, "3 settings", sch and #sch)
ok(sch[1] and sch[1].key == "znotes_miru_lang", "lang key is miru-scoped", sch[1] and sch[1].key)
ok(sch[2] and sch[2].key == "znotes_miru_figures", "figures key is miru-scoped", sch[2] and sch[2].key)
ok(sch[3] and sch[3].key == "znotes_miru_covers", "covers key is miru-scoped", sch[3] and sch[3].key)
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset")

print("══ 3. filters + catalog ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl == 1 and #fl[1].options == 20, "20 programmes", fl and fl[1] and #fl[1].options)
local cat = getCatalogList(0)
ok(type(cat) == "table" and type(cat.items) == "table" and #cat.items >= 30, "default CAIE IGCSE catalog", cat and cat.items and #cat.items)
ok(cat.hasNext == false, "single page by design", tostring(cat and cat.hasNext))
local catF = getCatalogFiltered(0, { programme = "caie|a2-level" })
ok(type(catF.items) == "table" and #catF.items >= 10, "a2-level filter", catF and catF.items and #catF.items)
local phys
for _, x in ipairs(catF.items or {}) do
  if x.url == BOOK2 then phys = x end
end
ok(phys ~= nil, "physics-9702 in a2-level catalog", phys and phys.title)
ok(phys and string.find(phys.cover, "wsrv%.nl") ~= nil, "cover proxied (svg → png)")

print("══ 4. search ══")
local sr = getCatalogSearch(0, "physics")
ok(type(sr) == "table" and type(sr.items) == "table" and #sr.items >= 3, "physics across programmes", sr and sr.items and #sr.items)
ok(sr.items[1] and string.find(sr.items[1].title, "Physics", 1, true) ~= nil, "ranked first", sr.items[1] and sr.items[1].title)
local sr2 = getCatalogSearch(1, "physics")
ok(type(sr2.items) == "table", "load-more page shape", sr2 and sr2.items and #sr2.items or 0)

print("══ 5. book details ══")
ok(getBookTitle(BOOK2) == "Physics (9702)", "title", getBookTitle(BOOK2))
local cov = getBookCoverImageUrl(BOOK2)
ok(cov ~= nil and cov ~= "", "cover", cov and cov:sub(1, 44))
local desc = getBookDescription(BOOK2)
ok(type(desc) == "string" and #desc > 40 and string.find(desc, "CAIE · A2 Level", 1, true) ~= nil, "description", desc and desc:sub(1, 56))
local g = getBookGenres(BOOK2)
ok(type(g) == "table" and g[1] == "CAIE" and g[2] == "A2 Level", "genres", g and table.concat(g, ", "))
ok(getBookStatus(BOOK2) == "Community-maintained", "status")
local lu = getBookLastUpdate(BOOK2)
ok(lu ~= nil and string.match(lu, "^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "last update", lu)

print("══ 6. TOC ══")
local chapters = getChapterList(BOOK2)
ok(type(chapters) == "table" and #chapters >= 15, "TOC substantial", chapters and #chapters)
ok(chapters[1] and string.find(chapters[1].title, "Theory · ", 1, true) ~= nil, "module prefix", chapters[1] and chapters[1].title)
ok(chapters[1] and chapters[1].url == TOPIC, "first chapter url is the canonical topic url", chapters[1] and chapters[1].url)
local hash = getChapterListHash(BOOK2)
ok(type(hash) == "string" and #hash > 10, "hash", hash and hash:sub(1, 40))

print("══ 7. chapter text (live math/figures) ══")
local txt = getChapterText("", TOPIC)
ok(type(txt) == "string" and #txt > 400, "topic text substantial", txt and #txt .. " chars")
ok(txt and string.find(txt, "%$", 1, false) == nil, "no raw $ delimiters")
ok(txt and string.find(txt, "◆ ", 1, true) ~= nil, "headings rendered")
print("    preview: " .. (txt and txt:sub(1, 100):gsub("\n", " / ") or ""))

print("════ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("SMOKE RED: " .. FAIL .. " failing checks") end
