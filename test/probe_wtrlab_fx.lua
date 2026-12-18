-- probe: validate fx-battery assumptions against wtrlab-miru (scratch file)
local function dump(v)
  if type(v) ~= "table" then return tostring(v) end
  local parts = {}
  for i, x in ipairs(v) do parts[#parts + 1] = tostring(x) end
  if #parts > 0 then return "ARR(" .. #parts .. "): " .. table.concat(parts, ",") end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  return "MAP: " .. table.concat(keys, ",")
end

print("id=" .. tostring(id) .. " version=" .. tostring(version))

local r1 = tagSearchResolve("system", "0")
print("system ->", dump(r1))
local r2 = tagSearchResolve("801", "0")
print("801 ->", dump(r2))
local r3 = tagSearchResolve("sys", "0")
print("sys ->", dump(r3))

local sc = getSettingsSchema()
print("schema n=", type(sc) == "table" and #sc or "?")
if type(sc) == "table" then
  for _, s in ipairs(sc) do print("  key:", dump(s)) end
end

-- RAW decrypt with monkey-patched http_get
local PAYLOAD = [[arr:H6osy54yGq4z+vZEJPgfUg==:gzKkfsaUiKjSeSUimXv15A==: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]]
local MOCKS = { ["api/reader/get"] = '{"success":true,"chapter":{"id":1},"data":{"data":{"body":' ..
  json_stringify(PAYLOAD) .. ',"title":"x"}}}' }
local MOCKS = {}
local real_http_get, real_http_post = http_get, http_post
local function fx_http(url, opts)
  if type(url) == "string" then
    for frag, body in pairs(MOCKS) do
      if url:find(frag, 1, true) then
        return { success = true, body = body, code = 200, headers = {} }
      end
    end
  end
  return nil
end
http_get = function(url, opts) return fx_http(url, opts) or real_http_get(url, opts) end
http_post = function(url, body, opts) return fx_http(url, opts) or real_http_post(url, body, opts) end
set_preference("wtrlab_miru_mode", "raw")
local text = getChapterText("", "https://wtr-lab.com/en/novel/93618/primordial-era/chapter-1")
print("RAW len:", text and #text or "nil")
print("RAW head:", text and text:sub(1, 60):gsub("\n", " | ") or "nil")
print("has 叶素惜:", text and text:find("叶素惜") ~= nil)
print("has arr::", text and text:find("arr:", 1, true) ~= nil)

-- turnstile path
miru_reset_error()
MOCKS["api/reader/get"] = '{"success":false,"requireTurnstile":true,"message":"Please complete the Turnstile challenge to continue reading","threshold":15,"count":47}'
local okE, err = pcall(getChapterText, "", "https://wtr-lab.com/en/novel/93618/primordial-era/chapter-1")
print("turnstile raised:", okE == false, "| err head:", okE and "-" or tostring(err):sub(1, 90):gsub("\n", " "))
print("miru_last_error:", tostring(miru_last_error()):sub(1, 110):gsub("\n", " "))
