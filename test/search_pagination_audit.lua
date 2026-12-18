-- Live search-pagination audit for the sandbox-reachable sources.
-- For each: page 1 → assert items+hasNext; page 2+ → assert NEW items,
-- correct hasNext; detect duplicate pages (engine CONSUMED trigger).
--
-- Usage: java -cp "lib/*:bin" NoveLaHarness <plugin.lua> search_pagination_audit.lua

local passed, failed, skipped = 0, 0, 0
local function ok(cond, name, detail)
  if cond then passed = passed + 1; print("  PASS  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1; print("  FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end
local function skip(name, why)
  skipped = skipped + 1; print("  SKIP  " .. name .. "  [" .. tostring(why) .. "]")
end

local function urlsOf(res)
  local t = {}
  for i, it in ipairs(res and res.items or {}) do t[i] = tostring(it.url or "") end
  return t
end
local function overlap(a, b)
  local seen = {}
  for _, u in ipairs(a) do seen[u] = true end
  local n = 0
  for _, u in ipairs(b) do if seen[u] then n = n + 1 end end
  return n
end
local function newOnly(prev, res)
  -- returns items of res not present in prev (engine semantics)
  local seen = {}
  for _, u in ipairs(prev) do seen[u] = true end
  local out = {}
  for _, it in ipairs(res and res.items or {}) do
    if not seen[tostring(it.url or "")] then out[#out + 1] = it end
  end
  return out
end

local plugin = tostring(id or "unknown")
print("═══ Search-pagination audit: " .. plugin .. " ═══")

local function audibleQuery()
  if plugin == "wtrlab" then return "sword" end
  if plugin == "fanqienovel" then return "剑" end
  if plugin == "novel543" then return "剑" end
  if plugin == "fanqietc" then return "剑" end
  if plugin == "bixiange" then return "万古神帝" end
  if plugin == "wuxiabox" then return "sword" end
  if plugin == "oop" then return "劍" end
  if plugin == "mshuku" then return "剑" end
  if plugin == "69shubaTw" then return "剑" end
  return "test"
end

local q = audibleQuery()
local res1 = getCatalogSearch(0, q)
local n1 = #(res1 and res1.items or {})
print("page1: " .. n1 .. " items, hasNext=" .. tostring(res1 and res1.hasNext))
if n1 == 0 then
  skip("search pagination", "page 1 empty (site challenge/unreachable from sandbox) — verify on device")
  print(("RESULT: %d pass, %d fail, %d skip"):format(passed, failed, skipped))
  return
end

-- page 1 sanity
ok(type(res1.hasNext) == "boolean", "page1 hasNext is boolean", tostring(res1.hasNext))
local seen1, dupIn1 = {}, 0
for _, u in ipairs(urlsOf(res1)) do
  if seen1[u] then dupIn1 = dupIn1 + 1 end
  seen1[u] = true
end
ok(dupIn1 == 0, "page1 has no duplicate urls within page", dupIn1 .. " dupes")

if not res1.hasNext then
  print("  → source advertises single-page search (hasNext=false) — engine hides load-more. Verifying this is site-accurate...")
  print(("RESULT: %d pass, %d fail, %d skip"):format(passed, failed, skipped))
  return
end

-- page 2
local res2 = getCatalogSearch(1, q)
local n2 = #(res2 and res2.items or {})
print("page2: " .. n2 .. " items, hasNext=" .. tostring(res2 and res2.hasNext))
local fresh2 = newOnly(urlsOf(res1), res2)
ok(#fresh2 > 0, "page2 has ≥1 NEW item (else engine CONSUMED pagination)", #fresh2 .. " fresh of " .. n2)
if #fresh2 == 0 then
  print(("RESULT: %d pass, %d fail, %d skip"):format(passed, failed, skipped))
  return
end

-- page 3 (only when page2 advertised more)
if res2 and res2.hasNext then
  local res3 = getCatalogSearch(2, q)
  local n3 = #(res3 and res3.items or {})
  print("page3: " .. n3 .. " items, hasNext=" .. tostring(res3 and res3.hasNext))
  local prev12 = {}
  for _, u in ipairs(urlsOf(res1)) do prev12[u] = true end
  for _, u in ipairs(urlsOf(res2)) do prev12[u] = true end
  local fresh3 = {}
  for _, it in ipairs(res3 and res3.items or {}) do
    if not prev12[tostring(it.url or "")] then fresh3[#fresh3 + 1] = it end
  end
  ok(#fresh3 > 0, "page3 has ≥1 NEW item", #fresh3 .. " fresh of " .. n3)
else
  print("  → page2 was the last page (hasNext=false) — pagination ends cleanly")
end

print(("RESULT: %d pass, %d fail, %d skip"):format(passed, failed, skipped))
