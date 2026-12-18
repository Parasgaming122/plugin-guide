-- probe3: what does oop-miru 1.2.0 return for the header-only chapter fixture?
local BOOK = "https://www.oop.tw/abooka/a3292752a/"
local CH1 = "https://www.oop.tw/areada/a3292752a/a1165075a.html"
local r1 = http_get(CH1)
print("fetch ok:", r1 and r1.success)
local text1 = getChapterText(r1.body, CH1)
print("len:", text1 and #text1 or "nil")
print("FULL TEXT:", text1 and text1:sub(1, 400) or "nil")
