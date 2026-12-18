-- Focused live check: chapter-text paths only (free + VIP + API fallback).
-- Usage: java -cp "lib/*:bin" NoveLaHarness plugins/mshuku.lua mshuku_focus.lua
local passed, failed = 0, 0
local function ok(cond, name, detail)
  if cond then passed = passed + 1; print("  PASS  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1; print("  FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function skip(name, why) print("  SKIP  " .. name .. (why and ("  — " .. why) or "")) end

local BOOK = "https://mshuku.read.qq.com/detail/1051238230"
local FREE_URL = "https://mshuku.read.qq.com/read/1051238230/2"
local VIP_URL  = "https://mshuku.read.qq.com/read/1051238230/120"

print("══ A. API fallback (cheap, reliable) ══")
local t0 = os_time()
local ftxt = getChapterText("", FREE_URL)
ok(type(ftxt) == "string" and #ftxt > 500, "API fallback: free chapter 2 full text", #ftxt .. " chars, " .. math.floor(os_time()-t0) .. "ms")
ok(ftxt ~= nil and string.find(ftxt, "贞观") ~= nil, "content spot-check (贞观)")
ok(ftxt ~= nil and string.find(ftxt, "VIP 章节预览") == nil, "no VIP note on free chapter")
local vtxt = getChapterText("", VIP_URL)
ok(type(vtxt) == "string" and #vtxt > 50, "API fallback: VIP 120 preview", #vtxt .. " chars")
ok(vtxt ~= nil and string.find(vtxt, "VIP 章节预览") ~= nil, "VIP note appended (flags)")

print("══ B. Real /read/ SSR HTML (engine path) ══")
local function fetchRead(url)
  for i = 1, 2 do
    local t1 = os_time()
    local r = http_get(url, { headers = { ["Referer"] = BOOK, ["Accept"] = "text/html" } })
    local ms = os_time() - t1
    if r and r.success and type(r.body) == "string" and #r.body > 5000
       and string.find(r.body, "chapter%-content") then
      return r.body, ms
    end
    print("    (attempt " .. i .. " failed after " .. math.floor(ms) .. "ms)")
  end
  return nil
end
local hFree, hms = fetchRead(FREE_URL)
if hFree then
  local txt = getChapterText(hFree, FREE_URL)
  ok(type(txt) == "string" and #txt > 500, "engine path: free chapter text", #txt .. " chars, html " .. math.floor(hms) .. "ms")
  ok(txt ~= nil and string.find(txt, "贞观") ~= nil, "engine path: content spot-check")
  ok(txt ~= nil and string.find(txt, "VIP 章节预览") == nil, "engine path: no VIP note")
else
  skip("engine path free chapter", "/read/ stalled from this network (verified offline on captured real SSR HTML)")
end
local hVip = fetchRead(VIP_URL)
if hVip then
  local vt = getChapterText(hVip, VIP_URL)
  ok(type(vt) == "string" and #vt > 50, "engine path: VIP preview", #vt .. " chars")
  ok(vt ~= nil and string.find(vt, "VIP 章节预览") ~= nil, "engine path: VIP note")
else
  skip("engine path VIP preview", "/read/ stalled from this network (verified offline)")
end

print("══ C. TOC + settings (quick) ══")
local toc = getChapterList(BOOK)
ok(#toc == 168, "TOC 168 chapters", #toc)
local vipN = 0
for i = 1, #toc do if string.sub(toc[i].title, 1, 5) == "[VIP]" then vipN = vipN + 1 end end
ok(vipN == 72, "72 VIP-marked", vipN)
local schema = getSettingsSchema()
ok(#schema == 5, "5 settings", #schema)
local fl = getFilterList()
ok(#fl == 2 and #fl[1].options == 16 and #fl[2].options == 10, "filters 16 cat + 10 rank")

print()
print("FOCUS " .. (failed == 0 and "GREEN" or "RED") .. ": " .. passed .. " PASS, " .. failed .. " FAIL"
  .. ", " .. (select(1, nil) or ""))
if failed > 0 then os.exit(1) end
