-- diagnose fanqienovel search page-2 duplication
local function dump(items, label)
  print("== " .. label .. " (" .. #(items or {}) .. ") ==")
  for i = 1, #(items or {}) do
    print(string.format("  %2d. %s | %s", i, tostring(items[i].url), tostring(items[i].title)))
  end
end

local p1 = getCatalogSearch(0, "斗罗大陆")
dump(p1 and p1.items, "page1")

local p2 = getCatalogSearch(1, "斗罗大陆")
dump(p2 and p2.items, "page2")

local seen = {}
for i = 1, #(p1 and p1.items or {}) do seen[p1.items[i].url] = true end
for i = 1, #(p2 and p2.items or {}) do
  if seen[p2.items[i].url] then
    print("DUPE: " .. p2.items[i].url .. " | " .. tostring(p2.items[i].title))
  end
end
