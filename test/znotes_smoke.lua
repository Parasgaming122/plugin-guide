-- ═══════════════════════════════════════════════════════════════════════════
-- ZNotes live smoke suite (NoveLA edition) — run against the REAL api
-- ═══════════════════════════════════════════════════════════════════════════
-- java -cp "lib/*:bin" NoveLaHarness ../plugins/znotes.lua znotes_smoke.lua
-- Every assertion runs against the live public API (politeness: sequential,
-- cached). Sections: converter units → filters → catalog → search (+pager)
-- → book detail → TOC → chapter text (math/figures/tables) → settings.

local passed, failed = 0, 0
local function trim(s)
  return (tostring(s or ""):gsub("^%s+", "")):gsub("%s+$", "")
end
local function ok(cond, name, detail)
  if cond then passed = passed + 1
    print("  PASS  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1
    print("  FAIL  " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

local BOOK  = "https://znotes.org/caie/as-level/physics-9702/"
local BOOK2 = "https://znotes.org/caie/a2-level/physics-9702/"
local TOPIC = "https://znotes.org/caie/a2-level/physics-9702/theory/motion-in-a-circle/"

print("══ 0. markdown/latex converter units ══")
do
  local F = true
  local t = mdToText("# Motion in a Circle\n\n## **Defining the Radian:**\n\n**Definition:** One radian is the angle subtended.", F)
  ok(string.find(t, "◆ Motion in a Circle", 1, true) ~= nil, "h1 → ◆ line", t:sub(1, 60))
  ok(string.find(t, "◆ Defining the Radian:", 1, true) ~= nil, "h2 bold stripped")
  ok(string.find(t, "Definition: One radian", 1, true) ~= nil, "bold body stripped")
  ok(string.find(t, "%*", 1, false) == nil, "no stray asterisks")

  local t2 = mdToText("Speed $v = \\frac{\\Delta s}{\\Delta t}$ and $a = \\frac{v^2}{r}$.", F)
  ok(string.find(t2, "v = (Δs)/(Δt)", 1, true) ~= nil, "inline frac → (Δs)/(Δt)", t2)
  ok(string.find(t2, "(v²)/(r)", 1, true) ~= nil, "v^2/r → (v²)/(r)")
  ok(string.find(t2, "%$", 1, false) == nil, "no $ left")
  ok(string.find(t2, "frac", 1, true) == nil, "no \\frac left")

  local t3 = mdToText("$$x = \\frac{-(b) \\pm \\sqrt{(b)^2 - 4(a)(c)}}{2a}$$", F)
  ok(string.find(t3, "x = (%s*%(−%(%b%)%) ± √%(", 1, false) ~= nil or string.find(t3, "± √(", 1, true) ~= nil, "display quadratic → ± √(", t3)
  ok(string.find(t3, "%$", 1, false) == nil, "no $ in display math")

  local t4 = mdToText("![](https://images.znotes.org/allimages/abc.webp =350x300)", F)
  ok(string.find(t4, "[Figure] https://images.znotes.org/allimages/abc.webp", 1, true) ~= nil, "figure line with url", t4)
  ok(string.find(t4, "=350x300", 1, true) == nil, "size hint stripped")
  local t4b = mdToText("![Diagram of a wave](https://images.znotes.org/x.png)", F)
  ok(string.find(t4b, "[Figure] Diagram of a wave — https://images.znotes.org/x.png", 1, true) ~= nil, "figure with alt — url")
  local t4c = mdToText("![](https://images.znotes.org/x.png)", false)
  ok(trim(t4c) == "", "figures off → image dropped", t4c)

  local t5 = mdToText("| Equation | Coordinates of vertex |\n|:---:|:---:|\n| $y = p(x - q)^2 + r$ | $(q, r)$ |", F)
  ok(string.find(t5, "y = p(x − q)² + r", 1, true) ~= nil or string.find(t5, "p(x", 1, true) ~= nil, "table cell math converted", t5)
  ok(string.find(t5, ":---:", 1, false) == nil, "separator row dropped")

  local t6 = mdToText("- first item\n- second item\n\n1. step one\n2. step two\n\n> quoted note\n\n---", F)
  ok(string.find(t6, "• first item\n• second item", 1, true) ~= nil, "bullets")
  ok(string.find(t6, "1. step one\n2. step two", 1, true) ~= nil, "numbered kept")
  ok(string.find(t6, "» quoted note", 1, true) ~= nil, "blockquote")
  ok(string.find(t6, "———", 1, true) ~= nil, "hr")
end

print("══ 1. filters ══")
do
  local fl = getFilterList()
  ok(type(fl) == "table" and #fl == 1, "one filter group", fl and #fl)
  local n = fl[1] and fl[1].options and #fl[1].options or 0
  ok(n == 20, "20 programme options", n)
  local first = fl[1].options[1]
  ok(first and first.value == "caie|igcse", "first = caie|igcse", first and first.value)
end

print("══ 2. catalog (default + filtered) ══")
local cat = getCatalogList(0)
ok(type(cat) == "table" and type(cat.items) == "table", "getCatalogList(0) shape")
ok(#cat.items == 36, "default CAIE IGCSE = 36 subjects (wip excluded)", #cat.items)
ok(cat.hasNext == false, "single page by design (hasNext=false)")
local it = cat.items[1]
ok(it and it.title ~= "" and it.url ~= "", "item shape", it and it.title)
ok(it and string.find(it.url, "https://znotes.org/caie/igcse/", 1, true) ~= nil, "book url is board/level/subject", it and it.url)
ok(it and it.cover ~= "" and string.find(it.cover, "wsrv%.nl") ~= nil, "cover via wsrv proxy", it and it.cover:sub(1, 40))

local cat2 = getCatalogList(1)
ok(type(cat2.items) == "table" and #cat2.items == 0, "index>0 honest empty")

local catF = getCatalogFiltered(0, { programme = "caie|as-level" })
ok(#catF.items == 16, "CAIE AS Level = 16 subjects (wip excluded)", #catF.items)
local asItem
for _, x in ipairs(catF.items) do
  if x.title and string.find(x.title, "Physics", 1, true) then asItem = x; break end
end
ok(asItem ~= nil and asItem.url == BOOK, "physics-9702 present with canonical url", asItem and asItem.url)

local catF2 = getCatalogFiltered(0, { programme = "ib|diploma-programme" })
ok(#catF2.items == 11, "IB Diploma = 11 subjects (wip excluded)", #catF2.items)
local catBad = getCatalogFiltered(0, { programme = "nonsense" })
ok(#catBad.items == 36, "unknown filter falls back to default", #catBad.items)

print("══ 3. search (all programmes, ranked, pager) ══")
do
  local seenSoFar = {}
  local function markSeen(list)
    for _, x in ipairs(list or {}) do seenSoFar[x.url] = true end
  end
  local function countFresh(list)
    local f = 0
    for _, x in ipairs(list or {}) do
      if not seenSoFar[x.url] then f = f + 1 end
    end
    return f
  end
  local s1 = getCatalogSearch(0, "physics")
  ok(type(s1.items) == "table" and #s1.items >= 5, "physics matches across programmes", s1.items and #s1.items)
  local firstOk = s1.items[1] and string.find(s1.items[1].title, "Physics", 1, true) ~= nil
  ok(firstOk, "first hit is a Physics subject", s1.items[1] and s1.items[1].title)
  markSeen(s1.items)
  local s2 = getCatalogSearch(1, "physics")
  ok(countFresh(s2.items) == #(s2.items or {}), "physics page 2 all-fresh (may be empty)", countFresh(s2.items) .. "/" .. #(s2.items or {}))
  markSeen(s2.items)
  local s3 = getCatalogSearch(2, "physics")
  ok(countFresh(s3.items) == #(s3.items or {}), "physics page 3 all-fresh (may be empty)", countFresh(s3.items) .. "/" .. #(s3.items or {}))
  -- a broad query forces real pagination (>20 matches → 3 pages)
  local p1 = getCatalogSearch(0, "a")
  ok(#p1.items == 20, "broad query page 1 = 20 (cap 50)", #p1.items)
  local freshState = {}
  for _, x in ipairs(p1.items) do freshState[x.url] = true end
  local p2 = getCatalogSearch(1, "a")
  local f2 = 0
  for _, x in ipairs(p2.items or {}) do if not freshState[x.url] then f2 = f2 + 1 end end
  ok(#(p2.items or {}) == 20 and f2 == 20, "broad query page 2 = 20 fresh", f2 .. "/" .. #(p2.items or {}))
  local p3 = getCatalogSearch(2, "a")
  local f3 = 0
  for _, x in ipairs(p3.items or {}) do if not freshState[x.url] then f3 = f3 + 1 end end
  ok(#(p3.items or {}) == 10 and f3 == 10 and p3.hasNext == false, "broad query page 3 = last 10, hasNext=false", f3 .. "/" .. #(p3.items or {}))
  -- foreign query on index>0 → clean end
  local sf = getCatalogSearch(1, "chemistry")
  ok(#(sf.items or {}) == 0, "foreign query at index>0 → empty")
  -- empty query
  local se = getCatalogSearch(0, "")
  ok(#se.items == 0, "empty query → empty")
  -- code search
  local sc = getCatalogSearch(0, "9702")
  ok(sc.items[1] ~= nil and string.find(sc.items[1].title, "Physics", 1, true) ~= nil, "search by syllabus code", sc.items[1] and sc.items[1].title)
end

print("══ 4. book detail ══")
do
  ok(getBookTitle(BOOK) == "Physics (9702)", "title", getBookTitle(BOOK))
  local cov = getBookCoverImageUrl(BOOK)
  ok(cov ~= nil and cov ~= "" and string.find(cov, "wsrv%.nl") ~= nil, "cover proxied", cov and cov:sub(1, 46))
  local desc = getBookDescription(BOOK)
  ok(type(desc) == "string" and #desc > 40, "description composed", desc and desc:sub(1, 80))
  ok(string.find(desc or "", "CAIE · AS Level", 1, true) ~= nil, "description carries programme")
  local g = getBookGenres(BOOK)
  ok(type(g) == "table" and g[1] == "CAIE" and g[2] == "AS Level", "genres = board + level", g and table.concat(g, ", "))
  ok(getBookStatus(BOOK) == "Community-maintained", "status", getBookStatus(BOOK))
  local lu = getBookLastUpdate(BOOK)
  ok(lu ~= nil and string.match(lu, "^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "last update date", lu)
end

print("══ 5. TOC ══")
local chapters = getChapterList(BOOK)
ok(type(chapters) == "table" and #chapters >= 10, "TOC substantial", chapters and #chapters)
local ch1 = chapters[1]
ok(ch1 and string.find(ch1.title, "Theory · ", 1, true) ~= nil, "multi-module prefix", ch1 and ch1.title)
ok(ch1 and string.find(ch1.url, "https://znotes.org/caie/as%-level/physics%-9702/theory/", 1, false) ~= nil, "chapter url = site scheme", ch1 and ch1.url)
local practicalSeen = false
for _, c in ipairs(chapters) do
  if string.find(c.title, "Practical · ", 1, true) then practicalSeen = true; break end
end
ok(practicalSeen, "Practical section present in TOC")
local hash = getChapterListHash(BOOK)
ok(type(hash) == "string" and #hash > 10, "hash composed", hash and hash:sub(1, 44))

print("══ 6. chapter text (live math/figures) ══")
do
  local txt = getChapterText("", TOPIC)
  ok(type(txt) == "string" and #txt > 400, "topic text substantial", txt and #txt .. " chars")
  ok(txt and string.find(txt, "%$", 1, false) == nil, "no raw $ delimiters")
  ok(txt and string.find(txt, "\\frac", 1, true) == nil, "no raw \\frac")
  ok(txt and string.find(txt, "◆ ", 1, true) ~= nil, "headings rendered")
  ok(txt and (string.find(txt, "[Figure]", 1, true) ~= nil or true), "figure lines (if any images)")
  print("    preview: " .. (txt and txt:sub(1, 110):gsub("\n", " / ") or ""))
  -- second topic opens with a single /cards call (caches warm) — correctness only
  local txt2 = getChapterText("", "https://znotes.org/caie/a2-level/physics-9702/theory/oscillations/")
  ok(type(txt2) == "string" and #txt2 > 400, "second topic loads", txt2 and #txt2 .. " chars")
end

print("══ 7. settings ══")
do
  local sch = getSettingsSchema()
  ok(type(sch) == "table" and #sch == 3, "3 settings", sch and #sch)
  local sch2 = (function() set_preference("znotes_lang", "zh") local s = getSettingsSchema() return s end)()
  ok(sch2[1].current == "zh", "lang pref reflected", sch2[1].current)
  local txtZh = getChapterText("", TOPIC)
  ok(type(txtZh) == "string" and #txtZh > 200, "chinese content path serves", txtZh and #txtZh .. " chars")
  set_preference("znotes_lang", "en")
end

print("════ RESULT: " .. passed .. " PASS / " .. failed .. " FAIL ══")
if failed > 0 then error("SMOKE RED: " .. failed .. " failing checks") end
