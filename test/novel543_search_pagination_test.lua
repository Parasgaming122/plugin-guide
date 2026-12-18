-- ═══════════════════════════════════════════════════════════════════════════
-- novel543 v1.0.6 search-pagination test (mocked HTTP layer)
-- ═══════════════════════════════════════════════════════════════════════════
-- The /search/ path is Cloudflare-blocked from datacenter IPs, so the live
-- suite skips it. This test stubs http_get + the preference store at the Lua
-- global level (the plugin resolves them at call time) and drives the FULL
-- pager-following "load more" flow introduced in v1.0.6:
--   page 1 (pager present) → state saved → page 2 via stored href →
--   page 3 (last page, no next) → state cleared → further index = empty.
-- Plus: no-pager search (single page), fetch-failure keeps state, stale/
-- foreign-query state isolation, state overwrite on a fresh search.
--
-- Run: java -cp "lib/*:bin" NoveLaHarness ../plugins/novel543.lua \
--        novel543_search_pagination_test.lua

local passed, failed = 0, 0
local function ok(cond, name, detail)
  if cond then passed = passed + 1
    print("  PASS  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
  else failed = failed + 1
    print("  FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or "")) end
end

-- ── preference store stub (in-memory, survives "plugin reloads") ────────────
local prefStore = {}
local realSetPref = set_preference
local realGetPref = get_preference
set_preference = function(k, v) prefStore[k] = tostring(v or "") return true end
get_preference = function(k) return prefStore[k] or "" end

-- ── mock HTTP router ────────────────────────────────────────────────────────
local hits = {}          -- ordered list of fetched urls
local routes = {}        -- [urlFragment] = { code=200, body=html } or { code=500 }

local function resp(code, body)
  return { success = (code == 200), code = code, body = body, headers = {} }
end

local function itemLi(id, title)
  return table.concat({
    '<li class="media">',
    '<div class="media-left"><a href="/' .. id .. '/"><img src="https://i2.novel543.com/covers/' .. id .. '.jpg"/></a></div>',
    '<div class="media-content"><h3><a href="/' .. id .. '/">' .. title .. '</a></h3>',
    '<p class="desc">test description ' .. id .. '</p><span class="author">author' .. id .. '</span></div>',
    '</li>'
  })
end

local function searchPage(ids, nextPage)
  local lis = {}
  for i, it in ipairs(ids) do lis[#lis + 1] = itemLi(it[1], it[2]) end
  local pager
  if nextPage then
    pager = '<li class="next pagination-link"><a href="/search/' .. nextPage.kw .. '?page=' .. nextPage.n .. '" data-page="' .. (nextPage.n - 1) .. '">&raquo;</a></li>'
  else
    -- last page: Bulma marks the next li disabled (or omits it entirely)
    pager = '<li class="next pagination-link disabled"><a href="#" >&raquo;</a></li>'
  end
  return '<html><body><ul class="list">' .. table.concat(lis) .. '</ul>' ..
    '<div class="pagination mt-5"><ul class="pagination-list">' .. pager .. '</ul></div>' ..
    '</body></html>'
end

local SEARCH1 = "/search/%E5%89%91%E6%9D%A5"              -- page 1 (url_encode("剑来") UTF-8)
local SEARCH1_P2 = "/search/%E5%89%91%E6%9D%A5?page=2"
local SEARCH1_P3 = "/search/%E5%89%91%E6%9D%A5?page=3"
local SEARCH2 = "/search/%E6%96%97%E7%A0%B4"                -- a different CJK query, no pager

routes[SEARCH1]        = resp(200, searchPage({{"111", "剑来A页一之一"}, {"222", "剑来A页一之二"}}, {kw="%E5%89%91%E6%9D%A5", n=2}))
routes[SEARCH1_P2]     = resp(200, searchPage({{"333", "剑来A页二之一"}, {"444", "剑来A页二之二"}}, {kw="%E5%89%91%E6%9D%A5", n=3}))
routes[SEARCH1_P3]     = resp(200, searchPage({{"555", "剑来A页三之一"}, {"666", "剑来A页三之二"}}, nil))
routes[SEARCH2]        = resp(200, searchPage({{"777", "斗破单页之一"}}, nil))   -- NO pager

local function resolveRoute(url)
  -- exact path match first (page 1's fragment is a prefix of ?page=2/3 urls)
  local r = routes[url]
  if r ~= nil then return r end
  for frag, rr in pairs(routes) do
    if string.find(tostring(url), frag, 1, true) then return rr end
  end
  return nil
end

http_get = function(url)
  hits[#hits + 1] = tostring(url)
  -- longest/most-specific fragment match first (?page=2 before the bare query)
  local r = resolveRoute(tostring(url):gsub("^https://www.novel543.com", ""))
  if r == nil then
    return { success = false, code = 404, body = "no route: " .. tostring(url), headers = {} }
  end
  return { success = r.success, code = r.code, body = r.body, headers = {} }
end

-- helpers
local function urlsOf(res)
  local t = {}
  for i, it in ipairs(res and res.items or {}) do t[i] = tostring(it.url or "") end
  return t
end
-- edition-aware: the miru port re-prefixes pref keys and the version string
local IS_MIRU = string.find(tostring(id or ""), "-miru", 1, true) ~= nil
local STATE_KEY = IS_MIRU and "novel543_miru_search_state" or "novel543_search_state"
local EXPECTED_VERSION = IS_MIRU and "1.0.6-miru.1" or "1.0.6"

local function lastHit() return hits[#hits] end

-- ═══════════════════════════════════════════════════════════════════════════
print("══ 1. version + metadata ══")
ok(version == EXPECTED_VERSION, "version is " .. EXPECTED_VERSION, tostring(version))
ok(type(getCatalogSearch) == "function", "getCatalogSearch is a function")

print("══ 2. page 1 with pager → hasNext=true + state saved ══")
local r1 = getCatalogSearch(0, "剑来")
ok(#r1.items == 2, "page 1 served 2 items", #r1.items)
ok(r1.hasNext == true, "page 1 advertises more (pager present)", tostring(r1.hasNext))
local state = prefStore[STATE_KEY] or ""
ok(state ~= "", "search state persisted", string.sub(state, 1, 80) .. "…")
ok(string.find(state, "/search/%E5%89%91%E6%9D%A5?page", 1, true) ~= nil,
  "state stores the pager's page-2 href")
ok(string.find(state, '"q"', 1, true) ~= nil,
  "state keyed by the RAW query (q field present)")

print("══ 3. page 2 ('load more') follows the STORED href ══")
local before = #hits
local r2 = getCatalogSearch(1, "剑来")
ok(#r2.items == 2, "page 2 served 2 items", #r2.items)
ok(r2.items[1] ~= nil and string.find(tostring(r2.items[1].url), "/333/", 1, true) ~= nil,
  "page 2 has NEW books (333)", tostring(r2.items[1] and r2.items[1].url))
ok(lastHit() == "https://www.novel543.com/search/%E5%89%91%E6%9D%A5?page=2",
  "page 2 fetched the STORED pager href (not a synthesized url)", lastHit())
ok(#hits == before + 1, "exactly one fetch for page 2", (#hits - before) .. " fetches")
ok(r2.hasNext == true, "page 2 advertises more", tostring(r2.hasNext))
state = prefStore[STATE_KEY] or ""
ok(string.find(state, "?page", 1, true) ~= nil, "state advanced to the page-3 href")

print("══ 4. page 3 = last page → hasNext=false, state cleared ══")
local r3 = getCatalogSearch(2, "剑来")
ok(#r3.items == 2, "page 3 served 2 items", #r3.items)
ok(r3.hasNext == false, "page 3 is the last (no next link)", tostring(r3.hasNext))
ok((prefStore[STATE_KEY] or "") == "", "state cleared after the last page")

print("══ 5. index beyond the last page → empty (no resurrection) ══")
local r4 = getCatalogSearch(3, "剑来")
ok(#r4.items == 0 and r4.hasNext == false, "no state → empty page, engine ends cleanly")

print("══ 6. search with NO pager → single page (old behavior preserved) ══")
local s1 = getCatalogSearch(0, "斗破")
ok(#s1.items == 1, "single-page search served", #s1.items)
ok(s1.hasNext == false, "no pager → hasNext=false", tostring(s1.hasNext))
ok((prefStore[STATE_KEY] or "") == "", "no state written for a pagerless search")
local s2 = getCatalogSearch(1, "斗破")
ok(#s2.items == 0 and s2.hasNext == false, "index 1 of a pagerless search → empty")

print("══ 7. foreign query cannot continue another query's state ══")
prefStore[STATE_KEY] = '{"q":"剑来","next":"' .. baseUrl .. 'search/%E5%89%91%E6%9D%A5?page\u003d2","t":' .. tostring(os_time and os_time() or 0) .. '}'
local f1 = getCatalogSearch(1, "斗破")
ok(#f1.items == 0 and f1.hasNext == false, "page 2 for a different query → empty (q mismatch)")

print("══ 8. stale session (>30 min) is not continued ══")
local old_t = (os_time and os_time() or 0) - 31 * 60 * 1000  -- os_time is ms in NoveLA
prefStore[STATE_KEY] = '{"q":"剑来","next":"' .. baseUrl .. 'search/%E5%89%91%E6%9D%A5?page\u003d2","t":' .. tostring(old_t) .. '}'
local st1 = getCatalogSearch(1, "剑来")
ok(#st1.items == 0 and st1.hasNext == false, "stale state → empty page (TTL respected)")

print("══ 9. fresh search overwrites state (query repeat works) ══")
prefStore[STATE_KEY] = '{"q":"old","next":"' .. baseUrl .. 'search/old?page\u003d99","t":0}'
local n1 = getCatalogSearch(0, "剑来")
ok(#n1.items == 2 and n1.hasNext == true, "fresh page 1 works", #n1.items)
ok(string.find(prefStore[STATE_KEY] or "", "?page", 1, true) ~= nil,
  "state overwritten with the new session")

print("══ 10. transient page-2 failure keeps the state (retry possible) ══")
routes[SEARCH1_P2] = resp(500, "server error")
local e1 = getCatalogSearch(1, "剑来")
ok(#e1.items == 0 and e1.hasNext == false, "failed fetch → honest empty page")
ok(string.find(prefStore[STATE_KEY] or "", "?page", 1, true) ~= nil,
  "state KEPT after a fetch failure (retry continues from page 2)")
routes[SEARCH1_P2] = resp(200, searchPage({{"333", "剑来A页二之一"}, {"444", "剑来A页二之二"}}, {kw="%E5%89%91%E6%9D%A5", n=3}))
local e2 = getCatalogSearch(1, "剑来")
ok(#e2.items == 2, "retry after failure loads page 2", #e2.items)

print("══ 11. item fields well-formed (real selectors) ══")
ok(string.find(tostring(e2.items[1].title), "剑来A页二之一", 1, true) ~= nil, "title parsed", tostring(e2.items[1].title))
ok(string.find(tostring(e2.items[1].url), "novel543.com/333/", 1, true) ~= nil, "url absolutized", tostring(e2.items[1].url))
ok(string.find(tostring(e2.items[1].cover or ""), "i2.novel543.com", 1, true) ~= nil, "cover present")

print(("RESULT: %d pass, %d fail"):format(passed, failed))
if failed > 0 then error("novel543 search pagination test FAILED") end
