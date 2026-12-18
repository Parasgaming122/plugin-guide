-- ═══════════════════════════════════════════════════════════════════════════
-- miru_smoke_69shubatw.lua — live smoke for the MiruTime edition (69shubatw-miru)
-- Run: java -cp "lib/*:bin" MiruHarness ../plugins-miru/69shubatw-miru.lua miru_smoke_69shubatw.lua
-- Note: the plugin declares parsePage → the MiruTime engine uses it INSTEAD of
-- getChapterList/getChapterListHash for TOC updates; both are smoke-checked here.
-- v1.4.0: since 2026-11 the site EdgeOne-challenges EVERY path from datacenter
-- IPs (the challenge is a Turnstile checkbox only a human/WebView can solve).
-- When that wall bites, the live sections SKIP (marked, not failed) — a red
-- smoke from the challenge wall is an environment fact, not a plugin defect.
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL, SKIP = 0, 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function skip(label, detail)
  SKIP = SKIP + 1; print("  SKIP " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
end

local BOOK = "https://69shuba.tw/book/342441/"

-- live-wall probe: the challenge body is detectable from any response
local function isChallengeBody(b)
  if type(b) ~= "string" then return false end
  if b:find("aegis_captcha_verify", 1, true) then return true end
  if b:find("Please complete human verification", 1, true) then return true end
  if b:find("challenges.cloudflare.com/turnstile", 1, true) then return true end
  return false
end

local LIVE = true
do
  local r = http_get(SITE_PROBE or "https://69shuba.tw/book/342441/")
  if r and isChallengeBody(r.body) then
    LIVE = false
    print("  !! live 69shuba.tw is EdgeOne-challenged from this network (Turnstile wall) — live sections SKIP, not a plugin failure")
  elseif r and not r.success then
    LIVE = false
    print("  !! live 69shuba.tw unreachable from this network (" .. tostring(r and r.code) .. ") — live sections SKIP")
  end
end

print("══ 1. metadata ══")
ok(id == "69shubatw-miru", "id", tostring(id))
ok(version == "1.4.0-miru.1", "version", tostring(version))
ok(type(cf_options) == "table", "cf_options declared (valid MiruTime feature)")
ok(getUserAgentPreset() == "Chrome Mobile", "UA preset", getUserAgentPreset())

print("══ 2. catalog ══")
local c1, c2 = nil, nil
if LIVE then
  c1 = getCatalogList(0)
  ok(type(c1) == "table" and type(c1.items) == "table" and #c1.items >= 3, "getCatalogList(0)", c1 and c1.items and #c1.items or "nil")
  c2 = getCatalogList(1)
  ok(type(c2) == "table" and type(c2.items) == "table" and #c2.items > 0, "page 2 (pagination)", c2 and c2.items and #c2.items or "nil")
else
  skip("getCatalogList(0) — live wall"); skip("page 2 (pagination) — live wall")
end

print("══ 3. search (tolerant) ══")
if LIVE then
  local sr = getCatalogSearch(0, "大明")
  ok(type(sr) == "table" and type(sr.items) == "table", "getCatalogSearch shape", sr and sr.items and #sr.items .. " items" or "nil")
else
  skip("getCatalogSearch shape — live wall")
end

print("══ 4. book details ══")
if LIVE then
  local t = getBookTitle(BOOK)
  ok(type(t) == "string" and #t > 2, "getBookTitle", t)
  local cov = getBookCoverImageUrl(BOOK)
  ok(type(cov) == "string" and tostring(cov):find("342441") ~= nil, "getBookCoverImageUrl (real cover id)", cov)
  local d = getBookDescription(BOOK)
  ok(type(d) == "string" and #d > 20, "getBookDescription", d and #d .. " chars")
  local gg = getBookGenres(BOOK)
  ok(type(gg) == "table", "getBookGenres", gg and #gg .. " genres")
  local st = getBookStatus(BOOK)
  ok(st == nil or (type(st) == "string" and #st > 0), "getBookStatus", st)
else
  skip("getBookTitle — live wall"); skip("getBookCoverImageUrl — live wall")
  skip("getBookDescription — live wall"); skip("getBookGenres — live wall"); skip("getBookStatus — live wall")
end

print("══ 5. paginated TOC (parsePage — engine path) ══")
local p1 = nil
if LIVE then
  p1 = parsePage(BOOK, 1)
  ok(type(p1) == "table" and type(p1.chapters) == "table", "parsePage(1) shape")
  if p1 and p1.chapters then
    ok(#p1.chapters >= 10, "page 1 chapters", #p1.chapters)
    ok(type(p1.totalPages) == "number" and p1.totalPages >= 1, "totalPages", tostring(p1.totalPages))
    ok(p1.chapters[1] and #tostring(p1.chapters[1].title) > 0, "chapter entry", p1.chapters[1] and p1.chapters[1].title)
  end
  -- legacy single-shot path must still work (kept for parity)
  local toc = getChapterList(BOOK)
  ok(type(toc) == "table" and #toc > 10, "getChapterList (parity)", toc and #toc .. " chapters")
else
  skip("parsePage(1) shape — live wall"); skip("page 1 chapters — live wall")
  skip("totalPages — live wall"); skip("chapter entry — live wall"); skip("getChapterList (parity) — live wall")
end

print("══ 6. chapter text ══")
if LIVE and p1 and p1.chapters and #p1.chapters > 0 then
  local cu = p1.chapters[1].url
  local r = http_get(cu)
  ok(r and r.success == true, "chapter page fetched", r and r.code)
  if r and r.success then
    local text = getChapterText(r.body, cu)
    ok(type(text) == "string" and #text > 300, "chapter text substantial", text and #text .. " chars")
    local cjk = 0
    if text then for _ in text:gmatch("[\228-\233]") do cjk = cjk + 1 end end
    ok(cjk > 50, "CJK body present", cjk .. " lead bytes")
    ok(text:find("\u{FFFD}") == nil, "no U+FFFD mojibake")
    print("  preview: " .. string.sub(string_clean(text), 1, 48) .. "…")
  end
elseif not LIVE then
  skip("chapter text — live wall")
else
  print("  SKIP (no chapter url)")
end

print("══ 7. filters + settings ══")
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema", sc and #sc)
if LIVE then
  local fl = getFilterList()
  ok(type(fl) == "table" and #fl >= 1, "getFilterList", fl and #fl)
  local cat = getCatalogFiltered(0, {})
  ok(type(cat) == "table" and type(cat.items) == "table", "getCatalogFiltered(0,{})", cat and cat.items and #cat.items or "nil")
else
  skip("getFilterList — live wall"); skip("getCatalogFiltered — live wall")
end

print("══ RESULT: " .. PASS .. " PASS / " .. FAIL .. " FAIL / " .. SKIP .. " SKIP ══")
if FAIL > 0 then error("SMOKE RED: " .. FAIL .. " failing checks") end
print("SMOKE GREEN" .. (SKIP > 0 and (" (" .. SKIP .. " live checks skipped behind the verification wall)") or ""))
