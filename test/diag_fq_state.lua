local p1 = getCatalogSearch(0, "斗罗大陆")
local raw = get_preference("fanqienovel_search_state")
print("STATE RAW: " .. tostring(raw))
local p2 = getCatalogSearch(1, "斗罗大陆")
print("page2 count: " .. #(p2 and p2.items or {}))
local j = json_parse(raw or "")
if type(j) == "table" then
  print("state q = [" .. tostring(j.q) .. "] ids=" .. #j.ids)
  local has = false
  for _, id in ipairs(j.ids) do if id == "7607520864891849790" then has = true end end
  print("state contains the dupe id: " .. tostring(has))
else
  print("state JSON PARSE FAILED")
end
