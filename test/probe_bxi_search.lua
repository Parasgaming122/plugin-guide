-- Direct probe of bixiange search POST → redirect → result page flow.
local function tryBxi(base, kw)
  local enc = url_encode_charset(kw, "GBK")
  local form = "keyboard=" .. enc .. "&show=title&tempid=1&tbname=news"
  local r = http_post(base .. "/e/search/indexpage.php", form, {
    headers = {
      ["Content-Type"] = "application/x-www-form-urlencoded",
      ["Referer"] = base .. "/",
      ["User-Agent"] = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36",
    }
  })
  print(base .. " POST → code=" .. tostring(r.code) .. " success=" .. tostring(r.success) .. " len=" .. tostring(r.body and #r.body or 0))
  local loc = nil
  if r.headers then
    for k, v in pairs(r.headers) do
      if string.lower(k) == "location" then loc = v end
    end
  end
  print("  location: " .. tostring(loc))
  if r.body then
    print("  body head: " .. string.sub(r.body, 1, 120):gsub("%s+", " "))
    print("  is notice page: " .. tostring(string.find(r.body, "信息提示", 1, true) ~= nil or string.find(r.body, "searchid", 1, true) ~= nil))
  end
  return r, loc
end

local kw = "凡人修仙传"
print("=== bixiange.top ===")
tryBxi("https://www.bixiange.top", kw)
print("=== bxg123.cc ===")
tryBxi("https://www.bxg123.cc", kw)
