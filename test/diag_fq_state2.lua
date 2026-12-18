local p1 = getCatalogSearch(0, "斗罗大陆")
local raw = get_preference("fanqienovel_search_state")
if raw and raw:find('"urls"', 1, true) then
  print("STATE FORMAT: urls (v1.0.5) length=" .. #raw)
else
  print("STATE FORMAT: " .. tostring(raw and raw:sub(1, 60) or "nil"))
end
local p2 = getCatalogSearch(1, "斗罗大陆")
local seen = {}
for i = 1, #(p1 and p1.items or {}) do seen[p1.items[i].url] = true end
local dupes = 0
for i = 1, #(p2 and p2.items or {}) do if seen[p2.items[i].url] then dupes = dupes + 1 end end
print("page2 items: " .. #(p2 and p2.items or {}) .. " dupes vs page1: " .. dupes)
