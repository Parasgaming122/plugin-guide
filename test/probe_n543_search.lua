-- Live probe: does novel543.com/search/{kw} paginate?
local SITE = "https://www.novel543.com"
local r = http_get(SITE .. "/search/" .. url_encode("剑"), {
  headers = {
    ["User-Agent"] = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36",
    ["Accept"] = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
    ["Accept-Language"] = "zh-TW,zh;q=0.9",
  }
})
print("code:", r.code, "success:", r.success, "len:", r.body and #r.body or 0)
if r.body then
  -- look for pagination markers
  local body = r.body
  local n = 0
  for m in body:gmatch('href="([^"]*)"' ) do
    if m:find("search", 1, true) and m:find("page", 1, true) then
      n = n + 1
      if n <= 8 then print("PAGER-LINK: " .. m) end
    end
  end
  print("pager links with search+page:", n)
  -- count result items
  local items = 0
  for _ in body:gmatch('list%-group%-item') do items = items + 1 end
  print("list-group-item count:", items)
  -- any "下一頁"/"next" markers
  print("has 下一頁:", body:find("下一頁") ~= nil)
  print("has pagination class:", body:find("pagination") ~= nil)
  -- dump first page of items area for inspection
  local i = body:find("pagination")
  if i then print("PAGINATION CTX: " .. body:sub(math.max(1, i - 400), i + 600)) end
end
