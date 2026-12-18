-- Replicate bixiange postSearch exactly and walk the redirect chain.
local function postSearch(base, query)
  local ok, enc = pcall(url_encode_charset, query, "GBK")
  if not (ok and type(enc) == "string" and enc ~= "") then enc = url_encode(query) end
  print("  encoded: " .. tostring(enc))
  local form = "keyboard=" .. enc .. "&show=title&classid=0"
  local r = http_post(base .. "/e/search/indexpage.php", form, {
    headers = {
      ["Content-Type"] = "application/x-www-form-urlencoded",
      ["Referer"] = base .. "/",
      ["Accept"]   = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
    },
    charset = "GBK"
  })
  print("  POST → code=" .. tostring(r.code) .. " success=" .. tostring(r.success) .. " len=" .. tostring(r.body and #r.body or 0))
  if r.headers then
    for k, v in pairs(r.headers) do
      print("    hdr[" .. tostring(k) .. "]=" .. tostring(v))
    end
  end
  return r
end

local base = "https://www.bixiange.top"
print("=== 万古神帝 via plugin-identical postSearch ===")
local r = postSearch(base, "万古神帝")
if r.body then
  print("  notice page? " .. tostring(string.find(r.body or "", "信息提示", 1, true) ~= nil))
end
