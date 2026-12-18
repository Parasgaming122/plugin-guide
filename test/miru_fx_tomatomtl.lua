-- ═══════════════════════════════════════════════════════════════════════════
-- miru_fx_tomatomtl.lua — OFFLINE battery for the self-contained TomatoMTL
-- port (v1.1.3 / 1.1.3-miru.1). tomatomtl.com Cloudflare-challenges
-- datacenter IPs, so live traffic is replaced by: NIST CBC-AES128 KAT, a
-- Python-encrypted CJK round-trip fixture, a synthetic encrypted chapter page
-- through getChapterText, the login-required/no-content error paths, and
-- catalog/search/book-detail parsing on captured-shape JSON fixtures.
-- Edition-aware: runs on BOTH harnesses (NoveLaHarness + plugins/tomatomtl.lua
-- and MiruHarness + plugins-miru/tomatomtl-miru.lua).
-- All fixtures were encrypted with Python pycryptodome in the generator
-- (scripts/build_tomatomtl_port.py); the tc_* stack must decrypt them exactly.
-- ═══════════════════════════════════════════════════════════════════════════
local PASS, FAIL = 0, 0
local function ok(cond, label, detail)
  if cond then PASS = PASS + 1; print("  PASS " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else FAIL = FAIL + 1; print("  FAIL " .. label .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local IS_MIRU = (id == "tomatomtl-miru")

-- error recorder (replaces show_error for the whole battery)
local ERRS = {}
show_error = function(title, msg, authUrl)
  ERRS[#ERRS + 1] = { title = title, msg = msg, authUrl = authUrl }
end

-- preference stub: raw mode everywhere (offline — no translation traffic)
local real_get_preference = get_preference
get_preference = function(k)
  if k == (IS_MIRU and "tomatomtl_miru_mode" or "tomatomtl_mode") then return "raw" end
  return ""
end

-- canned HTTP (per-URL-fragment, with hit counters)
local HITS = {}
local MOCKS = {
  ["fanqie-explorer"] = '{"books":[{"book_id":"123","book_name":"  测试书名 ","thumb_url":"http://img.example/origin/origin/pic.jpg","score":"8.5"}],"has_more":true}',
  ["search-proxy.php"] = '{"search_tabs":[{"data":[{"book_data":[{"book_id":"456","book_name":"搜索书","thumb_url":"","score":"9.1"}]}]}]}',
  ["/catalog/123"] = '[{"id":"c1","title":"第1章 开端"},{"id":"c2","title":"第2章"},{"id":"c3","title":"  "}]',
  ["tomatomtl.com/book/123"] = '<html><head><meta property="og:title" content="测试书名"/><meta name="description" content="SEO filler text"/></head><body><a href="/categories/12">玄幻</a> <a href="/categories/13">玄幻</a> <a href="/categories/14">仙侠</a><div class="book-meta-item">Status: Ongoing | Score: 8.5 | Last Updated: 2026-12-15T10:00:00</div><script>const description = "A great CJK novel with\nnewlines";</script></body></html>',
}
local real_http_get, real_http_post = http_get, http_post
http_get = function(url, opts)
  if type(url) == "string" then
    for frag, body in pairs(MOCKS) do
      if url:find(frag, 1, true) then
        HITS[frag] = (HITS[frag] or 0) + 1
        return { success = true, body = body, code = 200, headers = {} }
      end
    end
  end
  return nil
end
http_post = function(url, body, opts)
  if type(url) == "string" then
    for frag, body2 in pairs(MOCKS) do
      if url:find(frag, 1, true) then
        HITS[frag] = (HITS[frag] or 0) + 1
        return { success = true, body = body2, code = 200, headers = {} }
      end
    end
  end
  return nil
end
http_get_batch = function() return nil end

local function lastErr()
  return ERRS[#ERRS]
end

print("══ 1. metadata + surfaces ══")
ok(id == (IS_MIRU and "tomatomtl-miru" or "tomatomtl"), "id", tostring(id))
ok(version == (IS_MIRU and "1.1.3-miru.1" or "1.1.3"), "version", tostring(version))
local sc = getSettingsSchema()
ok(type(sc) == "table" and #sc >= 1, "getSettingsSchema non-empty", sc and #sc or type(sc))
local fl = getFilterList()
ok(type(fl) == "table" and #fl >= 1 and fl[1].key == "gender", "getFilterList gender select", fl and #fl or type(fl))

print("══ 2. NIST SP800-38A CBC-AES128 KAT (F.2.1) ══")
local b64 = function(s) return s end
local katKey = tc_b64ToBytes("K34VFiiu0qar9xWICc9PPA==")
local katIv  = tc_b64ToBytes("AAECAwQFBgcICQoLDA0ODw==")
local katCt  = tc_b64ToBytes("dkmrrIEZskbO6Y6bEukZfVCGy5tQchnuldsROpF2eLJzvta448F0O3EW5p4iIpUWP/HKoWgfrAkSDsowdYbhpw==")
ok(#katKey == 16 and #katIv == 16 and #katCt == 64, "fixture lengths", #katKey .. "/" .. #katIv .. "/" .. #katCt)
local katPt = tc_aesCbcDecrypt128(katCt, katKey, katIv)
ok(#katPt == 48, "KAT plaintext length (3 blocks — the raw vector's 4th block ends in 0x10 and the plugin's correct PKCS7-unpad eats it)", #katPt)
local hex = ""
for i = 1, #katPt do hex = hex .. string.format("%02x", string.byte(katPt, i)) end
ok(hex == "6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e5130c81c46a35ce411e5fbc1191a0a52ef", "KAT plaintext exact (first 3 blocks)", hex:sub(1, 32) .. "...")

print("══ 3. CJK round-trip (Python-encrypted fixture) ══")
local rtPt = tc_aesCbcDecrypt128(tc_b64ToBytes("CzPvQIRSFmLn1KyNIf9VVoczC/b0wZiIXRX9FtLOW1qRvBOcrHnaKTCkoQLIzlyn516KSLjyqnQFX8mzX67kLas0AukK4sWgi+IQMZ8NR5/PoMYsjUdxL16Ij3YzIkkrYt4OBmSJKEhA5bdQR9mG2sn/YJYUm1vRlk+x71cIe14+cePnXgvZID6V1W4tv5OymsWZZsbejnn1vFsshAcPOzmbiiaKRCvFZy622hCuKOaBLXEAeMTgCopErKo74/JPWRNrTcorhM6WPebfbkjWvOtwFU8Ol/OD+iDaUAq+b/o+bkCE0vpzsGeodLbASzB+5CYcZpk9KnJOKBfqCMWXsg=="), tc_b64ToBytes("bNGpNGAR+Am/52Vjdguzew=="), tc_b64ToBytes("ECwKKV1BR7Chfd5XBebifQ=="))
ok(rtPt == "深夜的雨巷里，青石板泛着冷光。她撑着一把褪色的油纸伞，脚步声在寂静中格外清晰。远处的灯笼忽明忽暗，仿佛在诉说着一个古老的故事。他知道，从这一刻起，命运的车轮已经开始转动。", "CJK round-trip exact", (rtPt and #rtPt or "nil") .. " bytes")

print("══ 4. getChapterText end-to-end (synthetic page, raw mode) ══")
local text = getChapterText([[<!DOCTYPE html><html><head><title>TomatoMTL</title></head><body><script>var unlock_code = "bNGpNGAR+Am/52Vjdguze6agKLXPPyYD";</script><script>encryptedData = {"iv": "ECwKKV1BR7Chfd5XBebifQ==", "enc": "CzPvQIRSFmLn1KyNIf9VVoczC/b0wZiIXRX9FtLOW1qRvBOcrHnaKTCkoQLIzlyn516KSLjyqnQFX8mzX67kLas0AukK4sWgi+IQMZ8NR5/PoMYsjUdxL16Ij3YzIkkrYt4OBmSJKEhA5bdQR9mG2sn/YJYUm1vRlk+x71cIe14+cePnXgvZID6V1W4tv5OymsWZZsbejnn1vFsshAcPOzmbiiaKRCvFZy622hCuKOaBLXEAeMTgCopErKo74/JPWRNrTcorhM6WPebfbkjWvOtwFU8Ol/OD+iDaUAq+b/o+bkCE0vpzsGeodLbASzB+5CYcZpk9KnJOKBfqCMWXsg=="};</script></body></html>]], "https://tomatomtl.com/book/123/ch1/")
ok(type(text) == "string", "chapter text returned", text and (#text .. " chars") or "nil")
ok(text == "深夜的雨巷里,青石板泛着冷光。她撑着一把褪色的油纸伞,脚步声在寂静中格外清晰。远处的灯笼忽明忽暗,仿佛在诉说着一个古老的故事。他知道,从这一刻起,命运的车轮已经开始转动。", "decrypted text matches the fixture exactly (post-NFKC)", text and #text or "nil")
ok(#ERRS == 0, "no show_error on the happy path", #ERRS)

print("══ 5. login-required path (no encryptedData) ══")
ERRS = {}
local nilText = getChapterText([[<html><body><script>var unlock_code = "QUJDREVGRw==";</script><p>no encryptedData here</p></body></html>]], nil)
ok(nilText == nil, "returns nil without encryptedData", tostring(nilText))
local e = lastErr()
ok(e ~= nil and e.title == "Login required", "Login required surfaced", e and e.title or "nil")
ok(e ~= nil and e.authUrl == baseUrl .. "/user/login", "authUrl gateway (3-arg show_error)", e and tostring(e.authUrl) or "nil")

print("══ 6. no-content path (<40 chars decrypted) ══")
ERRS = {}
local short = getChapterText([[<!DOCTYPE html><html><head><title>TomatoMTL</title></head><body><script>var unlock_code = "0gbSGKYYPxno1EWI024t+85M3aI=";</script><script>encryptedData = {"iv": "fHtqAcPhNuauArc7pt0wOQ==", "enc": "bxfGM3riVJzSh/KmyBltUQ=="};</script></body></html>]], nil)
ok(short == nil, "returns nil for a divider page", tostring(short))
e = lastErr()
ok(e ~= nil and e.title == "Chapter has no content", "honest no-content error", e and e.title or "nil")

print("══ 7. catalog + search + book details (captured shapes) ══")
local cat = getCatalogList(0)
ok(type(cat) == "table" and #cat.items == 1, "explorer item count", cat and #cat.items or "nil")
local it = cat.items[1]
ok(it and it.title == "测试书名", "title cleaned (trimmed)", it and it.title or "nil")
ok(it and it.url == baseUrl .. "/book/123", "book url", it and it.url or "nil")
ok(it and it.cover ~= nil and it.cover:find("^https://") ~= nil
   and it.cover:find("/origin/origin/") == nil, "cover https + double-origin collapse", it and it.cover or "nil")
ok(it and it.rating == "Rating: 8.5/10", "rating format", it and it.rating or "nil")
ok(cat.hasNext == true, "hasNext from has_more", tostring(cat and cat.hasNext))

local sr = getCatalogSearch(0, "test")
ok(type(sr) == "table" and #sr.items == 1 and sr.items[1].title == "搜索书", "search nested-tab shape", sr and #sr.items or "nil")

local chs = getChapterList(baseUrl .. "/book/123")
ok(type(chs) == "table" and #chs == 2, "chapter count (blank title post-filtered)", chs and #chs or "nil")
ok(chs and chs[1] and chs[1].url == baseUrl .. "/book/123/c1/", "chapter url shape", chs and chs[1].url or "nil")
local h = getChapterListHash(baseUrl .. "/book/123")
ok(h == "3", "hash = fresh catalog entry count (pre-filter, 3 raw entries)", tostring(h))

ok(getBookTitle(baseUrl .. "/book/123") == "测试书名", "og:title book title")
local genres = getBookGenres(baseUrl .. "/book/123")
ok(type(genres) == "table" and #genres == 2 and genres[1] == "玄幻" and genres[2] == "仙侠",
   "genres clean+deduped (order kept)", genres and table.concat(genres, ",") or "nil")
ok(getBookStatus(baseUrl .. "/book/123") == "Ongoing", "status parsed", tostring(getBookStatus(baseUrl .. "/book/123")))
ok(getBookRating(baseUrl .. "/book/123") == "Rating: 8.5/10", "book rating parsed")
ok(getBookLastUpdate(baseUrl .. "/book/123") == "2026-12-15", "last update date parsed")
ok(getBookDescription(baseUrl .. "/book/123") == "A great CJK novel with\nnewlines",
   "description from const-description JS literal (\\n unescaped)")

print("══ 8. session cache ══")
ok(HITS["tomatomtl.com/book/123"] == 1, "book page fetched once (cache)", HITS["tomatomtl.com/book/123"])
local genres2 = getBookGenres(baseUrl .. "/book/123")
ok(HITS["tomatomtl.com/book/123"] == 1, "second detail call served from cache", HITS["tomatomtl.com/book/123"])

print("")
print("RESULT: " .. PASS .. " passed, " .. FAIL .. " failed")
if FAIL > 0 then error("miru_fx_tomatomtl: " .. FAIL .. " FAILURES", 0) end
