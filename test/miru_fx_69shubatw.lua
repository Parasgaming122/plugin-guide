-- ═══════════════════════════════════════════════════════════════════════════
-- miru_fx_69shubatw.lua — offline fixture smoke for 69shubatw-miru parsing
-- (live run CF-challenged from datacenter IPs; on-device MiruTime engine
--  solves this via its built-in cf_options WebView bypass)
-- Run: java -Dmiru.fixtures=miru_fx_69shubatw.properties -cp "lib/*:bin" MiruHarness ../plugins-miru/69shubatw-miru.lua miru_fx_69shubatw.lua
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK = "https://69shuba.tw/book/342441/"

print("══ 1. metadata ══")
ok(id == "69shubatw-miru", "id", tostring(id))
ok(version == "1.5.0-miru.1", "version", tostring(version))
ok(type(cf_options) == "table", "cf_options declared (engine CF bypass)")

print("══ 2. search (search_daming fixture) ══")
local sr = getCatalogSearch(0, "大明")
ok(type(sr) == "table" and type(sr.items) == "table" and #sr.items >= 1, "search parses", sr and sr.items and #sr.items or "nil")

print("══ 3. book details (book fixture) ══")
local t = getBookTitle(BOOK)
ok(type(t) == "string" and #t > 2, "getBookTitle", t)
local cov = getBookCoverImageUrl(BOOK)
ok(cov == "https://p.69shuba.tw/342/342441/342441s.jpg", "cover parsed direct", cov)
local d = getBookDescription(BOOK)
ok(type(d) == "string" and #d > 20, "getBookDescription", d and #d .. " chars")
local gg = getBookGenres(BOOK)
ok(type(gg) == "table" and #gg >= 1, "getBookGenres", gg and #gg .. " genres")

print("══ 4. paginated TOC (idx fixtures, engine path) ══")
local p1 = parsePage(BOOK, 1)
ok(type(p1) == "table" and type(p1.chapters) == "table" and #p1.chapters >= 50, "parsePage(1) chapters", p1 and p1.chapters and #p1.chapters or "nil")
ok(p1 and type(p1.totalPages) == "number" and p1.totalPages >= 2, "totalPages", tostring(p1 and p1.totalPages))
if p1 and p1.chapters and #p1.chapters > 0 then
  local c1 = p1.chapters[1]
  ok(tostring(c1.url):find("/read/342441/") ~= nil, "chapter url /read/{bid}/{cid}", c1.url)
  ok(c1.title and #c1.title > 0, "chapter title", c1.title)
end
local toc = getChapterList(BOOK)
ok(type(toc) == "table" and #toc > 100, "getChapterList (parity, all pages)", toc and #toc .. " chapters")

print("══ 5. chapter text (chapter_1 fixture) ══")
local cu = "https://69shuba.tw/read/342441/890315"
local r = http_get(cu)
ok(r and r.success == true, "chapter fetched (fixture)")
if r and r.success then
  local text = getChapterText(r.body, cu)
  ok(text and text:find("永樂十二年") == 1, "starts with first paragraph", text and string.sub(string_clean(text), 1, 30))
  ok(text and text:find("龍紋白雪袍") ~= nil, "content present")
  ok(text and text:find("loadAdv") == nil, "ad script skipped")
  ok(text and text:find("\u{FFFD}") == nil, "no U+FFFD mojibake")
  print("  preview: " .. string.sub(string_clean(text or ""), 1, 48) .. "…")
end

print("══ 6. filters ══")
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1, "getFilterList", fl and #fl)

print("══ 7. verification gateway (v1.5.0) ══")
miru_reset_error()
local chal = '<!DOCTYPE html><html><head><title>Please complete human verification to continue</title>' ..
  '<script src="https://challenges.cloudflare.com/turnstile/v0/api.js"></script></head>' ..
  '<body><div class="recaptcha-v3-container"></div>' ..
  '<script>window.reportURL = "/aegis_captcha_verify?rule_uuid=x"</script></body></html>'
local gtxt = getChapterText(chal, "https://69shuba.tw/read/342441/890315")
ok(gtxt == "", "challenge chapter → empty body (gateway wins over return value)")
local le = miru_last_error()
ok(le ~= nil and tostring(le):find("human verification required", 1, true) ~= nil, "gateway surfaced via show_error", le and string.sub(tostring(le), 1, 50))
ok(le ~= nil and tostring(le):find("[authUrl=https://69shuba.tw/read/342441/890315]", 1, true) ~= nil, "authUrl = the challenged chapter URL")
miru_reset_error()

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL ══")
if FAIL > 0 then error("FX SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN")
