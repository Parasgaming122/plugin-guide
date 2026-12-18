-- ═══════════════════════════════════════════════════════════════════════════
-- ZNotes source plugin for NoveLA
-- Version 1.0.0 (2026-12-04)
--
-- Site: https://znotes.org/ — community-written revision notes for
-- CAIE / Edexcel / IB / AQA / AP / CBSE / FBISE / WAEC / admissions tests
-- (152 subjects across 20 board+level programmes, live-census 2026-12-04).
--
-- WHAT'S IN v1.0.0 (everything live-verified 2026-12-04):
--   • Content comes from the site's own public read API at
--       https://api.znotes.org/v1
--     (subjects → modules → chapters → cards). The endpoint map and the
--     flag/behaviour notes were established by the ZNotes PDF Maker
--     browser extension (user-provided) and re-verified live:
--       GET /v1/subjects?board_slug=&level_slug=[&slug=]
--       GET /v1/modules?subject=<id>
--       GET /v1/chapters?module=<id>
--       GET /v1/cards?chapter=<id>
--     All endpoints are read-only, unauthenticated, and answered plain
--     JSON to okhttp/mobile UAs with no Origin header (the CORS 500 the
--     extension fights is a browser-only concern — native clients pass).
--     Transient 5xx under load: each API call retries twice with backoff,
--     exactly like the extension does.
--   • Catalog = the subject list of one programme (board + level), e.g.
--     "CAIE · IGCSE" (39 subjects). Subject lists are NOT paginated by the
--     API → the catalog is single-page BY DESIGN (same as fanqietc/oop):
--     one page, hasNext=false, ~1-39 items.
--   • ONE filter ("Programme") lists the 20 board+level combos that
--     actually have subjects today. Boards/levels with zero subjects
--     (uni-guide, skills) and wip/archived levels are excluded — verified
--     by a full 14-board / 38-level census on 2026-12-04. The board/level
--     slugs are embedded in every book URL:
--       https://znotes.org/<board>/<level>/<subject>/
--   • Search is CLIENT-SIDE across ALL 20 programmes (the API has no
--     search endpoint — /v1/search is 404): each programme's subject list
--     is fetched sequentially (80 ms apart, 30-min cache) and ranked
--     exact-name > code > name-starts-with > contains. Results paginate
--     20/page; the pager offset lives in a preference (JSON, raw-query
--     keyed, 30-min TTL) so "load more" survives plugin reloads — and
--     because the ranked list is deterministic, a recompute-after-reload
--     still slices fresh items only.
--   • Book detail: title "Physics (9702)", genres = board + level labels,
--     status "Community-maintained", description composed from REAL data
--     (section/topic counts, syllabus link, last content update), last
--     update from the subject's updatedAt. No site ratings → getBookRating
--     stays absent (SyntaxCheck 14/15, same as novel543/oop/bixiange).
--   • Covers: subjects ship SVG icons on images.znotes.org (relative
--     paths in list responses). Default routes them through wsrv.nl
--     (rasterizes SVG → PNG, verified) so the reader shows real artwork;
--     a settings switch serves the raw SVG instead.
--   • TOC = the site's structure: note modules (Theory, Practical, …,
--     theory first — video modules and wip/demo modules are excluded, per
--     the extension's flag rules) each contribute their chapters ordered
--     by sortKey. Chapter titles get a "<Module> · " prefix only when the
--     subject has more than one note module. Chapter URLs are the site's
--     real URLs:  /<board>/<level>/<subject>/<module>/<chapter>/
--   • Chapter text: the cards of a topic, sortKey-ordered and joined, are
--     Markdown — converted to reader-friendly plain text:
--       – headings → "◆ "/"▸ " lines, **bold**/*italic*/`code` stripped
--         to their text (the reader renders plain paragraphs)
--       – LaTeX math ($…$, $$…$$, \(…\)) → Unicode: \frac{a}{b} → (a)/(b),
--         \sqrt → √(…), greek letters, \times/±/≤/→/Σ/∫ …, ^{2} → ²,
--         _{n} → ₙ, \vec → combining arrow. Unknown commands stay
--         verbatim (honest, never mangled).
--       – images (diagrams!) → "[Figure] alt — url" text lines by default
--         (settings switch drops them) — the reader cannot render images,
--         but the diagrams ARE the content, so the URL stays reachable
--       – tables → "cell | cell" rows (separator rows dropped), lists →
--         "• " bullets, blockquotes → "» ", hr → "———"
--   • Card languages: cards carry content / content_arabic /
--     content_chinese (verified populated). A settings switch picks the
--     note language; a card missing the chosen translation falls back to
--     its English content per-card (never blank).
--   • All resolution is cached in memory (subjects/modules/chapters
--     30 min, cards 10 min), so opening chapters after the first costs
--     one /cards call; book detail getters share one subject fetch.
--   • Chrome Mobile UA preset (applies to plugin requests and image loads).
--
-- IMPORTANT — do NOT add `cf_options = { whitelist = true }`:
--   No Cloudflare challenge was observed on znotes.org or api.znotes.org
--   from datacenter IPs; whitelisting would disable the engine's WebView
--   recovery path should the site ever start challenging.
-- ═══════════════════════════════════════════════════════════════════════════

-- ── Metadata ────────────────────────────────────────────────────────────────
local VERSION = "1.0.0"
id       = "znotes"
name     = "ZNotes"
version  = "1.0.0"  -- literal: the extension manager's regex only parses quoted values
baseUrl  = "https://znotes.org/"
language = "en"
icon     = "https://images.znotes.org/board_icons/caie-logo.png"

-- ── Constants ────────────────────────────────────────────────────────────────
local API = "https://api.znotes.org/v1"
local SITE = "https://znotes.org"
local IMG_HOST = "https://images.znotes.org/"

-- Settings preference keys
local PREF_LANG  = "znotes_lang"    -- "en" (default) | "ar" | "zh"
local PREF_FIG   = "znotes_figures" -- "1" (default, keep figure links) | "0"
local PREF_COVER = "znotes_covers"  -- "proxy" (default, wsrv.nl raster) | "direct"
local PREF_SEARCH_STATE = "znotes_search_state" -- search pager offset (JSON)

-- TTLs (ms)
local TTL_LISTS  = 30 * 60 * 1000   -- subject lists per programme
local TTL_META   = 30 * 60 * 1000   -- subject detail, modules, chapters
local TTL_CARDS  = 10 * 60 * 1000   -- topic cards
local TTL_SEARCH = 30 * 60 * 1000   -- search pager state

local SEARCH_PAGE = 20              -- results per "load more" page
local SEARCH_CAP  = 50              -- honest cap on ranked matches

-- ── Programme table (board_slug + level_slug pairs that HAVE subjects) ──────
-- Full census 2026-12-04: 14 boards / 38 levels on /v1/boards; only these
-- 20 combos carry non-wip subjects today (uni-guide/skills = 0 subjects,
-- oxfordaqa/zimsec/personal-finance levels are wip → excluded).
-- Order follows the API's board sortKey (CAIE first …) — it is also the
-- search-fallback ordering.
local PROGRAMMES = {
  { board = "caie", level = "igcse",       blabel = "CAIE",         llabel = "IGCSE" },
  { board = "caie", level = "as-level",    blabel = "CAIE",         llabel = "AS Level" },
  { board = "caie", level = "a2-level",    blabel = "CAIE",         llabel = "A2 Level" },
  { board = "caie", level = "checkpoint",  blabel = "CAIE",         llabel = "Checkpoint" },
  { board = "caie", level = "o-level",     blabel = "CAIE",         llabel = "O Level" },
  { board = "edexcel", level = "international-a-level", blabel = "Edexcel", llabel = "IAL" },
  { board = "edexcel", level = "igcse",    blabel = "Edexcel",      llabel = "IGCSE" },
  { board = "edexcel", level = "gcse",     blabel = "Edexcel",      llabel = "GCSE" },
  { board = "ib", level = "middle-years-program", blabel = "IB",    llabel = "Middle Years Programme" },
  { board = "ib", level = "diploma-programme",    blabel = "IB",    llabel = "Diploma Programme" },
  { board = "aqa", level = "gcse",         blabel = "AQA",          llabel = "GCSE" },
  { board = "aqa", level = "a-level",      blabel = "AQA",          llabel = "A Level" },
  { board = "college-board", level = "ap", blabel = "College Board", llabel = "AP" },
  { board = "cbse", level = "class-x",     blabel = "CBSE",         llabel = "Class X" },
  { board = "fbise", level = "hssc-1",     blabel = "FBISE",        llabel = "HSSC-1" },
  { board = "waec", level = "wassce",      blabel = "WAEC",         llabel = "WASSCE" },
  { board = "university-admission-resources", level = "ecat",  blabel = "Admissions", llabel = "ECAT" },
  { board = "university-admission-resources", level = "ielts", blabel = "Admissions", llabel = "IELTS" },
  { board = "university-admission-resources", level = "oxford", blabel = "Admissions", llabel = "Oxford" },
  { board = "university-admission-resources", level = "sat",   blabel = "Admissions", llabel = "Digital SAT" }
}

local function programmeByValue(v)
  if type(v) ~= "string" then return nil end
  local b, l = string.match(v, "^(.-)|(.+)$")
  if not b then return nil end
  for _, p in ipairs(PROGRAMMES) do
    if p.board == b and p.level == l then return p end
  end
  return nil
end

-- ── Clock + caches (NoveLA's os_time returns MILLISECONDS — like bixiange) ──
local function nowMs()
  local ok, v = pcall(os_time)
  if ok and type(v) == "number" and v > 0 then
    if v < 100000000000 then v = v * 1000 end -- seconds → ms
    return v
  end
  return nil
end

local _cLists, _cSubj, _cMods, _cChaps, _cCards = {}, {}, {}, {}, {}

local function cacheGet(tbl, key, ttl)
  local e = tbl[key]
  local t = nowMs()
  if e and t and (t - e.t) < ttl then return e.data end
  return nil
end

local function cachePut(tbl, key, data)
  local t = nowMs()
  if t then tbl[key] = { t = t, data = data } end
  return data
end

-- ── HTTP (JSON API with the extension's 5xx retry discipline) ────────────────
-- Returns the parsed JSON (array or object) or nil. Retries twice with
-- backoff on transport errors, HTTP >= 500, and 200-with-unparseable-body.
local function apiGet(pathAndQuery)
  local url = API .. pathAndQuery
  local lastCode = "?"
  for attempt = 1, 3 do
    local okR, r = pcall(http_get, url, { headers = { ["Accept"] = "application/json" } })
    if okR and type(r) == "table" and r.success and type(r.body) == "string" and r.body ~= "" then
      local data = json_parse(r.body)
      if data ~= nil then return data end
      lastCode = tostring(r.code or 200) .. "/parse"
    elseif okR and type(r) == "table" then
      lastCode = tostring(r.code or -1)
    else
      lastCode = "transport"
    end
    if attempt < 3 then
      local okS, _ = pcall(sleep, 300 * attempt)
    end
  end
  pcall(log_error, "znotes: API call failed (" .. lastCode .. "): " .. url)
  return nil
end

-- ── Small string helpers ─────────────────────────────────────────────────────
local function lower(s) return string.lower(s or "") end

local function trim(s)
  if type(s) ~= "string" then return "" end
  local ok, v = pcall(string_trim, s)
  if ok and type(v) == "string" then return v end
  return string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")
end

-- Parse a znotes.org URL into its slug parts:
--   https://znotes.org/<board>/<level>/<subject>[/<module>/<chapter>][/]
local function parseZnotesUrl(raw)
  if type(raw) ~= "string" or raw == "" then return nil end
  local path = string.match(raw, "https?://[^/]+/(.+)")
  if not path then return nil end
  path = string.gsub(path, "/+$", "")
  local parts = {}
  for seg in string.gmatch(path, "[^/]+") do parts[#parts + 1] = seg end
  if #parts < 3 then return nil end
  return parts[1], parts[2], parts[3], parts[4], parts[5]
end

-- Subject icons are RELATIVE paths in API responses ("subject_icons_new/x.svg")
-- and absolute URLs in some payloads — normalize to images.znotes.org.
local function absIcon(u)
  if type(u) ~= "string" or u == "" then return "" end
  if string_starts_with(u, "http") then return u end
  return IMG_HOST .. string.gsub(u, "^/+", "")
end

-- ── Cover proxy ──────────────────────────────────────────────────────────────
-- Subject icons are SVG; the reader's image pipeline shows raster formats
-- reliably, so the default rasterizes through wsrv.nl (SVG → PNG verified).
local COVER_PROXY = "https://wsrv.nl/?url="

local function coverUrl(u)
  if type(u) ~= "string" or u == "" then return "" end
  local abs = absIcon(u)
  if get_preference(PREF_COVER) == "direct" then return abs end
  if not string_starts_with(abs, "http") then return abs end
  return COVER_PROXY .. url_encode(abs) .. "&w=450&we&output=jpg&q=80"
end

local function subjectTitle(s)
  if not s then return "" end
  if s.code and s.code ~= "" then return s.name .. " (" .. s.code .. ")" end
  return s.name or ""
end

local function showErr(title, msg)
  pcall(show_error, title, msg)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- LaTeX → readable Unicode
-- ═══════════════════════════════════════════════════════════════════════════
-- Notes are full of $…$ / $$…$$ math. The reader renders plain text, so the
-- conversion maps the commands that carry MEANING (fractions, roots, greek,
-- operators, super/subscripts) to their Unicode form and keeps anything it
-- does not know verbatim (never mangles, never drops content silently).
local SUP_MAP = {
  ["0"]="⁰",["1"]="¹",["2"]="²",["3"]="³",["4"]="⁴",["5"]="⁵",["6"]="⁶",["7"]="⁷",["8"]="⁸",["9"]="⁹",
  ["+"]="⁺",["-"]="⁻",["−"]="⁻",["="]="⁼",["("]="⁽",[")"]="⁾",
  n="ⁿ", i="ⁱ", s="ˢ", a="ᵃ", m="ᵐ", x="ˣ", t="ᵗ", h="ʰ", r="ʳ", l="ˡ", v="ᵛ",
  e="ᵉ", o="ᵒ", k="ᵏ", p="ᵖ", u="ᵘ", f="ᶠ", c="ᶜ", b="ᵇ", d="ᵈ", T="ᵀ"
}
local SUB_MAP = {
  ["0"]="₀",["1"]="₁",["2"]="₂",["3"]="₃",["4"]="₄",["5"]="₅",["6"]="₆",["7"]="₇",["8"]="₈",["9"]="₉",
  ["+"]="₊",["-"]="₋",["="]="₌",["("]="₍",[")"]="₎",
  a="ₐ", e="ₑ", h="ₕ", i="ᵢ", j="ⱼ", k="ₖ", l="ₗ", m="ₘ", n="ₙ", o="ₒ", p="ₚ",
  r="ᵣ", s="ₛ", t="ₜ", u="ᵤ", v="ᵥ", x="ₓ"
}
local GREEK = {
  alpha="α", beta="β", gamma="γ", delta="δ", epsilon="ε", varepsilon="ε",
  zeta="ζ", eta="η", theta="θ", vartheta="ϑ", iota="ι", kappa="κ", lambda="λ",
  mu="μ", nu="ν", xi="ξ", pi="π", rho="ρ", sigma="σ", varsigma="ς", tau="τ",
  upsilon="υ", phi="φ", varphi="φ", chi="χ", psi="ψ", omega="ω",
  Gamma="Γ", Delta="Δ", Theta="Θ", Lambda="Λ", Xi="Ξ", Pi="Π", Sigma="Σ",
  Upsilon="Υ", Phi="Φ", Psi="Ψ", Omega="Ω"
}
local SYMBOLS = {
  times="×", div="÷", pm="±", mp="∓", cdot="·", cdotp="·", circ="∘", bullet="•",
  approx="≈", neq="≠", ne="≠", leq="≤", le="≤", geq="≥", ge="≥", ll="≪", gg="≫",
  equiv="≡", sim="∼", simeq="≃", cong="≅", prop="∝", propto="∝", infty="∞",
  angle="∠", triangle="△", perp="⊥", parallel="∥", mid="∣",
  ["in"]="∈", notin="∉", ni="∋", subset="⊂", subseteq="⊆", supset="⊃",
  cup="∪", cap="∩", emptyset="∅", varnothing="∅", forall="∀", exists="∃",
  neg="¬", land="∧", wedge="∧", lor="∨", vee="∨", oplus="⊕", ominus="⊖",
  otimes="⊗", oslash="⊘", odot="⊙",
  rightarrow="→", to="→", leftarrow="←", gets="←", leftrightarrow="↔",
  Rightarrow="⇒", Leftarrow="⇐", Leftrightarrow="⇔", mapsto="↦",
  uparrow="↑", downarrow="↓", nearrow="↗", searrow="↘",
  ldots="…", dots="…", cdots="⋯", vdots="⋮", ddots="⋱", prime="′",
  sum="∑", prod="∏", coprod="∐", ["int"]="∫", iint="∬", oint="∮",
  partial="∂", nabla="∇", degree="°", textdegree="°",
  lfloor="⌊", rfloor="⌋", lceil="⌈", rceil="⌉", langle="⟨", rangle="⟩",
  aleph="ℵ", hbar="ℏ", ell="ℓ", wp="℘", surd="√", top="⊤",
  vdash="⊢", models="⊨", because="∵", therefore="∴"
}

-- Binary operators get symmetric spacing ("a \times b" → "a × b");
-- prefix symbols and greek letters attach to their operand ("\Delta s" → "Δs");
-- function names render as text ("\cos \theta" → "cos θ").
local BINARY_OPS = {
  times=true, div=true, pm=true, mp=true, cdot=true, ast=true, star=true,
  approx=true, neq=true, ne=true, leq=true, le=true, geq=true, ge=true,
  ll=true, gg=true, equiv=true, sim=true, simeq=true, cong=true,
  prop=true, propto=true, mid=true,
  rightarrow=true, to=true, leftarrow=true, gets=true, leftrightarrow=true,
  Rightarrow=true, Leftarrow=true, Leftrightarrow=true, mapsto=true,
  uparrow=true, downarrow=true, land=true, wedge=true, lor=true, vee=true,
  oplus=true, ominus=true, otimes=true, oslash=true, odot=true
}
local FUNC_NAMES = {
  sin=true, cos=true, tan=true, csc=true, sec=true, cot=true,
  asin=true, acos=true, atan=true, sinh=true, cosh=true, tanh=true,
  log=true, ln=true, exp=true, det=true, dim=true, gcd=true, max=true, min=true
}

-- s:sub(i,i) == "{" → byte index of the matching "}" (nil if unbalanced).
-- Byte scanning is UTF-8-safe: no multibyte char contains "{" or "\\" bytes.
local function findBrace(s, i)
  local depth, j, n = 0, i, #s
  while j <= n do
    local c = s:sub(j, j)
    if c == "\\" then
      j = j + 2
    elseif c == "{" then
      depth = depth + 1
      j = j + 1
    elseif c == "}" then
      depth = depth - 1
      if depth == 0 then return j end
      j = j + 1
    else
      j = j + 1
    end
  end
  return nil
end

-- Map every BYTE of content through map; nil when anything is unmappable
-- (multi-byte chars always are → caller falls back to the readable "^(...)").
local function mapScript(content, map)
  local out = {}
  for i = 1, #content do
    local m = map[content:sub(i, i)]
    if not m then return nil end
    out[#out + 1] = m
  end
  return table.concat(out)
end

local function convertLatex(s)
  if type(s) ~= "string" or s == "" then return s or "" end
  local out = {}
  local i, n = 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if c == "\\" then
      local nxt = s:sub(i + 1, i + 1)
      if nxt == "\\" then
        out[#out + 1] = " "                       -- \\ line break in math
        i = i + 2
      elseif nxt ~= "" and nxt:match("%a") then
        local j = i + 1
        while j <= n and s:sub(j, j):match("%a") do j = j + 1 end
        local cmd = s:sub(i + 1, j - 1)
        i = j
        if cmd == "frac" or cmd == "dfrac" or cmd == "tfrac" or cmd == "cfrac" then
          local a1 = (s:sub(i, i) == "{") and findBrace(s, i) or nil
          if a1 then
            local A = s:sub(i + 1, a1 - 1)
            local i2 = a1 + 1
            while i2 <= n and s:sub(i2, i2):match("%s") do i2 = i2 + 1 end
            if s:sub(i2, i2) == "{" then
              local a2 = findBrace(s, i2)
              if a2 then
                out[#out + 1] = "(" .. convertLatex(A) .. ")/(" .. convertLatex(s:sub(i2 + 1, a2 - 1)) .. ")"
                i = a2 + 1
              else
                out[#out + 1] = "(" .. convertLatex(A) .. ")/"
              end
            else
              out[#out + 1] = "(" .. convertLatex(A) .. ")/"
            end
          else
            out[#out + 1] = "\\" .. cmd
          end
        elseif cmd == "sqrt" then
          local idx = ""
          if s:sub(i, i) == "[" then
            local close = string.find(s, "]", i + 1, true)
            if close then idx = s:sub(i + 1, close - 1); i = close + 1 end
          end
          local a1 = (s:sub(i, i) == "{") and findBrace(s, i) or nil
          if a1 then
            local X = convertLatex(s:sub(i + 1, a1 - 1))
            if idx ~= "" then
              out[#out + 1] = "√[" .. convertLatex(idx) .. "](" .. X .. ")"
            else
              out[#out + 1] = "√(" .. X .. ")"
            end
            i = a1 + 1
          else
            out[#out + 1] = "\\" .. cmd
          end
        elseif cmd == "vec" or cmd == "hat" or cmd == "bar" or cmd == "overline"
            or cmd == "widehat" or cmd == "widetilde" or cmd == "underline" then
          local mark = (cmd == "vec" and "⃗") or ((cmd == "hat" or cmd == "widehat") and "̂") or "̄"
          local a1 = (s:sub(i, i) == "{") and findBrace(s, i) or nil
          if a1 then
            out[#out + 1] = convertLatex(s:sub(i + 1, a1 - 1)) .. mark
            i = a1 + 1
          else
            local j2 = i
            while j2 <= n and s:sub(j2, j2):match("%a") do j2 = j2 + 1 end
            if j2 > i then
              out[#out + 1] = s:sub(i, j2 - 1) .. mark
              i = j2
            else
              out[#out + 1] = "\\" .. cmd
            end
          end
        elseif cmd == "text" or cmd == "mathrm" or cmd == "mathbf" or cmd == "mathit"
            or cmd == "mathsf" or cmd == "mbox" or cmd == "operatorname" or cmd == "textrm" then
          local a1 = (s:sub(i, i) == "{") and findBrace(s, i) or nil
          if a1 then
            out[#out + 1] = convertLatex(s:sub(i + 1, a1 - 1))
            i = a1 + 1
          else
            out[#out + 1] = "\\" .. cmd
          end
        elseif cmd == "mathbb" then
          local a1 = (s:sub(i, i) == "{") and findBrace(s, i) or nil
          if a1 then
            local X = s:sub(i + 1, a1 - 1)
            local BB = { R = "ℝ", N = "ℕ", Z = "ℤ", Q = "ℚ", C = "ℂ" }
            if #X == 1 and BB[X] then out[#out + 1] = BB[X]
            else out[#out + 1] = convertLatex(X) end
            i = a1 + 1
          else
            out[#out + 1] = "\\" .. cmd
          end
        elseif cmd == "left" or cmd == "right" then
          local d = s:sub(i, i)                    -- keep the delimiter, drop
          if d == "." then i = i + 1               -- the invisible "." form
          else out[#out + 1] = d; i = i + 1 end
        elseif FUNC_NAMES[cmd] then
          out[#out + 1] = cmd                      -- sin/cos/tan/… keep as text
        elseif GREEK[cmd] then
          out[#out + 1] = GREEK[cmd]
          if s:sub(i, i) == " " then
            -- "\Delta s" → "Δs", but "\theta = 15.0" keeps "θ = 15.0":
            -- only absorb the separator space when an operand follows
            local nx = s:sub(i + 1, i + 1)
            if nx ~= "" and nx:match("[%a%d]") then i = i + 1 end
          end
        elseif BINARY_OPS[cmd] then
          local last = out[#out] or ""
          local lastc = last:sub(#last)
          if last ~= "" and lastc ~= " " and lastc ~= "(" then out[#out + 1] = " " end
          out[#out + 1] = SYMBOLS[cmd]             -- spaces around operators:
          -- the source's own "a \times b" spacing is kept as-is
        elseif SYMBOLS[cmd] then
          out[#out + 1] = SYMBOLS[cmd]
          if s:sub(i, i) == " " then
            local nx = s:sub(i + 1, i + 1)
            if nx ~= "" and nx:match("[%a%d]") then i = i + 1 end
          end
        else
          out[#out + 1] = "\\" .. cmd              -- unknown: verbatim, honest
        end
      else
        -- escaped punctuation: \{ \} \& \% \$ \# \_ → literal; \, \; \! \  → space
        if nxt ~= "" and nxt:match("[{}%$&%%#_]") then
          out[#out + 1] = nxt
          i = i + 2
        elseif nxt ~= "" and nxt:match("[,;:!%s]") then
          out[#out + 1] = " "
          i = i + 2
        else
          out[#out + 1] = "\\"
          i = i + 1
        end
      end
    elseif c == "^" then
      local nxt = s:sub(i + 1, i + 1)
      if nxt == "{" then
        local a1 = findBrace(s, i + 1)
        if a1 then
          local content = s:sub(i + 2, a1 - 1)
          local mapped = mapScript(content, SUP_MAP)
          if mapped then out[#out + 1] = mapped
          else out[#out + 1] = "^(" .. convertLatex(content) .. ")" end
          i = a1 + 1
        else
          out[#out + 1] = "^"
          i = i + 1
        end
      elseif nxt == "\\" then
        local j = i + 2
        while j <= n and s:sub(j, j):match("%a") do j = j + 1 end
        local cmd = s:sub(i + 2, j - 1)
        if cmd == "circ" or cmd == "degree" then out[#out + 1] = "°"
        elseif cmd == "prime" then out[#out + 1] = "′"
        elseif cmd == "th" then out[#out + 1] = "ᵗʰ"
        elseif cmd == "st" then out[#out + 1] = "ˢᵗ"
        elseif cmd == "nd" then out[#out + 1] = "ⁿᵈ"
        elseif cmd == "rd" then out[#out + 1] = "ʳᵈ"
        else out[#out + 1] = "^" .. (GREEK[cmd] or SYMBOLS[cmd] or ("\\" .. cmd)) end
        i = j
      elseif nxt ~= "" and SUP_MAP[nxt] then
        out[#out + 1] = SUP_MAP[nxt]
        i = i + 2
      else
        out[#out + 1] = "^"
        i = i + 1
      end
    elseif c == "_" then
      local nxt = s:sub(i + 1, i + 1)
      if nxt == "{" then
        local a1 = findBrace(s, i + 1)
        if a1 then
          local content = s:sub(i + 2, a1 - 1)
          local mapped = mapScript(content, SUB_MAP)
          if mapped then out[#out + 1] = mapped
          else out[#out + 1] = "_(" .. convertLatex(content) .. ")" end
          i = a1 + 1
        else
          out[#out + 1] = "_"
          i = i + 1
        end
      elseif nxt ~= "" and SUB_MAP[nxt] then
        out[#out + 1] = SUB_MAP[nxt]
        i = i + 2
      else
        out[#out + 1] = "_"
        i = i + 1
      end
    else
      out[#out + 1] = c
      i = i + 1
    end
  end
  return table.concat(out)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Markdown → reader-friendly plain text
-- ═══════════════════════════════════════════════════════════════════════════
-- Reader convention (every plugin in this suite): paragraphs joined "\n\n",
-- soft line breaks "\n". Images become "[Figure] alt — url" text lines (the
-- reader cannot render images, but znotes diagrams ARE the content — the
-- URL stays reachable; a settings switch drops them entirely).

-- Math-span payload normalization: the znotes editor stores doubled
-- backslash escapes ("\\(mg\\)", "\\theta") and escaped braces
-- ("\\text\\{ m\\}"), and appends "\\" linebreaks inside math
-- ("$$N \\cos\\theta\\$$"). Collapse the doubles, unescape the braces,
-- drop the trailing linebreak backslashes, then convert.
-- NOTE: Lua patterns escape with %, not \ — a literal backslash byte in a
-- pattern matches itself, so the 2-char pattern "\\\\" (source) matches a
-- DOUBLED backslash, "\\{" matches an escaped brace, etc.
local function latexContent(s)
  s = string.gsub(s or "", "\\\\", "\\")
  s = string.gsub(s, "\\{", "{")
  s = string.gsub(s, "\\}", "}")
  -- the editor escapes carets too ("\^\circ" means ^\circ = °): unescape so
  -- the ^-branch below sees the superscript marker and maps \circ → °
  s = string.gsub(s, "\\^", "^")
  s = string.gsub(s, "[\\]+$", "")
  return convertLatex(s)
end

local function htmlUnescape(s)
  s = string.gsub(s or "", "&nbsp;", " ")
  s = string.gsub(s, "&amp;", "&")
  s = string.gsub(s, "&lt;", "<")
  s = string.gsub(s, "&gt;", ">")
  s = string.gsub(s, "&quot;", '"')
  s = string.gsub(s, "&#39;", "'")
  s = string.gsub(s, "&apos;", "'")
  return s
end

local function stripEmphasis(s)
  s = string.gsub(s, "%*%*(.-)%*%*", "%1")   -- **bold**
  s = string.gsub(s, "%*([^%*]+)%*", "%1")   -- *italic*
  s = string.gsub(s, "`([^`]+)`", "%1")      -- `code`
  s = string.gsub(s, "%*+", "")              -- stray markers
  return s
end

local function inlineConvert(s, showFigures)
  if type(s) ~= "string" or s == "" then return "" end
  -- math FIRST (so emphasis/link regexes never touch $…$ payloads).
  -- latexContent() normalizes the editor's doubled backslash escapes
  -- ("\\(mg\\)", "\\theta", "$$N \\cos\\theta\\$$") before converting.
  s = string.gsub(s, "%$%$([^%$\n]-)%$%$", function(m) return trim(latexContent(m)) end)
  s = string.gsub(s, "\\+%((.-)\\+%)", function(m) return latexContent(m) end)
  s = string.gsub(s, "\\+%[(.-)\\+%]", function(m) return latexContent(m) end)
  s = string.gsub(s, "%$(%S[^%$\n]-)%$", function(m) return trim(latexContent(m)) end)
  -- images: ![alt](url =WxH) — the trailing " =WxH" is the editor's size hint
  s = string.gsub(s, "!%[([^%]]*)%]%(([^%)]+)%)", function(alt, target)
    if not showFigures then return "" end
    local url = string.match(target, "^(%S+)") or target
    alt = trim(stripEmphasis(alt))
    if alt ~= "" then return "[Figure] " .. alt .. " — " .. url end
    return "[Figure] " .. url
  end)
  -- links: [text](url) — external URLs kept readable, anchors text-only
  s = string.gsub(s, "%[([^%]]*)%]%(([^%)]+)%)", function(text, target)
    text = stripEmphasis(text)
    if string_starts_with(target, "http") and target ~= text then
      return text .. " (" .. target .. ")"
    end
    return text
  end)
  s = stripEmphasis(s)
  s = htmlUnescape(s)
  return s
end

function mdToText(md, showFigures)
  if type(md) ~= "string" or md == "" then return "" end
  md = string.gsub(md, "\r\n", "\n")
  md = string.gsub(md, "\r", "\n")

  local blocks, para, items = {}, {}, nil
  local function flushPara()
    if #para > 0 then
      local t = trim(inlineConvert(table.concat(para, " "), showFigures))
      if t ~= "" then blocks[#blocks + 1] = t end
      para = {}
    end
  end
  local function flushList()
    if items and #items > 0 then
      blocks[#blocks + 1] = table.concat(items, "\n")
      items = nil
    end
  end
  local function emit(t)
    if t and t ~= "" then blocks[#blocks + 1] = t end
  end

  local lines = {}
  for l in string.gmatch(md .. "\n", "(.-)\n") do lines[#lines + 1] = l end

  -- math-aware cell splitter: "|" inside $…$ (|x| absolute values) stays
  local function rowCells(r)
    r = string.gsub(r, "^%|", "")
    r = string.gsub(r, "%|$", "")
    local cells, cur, inMath = {}, {}, false
    local i2, n2 = 1, #r
    while i2 <= n2 do
      local c = r:sub(i2, i2)
      if c == "\\" then
        cur[#cur + 1] = c .. (r:sub(i2 + 1, i2 + 1) or "")
        i2 = i2 + 2
      elseif c == "$" then
        inMath = not inMath
        cur[#cur + 1] = c
        i2 = i2 + 1
      elseif c == "|" and not inMath then
        cells[#cells + 1] = trim(table.concat(cur))
        cur = {}
        i2 = i2 + 1
      else
        cur[#cur + 1] = c
        i2 = i2 + 1
      end
    end
    cells[#cells + 1] = trim(table.concat(cur))
    local out2 = {}
    for _, cc in ipairs(cells) do
      if cc ~= "" then out2[#out2 + 1] = trim(inlineConvert(cc, showFigures)) end
    end
    return out2
  end

  local i, n = 1, #lines
  while i <= n do
    local t = trim(lines[i])
    i = i + 1

    if t == "" then
      flushPara(); flushList()

    elseif string.match(t, "^```") then
      flushPara(); flushList()
      local buf = {}
      while i <= n do
        local cl = trim(lines[i]); i = i + 1
        if string.match(cl, "^```") then break end
        buf[#buf + 1] = cl
      end
      if #buf > 0 then emit(table.concat(buf, "\n")) end

    elseif string.match(t, "^%$%$") then
      flushPara(); flushList()
      local single = string.match(t, "^%$%$(.+)%$%$$")
      if single then
        emit(trim(latexContent(single)))
      else
        local buf = {}
        local rest = string.match(t, "^%$%$(.+)$")
        if rest and trim(rest) ~= "" then buf[#buf + 1] = trim(rest) end
        while i <= n do
          local ml = trim(lines[i]); i = i + 1
          local before = string.match(ml, "^(.-)%$%$")
          if before ~= nil and ml ~= "" then
            if trim(before) ~= "" then buf[#buf + 1] = trim(before) end
            break
          elseif ml ~= "" then
            buf[#buf + 1] = ml
          end
        end
        emit(trim(latexContent(table.concat(buf, " "))))
      end

    elseif string.match(t, "^(#+)%s+(.+)$") then
      flushPara(); flushList()
      local hashes, text = string.match(t, "^(#+)%s+(.+)$")
      text = trim(stripEmphasis(inlineConvert(text, showFigures)))
      if text ~= "" then
        if #hashes <= 2 then emit("◆ " .. text)
        else emit("▸ " .. text) end
      end

    elseif string.match(t, "^%|.*|%s*$") then
      flushPara(); flushList()
      local allRows = { t }
      while i <= n do
        local rl = trim(lines[i])
        if string.match(rl, "^%|.*|%s*$") then
          allRows[#allRows + 1] = rl
          i = i + 1
        else break end
      end
      local outLines = {}
      for _, r in ipairs(allRows) do
        local isSep = string.find(r, "-", 1, true) ~= nil
            and string.match(r, "^%s*|?[%s:%-|]*|?%s*$") ~= nil
        if not isSep then
          local cells = rowCells(r)
          if #cells > 0 then outLines[#outLines + 1] = table.concat(cells, "  |  ") end
        end
      end
      if #outLines > 0 then emit(table.concat(outLines, "\n")) end

    elseif string.match(t, "^>%s?") then
      flushPara(); flushList()
      local q = string.gsub(t, "^>%s?", "")
      emit("» " .. inlineConvert(q, showFigures))

    elseif string.match(t, "^%-%-%-+%s*$") or string.match(t, "^%*%*%*+%s*$") then
      flushPara(); flushList()
      emit("———")

    elseif string.match(t, "^%-%s+") or string.match(t, "^%*%s[^%*]") or string.match(t, "^%d+[.)]%s+") then
      flushPara()
      items = items or {}
      local indent = string.match(lines[i - 1], "^(%s*)") or ""
      local pad = string.rep("  ", math.min(math.floor(#indent / 2), 2))
      local num, body = string.match(t, "^(%d+)[.)]%s+(.+)$")
      if num then
        items[#items + 1] = pad .. inlineConvert(num .. ". " .. body, showFigures)
      else
        local b = string.match(t, "^[%-%*]%s+(.+)$")
        if b then items[#items + 1] = pad .. "• " .. inlineConvert(b, showFigures) end
      end

    else
      flushList()
      if string.match(t, "[\\]+$") then
        -- markdown forced line break: trailing backslash → paragraph break
        para[#para + 1] = string.gsub(t, "[\\]+$", "")
        flushPara()
      else
        para[#para + 1] = t
      end
    end
  end

  flushPara(); flushList()
  return table.concat(blocks, "\n\n")
end
-- mdToText stays a GLOBAL on purpose: the offline test suite unit-drives it
-- against captured card markdown. It is not part of the engine surface.

-- ═══════════════════════════════════════════════════════════════════════════
-- Data access (API-first, all responses cached in memory)
-- ═══════════════════════════════════════════════════════════════════════════

local function subjectsOfProgramme(p)
  local key = p.board .. "|" .. p.level
  local hit = cacheGet(_cLists, key, TTL_LISTS)
  if hit then return hit end
  local data = apiGet("/subjects?board_slug=" .. url_encode(p.board) .. "&level_slug=" .. url_encode(p.level))
  if type(data) ~= "table" then return nil end
  local out = {}
  for _, s in ipairs(data) do
    if type(s) == "table" and not s.deleted and not s.archived and not s.wip then
      out[#out + 1] = s
    end
  end
  return cachePut(_cLists, key, out)
end

local function resolveSubject(board, level, slug)
  local key = board .. "|" .. level .. "|" .. slug
  local hit = cacheGet(_cSubj, key, TTL_META)
  if hit then return hit end
  local data = apiGet("/subjects?board_slug=" .. url_encode(board)
    .. "&level_slug=" .. url_encode(level) .. "&slug=" .. url_encode(slug))
  if type(data) ~= "table" then return nil end
  for _, s in ipairs(data) do
    if type(s) == "table" and s._id and not s.deleted and not s.archived then
      return cachePut(_cSubj, key, s)
    end
  end
  return nil
end

local function noteModules(subjectId)
  local hit = cacheGet(_cMods, subjectId, TTL_META)
  if hit then return hit end
  local data = apiGet("/modules?subject=" .. url_encode(tostring(subjectId)))
  if type(data) ~= "table" then return nil end
  local out = {}
  for _, m in ipairs(data) do
    if type(m) == "table" and m.moduleType == "note" and not m.wip
        and not m.archived and not m.deleted then
      out[#out + 1] = m
    end
  end
  -- reading order: Theory first, then the rest in API order (extension rule)
  local theory, rest = {}, {}
  for _, m in ipairs(out) do
    if m.slug == "theory" then theory[#theory + 1] = m else rest[#rest + 1] = m end
  end
  local ordered = {}
  for _, m in ipairs(theory) do ordered[#ordered + 1] = m end
  for _, m in ipairs(rest) do ordered[#ordered + 1] = m end
  return cachePut(_cMods, subjectId, ordered)
end

local function chaptersOf(moduleId)
  local hit = cacheGet(_cChaps, moduleId, TTL_META)
  if hit then return hit end
  local data = apiGet("/chapters?module=" .. url_encode(tostring(moduleId)))
  if type(data) ~= "table" then return nil end
  local out = {}
  for _, c in ipairs(data) do
    if type(c) == "table" and not c.deleted then out[#out + 1] = c end
  end
  table.sort(out, function(a, b) return (tonumber(a.sortKey) or 0) < (tonumber(b.sortKey) or 0) end)
  return cachePut(_cChaps, moduleId, out)
end

local function cardsOf(chapterId)
  local hit = cacheGet(_cCards, chapterId, TTL_CARDS)
  if hit then return hit end
  local data = apiGet("/cards?chapter=" .. url_encode(tostring(chapterId)))
  if type(data) ~= "table" then return nil end
  local out = {}
  for _, c in ipairs(data) do
    if type(c) == "table" and not c.deleted and type(c.content) == "string" and trim(c.content) ~= "" then
      out[#out + 1] = c
    end
  end
  table.sort(out, function(a, b) return (tonumber(a.sortKey) or 0) < (tonumber(b.sortKey) or 0) end)
  return cachePut(_cCards, chapterId, out)
end

-- Card languages: content / content_arabic / content_chinese (verified
-- populated). A card missing the chosen translation falls back to its
-- English content per-card — never blank.
local function noteLang()
  local l = get_preference(PREF_LANG)
  if l == "ar" or l == "zh" then return l end
  return "en"
end

local function cardContent(c)
  local lang = noteLang()
  if lang ~= "en" then
    local f = (lang == "ar") and c.content_arabic or c.content_chinese
    if type(f) == "string" and trim(f) ~= "" then return f end
  end
  return c.content
end

local function figuresOn()
  return get_preference(PREF_FIG) ~= "0"
end

local function topicMarkdown(chapterId)
  local cards = cardsOf(chapterId)
  if not cards then return nil end
  local parts = {}
  for _, c in ipairs(cards) do
    local body = cardContent(c)
    if type(body) == "string" and trim(body) ~= "" then
      parts[#parts + 1] = trim(body)
    end
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "\n\n")
end

local function chapterUrlFor(p, subjectSlug, moduleSlug, chapterSlug)
  return SITE .. "/" .. p.board .. "/" .. p.level .. "/" .. subjectSlug
      .. "/" .. moduleSlug .. "/" .. chapterSlug .. "/"
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Catalog + filters
-- ═══════════════════════════════════════════════════════════════════════════

local DEFAULT_PROGRAMME = "caie|igcse"

local function programmeFromFilters(filters)
  local p = programmeByValue(filters and filters.programme)
  if p then return p end
  return programmeByValue(DEFAULT_PROGRAMME)
end

local function programmePage(p, index)
  -- Subject lists are NOT paginated by the API → single page BY DESIGN
  -- (same as fanqietc/oop). index > 0 is always an honest empty page.
  if index > 0 then return { items = {}, hasNext = false } end
  local subs = subjectsOfProgramme(p)
  if not subs then
    showErr("ZNotes unreachable",
      "Could not load the subject list from api.znotes.org. Check your connection and retry.")
    return { items = {}, hasNext = false }
  end
  local items = {}
  for _, s in ipairs(subs) do
    if type(s.slug) == "string" and s.slug ~= "" then
      items[#items + 1] = {
        title = subjectTitle(s),
        url   = SITE .. "/" .. p.board .. "/" .. p.level .. "/" .. s.slug .. "/",
        cover = coverUrl(s.icon)
      }
    end
  end
  return { items = items, hasNext = false }
end

function getCatalogList(index)
  return programmePage(programmeByValue(DEFAULT_PROGRAMME), index)
end

function getCatalogFiltered(index, filters)
  return programmePage(programmeFromFilters(filters), index)
end

function getFilterList()
  local options = {}
  for _, p in ipairs(PROGRAMMES) do
    options[#options + 1] = {
      value = p.board .. "|" .. p.level,
      label = p.blabel .. " · " .. p.llabel
    }
  end
  return {
    { type = "select", key = "programme", label = "Programme (board · level)", options = options }
  }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Search (client-side across ALL programmes)
-- ═══════════════════════════════════════════════════════════════════════════
-- /v1/search is 404 (verified 2026-12-04) and the site itself only filters
-- one level's subject list. The plugin ranks every subject of every
-- programme instead: sequential fetches (80 ms apart when not cached, 30-min
-- cache), ranked exact-name > code > starts-with > contains > slug. Results
-- page 20 at a time; the pager offset lives in a preference keyed by the RAW
-- query (fanqienovel 1.0.6 lesson) with a 30-min TTL. The ranked list is
-- deterministic, so a recompute after a plugin reload still serves only
-- fresh urls to "load more".

local function searchRank(s, q)
  local name, code, slug = lower(s.name), lower(s.code), lower(s.slug)
  if name ~= "" and name == q then return 0 end
  if code ~= "" and code == q then return 1 end
  if name ~= "" and string.sub(name, 1, #q) == q then return 2 end
  if string.find(name, q, 1, true) then return 3 end
  if code ~= "" and string.find(code, q, 1, true) then return 4 end
  if string.find(slug, q, 1, true) then return 5 end
  return nil
end

local function searchAllSubjects(q)
  local matches = {}
  for pi, p in ipairs(PROGRAMMES) do
    local key = p.board .. "|" .. p.level
    local wasCached = cacheGet(_cLists, key, TTL_LISTS) ~= nil
    local subs = subjectsOfProgramme(p)
    if subs then
      for _, s in ipairs(subs) do
        local rank = searchRank(s, q)
        if rank then
          matches[#matches + 1] = { s = s, p = p, pi = pi, rank = rank,
                                    sk = tonumber(s.sortKey) or 0 }
        end
      end
    end
    if not wasCached then pcall(sleep, 80) end -- politeness between fetches
  end
  table.sort(matches, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.pi ~= b.pi then return a.pi < b.pi end
    if a.sk ~= b.sk then return a.sk < b.sk end
    return lower(subjectTitle(a.s)) < lower(subjectTitle(b.s))
  end)
  if #matches > SEARCH_CAP then
    local capped = {}
    for i = 1, SEARCH_CAP do capped[i] = matches[i] end
    matches = capped
  end
  return matches
end

local function sliceMatches(matches, offset, st)
  local items = {}
  local i = offset + 1
  local served = 0
  while i <= #matches and served < SEARCH_PAGE do
    local m = matches[i]
    local s = m.s
    if type(s.slug) == "string" and s.slug ~= "" then
      items[#items + 1] = {
        title = subjectTitle(s),
        url   = SITE .. "/" .. m.p.board .. "/" .. m.p.level .. "/" .. s.slug .. "/",
        cover = coverUrl(s.icon)
      }
      served = served + 1
    end
    i = i + 1
  end
  st.next = i - 1
  return items, (i <= #matches)
end

local function readSearchState()
  local raw = get_preference(PREF_SEARCH_STATE)
  if type(raw) == "string" and raw ~= "" then
    local st = json_parse(raw)
    if type(st) == "table" and type(st.q) == "string"
        and type(st.next) == "number" and type(st.t) == "number" then
      return st
    end
  end
  return nil
end

local function writeSearchState(st)
  pcall(set_preference, PREF_SEARCH_STATE, json_stringify(st) or "")
end

function getCatalogSearch(index, query)
  local q = lower(trim(query or ""))
  if q == "" then return { items = {}, hasNext = false } end

  if index == 0 then
    local matches = searchAllSubjects(q)
    local st = { q = query, next = 0, t = nowMs() or 0 }
    local page, hasNext = sliceMatches(matches, 0, st)
    writeSearchState(st)
    return { items = page, hasNext = hasNext }
  end

  local st = readSearchState()
  if not (st and st.q == query) then
    return { items = {}, hasNext = false }      -- foreign query: clean end
  end
  local now = nowMs()
  if not now or (now - (st.t or 0)) > TTL_SEARCH then
    return { items = {}, hasNext = false }      -- expired session: clean end
  end
  local matches = searchAllSubjects(q)          -- lists cached → fast
  local page, hasNext = sliceMatches(matches, st.next, st)
  writeSearchState(st)
  return { items = page, hasNext = hasNext }
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Book detail (a subject = a "book")
-- ═══════════════════════════════════════════════════════════════════════════

local function subjectFromBookUrl(bookUrl)
  local board, level, slug = parseZnotesUrl(bookUrl)
  if not (board and level and slug) then return nil end
  return board, level, slug, resolveSubject(board, level, slug)
end

local function updatedDate(s)
  return string.match(tostring((s and s.updatedAt) or ""), "^(%d%d%d%d%-%d%d%-%d%d)")
end

function getBookTitle(bookUrl)
  local _, _, _, s = subjectFromBookUrl(bookUrl)
  if s then return subjectTitle(s) end
  return nil
end

function getBookCoverImageUrl(bookUrl)
  local _, _, _, s = subjectFromBookUrl(bookUrl)
  if s then return coverUrl(s.icon) end
  return nil
end

function getBookDescription(bookUrl)
  local board, level, _, s = subjectFromBookUrl(bookUrl)
  if not (board and s) then return nil end
  local p = programmeByValue(board .. "|" .. level)
  local sections, topics = 0, 0
  local mods = noteModules(s._id)
  if mods then
    sections = #mods
    for _, m in ipairs(mods) do
      local cs = chaptersOf(m._id)
      if cs then topics = topics + #cs end
    end
  end
  local bits = {}
  if p then bits[#bits + 1] = p.blabel .. " · " .. p.llabel end
  bits[#bits + 1] = "revision notes for " .. subjectTitle(s)
      .. ", written and reviewed by the ZNotes community (znotes.org)"
  if sections > 0 then
    bits[#bits + 1] = sections .. " section" .. (sections == 1 and "" or "s")
        .. " · " .. topics .. " topic" .. (topics == 1 and "" or "s")
  end
  if type(s.syllabusLink) == "string" and s.syllabusLink ~= "" then
    bits[#bits + 1] = "official syllabus: " .. s.syllabusLink
  end
  local upd = updatedDate(s)
  if upd then bits[#bits + 1] = "content updated " .. upd end
  return table.concat(bits, " — ")
end

function getBookGenres(bookUrl)
  local board, level = parseZnotesUrl(bookUrl)
  local p = programmeByValue(board .. "|" .. level)
  if p then return { p.blabel, p.llabel } end
  if board and level then return { board, level } end
  return nil
end

function getBookStatus(bookUrl)
  local _, _, _, s = subjectFromBookUrl(bookUrl)
  if s then return "Community-maintained" end
  return nil
end

function getBookLastUpdate(bookUrl)
  local _, _, _, s = subjectFromBookUrl(bookUrl)
  if s then return updatedDate(s) end
  return nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Chapter list + hash
-- ═══════════════════════════════════════════════════════════════════════════

function getChapterList(bookUrl)
  local board, level, slug, s = subjectFromBookUrl(bookUrl)
  if not (board and s) then return {} end
  local mods = noteModules(s._id)
  if not mods then return {} end
  local multi = #mods > 1
  local chapters = {}
  for _, m in ipairs(mods) do
    local cs = chaptersOf(m._id)
    if cs then
      for _, c in ipairs(cs) do
        if type(c.slug) == "string" and c.slug ~= "" then
          local title = trim(c.name or c.slug)
          if multi and m.name then title = m.name .. " · " .. title end
          chapters[#chapters + 1] = {
            title = title,
            url   = chapterUrlFor({ board = board, level = level }, slug, m.slug, c.slug)
          }
        end
      end
    end
  end
  return chapters
end

-- Last content update + topic count + last topic path — catches new topics,
-- new sections and whole-course replacements.
function getChapterListHash(bookUrl)
  local board, level, slug, s = subjectFromBookUrl(bookUrl)
  if not (board and s) then return nil end
  local mods = noteModules(s._id)
  if not mods then return nil end
  local count, last = 0, ""
  for _, m in ipairs(mods) do
    local cs = chaptersOf(m._id)
    if cs then
      count = count + #cs
      if cs[#cs] and cs[#cs].slug then last = m.slug .. "/" .. cs[#cs].slug end
    end
  end
  return tostring(s.updatedAt or "") .. "|" .. count .. "|" .. last
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Chapter text
-- ═══════════════════════════════════════════════════════════════════════════
-- The engine downloads the chapter URL page itself and passes its HTML; the
-- plugin resolves the topic through the API instead (ids cached in memory),
-- so a chapter open costs one /cards call after the first.

function getChapterText(html, url)
  local board, level, slug, modSlug, chSlug = parseZnotesUrl(url)
  if not (board and level and slug and modSlug and chSlug) then
    showErr("ZNotes", "This link is not a znotes.org topic URL: " .. tostring(url))
    return ""
  end

  local s = resolveSubject(board, level, slug)
  if not s then
    showErr("ZNotes unreachable",
      "Could not resolve the course on api.znotes.org. Check your connection and retry.")
    return ""
  end

  local chapterId
  local mods = noteModules(s._id)
  if mods then
    for _, m in ipairs(mods) do
      if m.slug == modSlug then
        local cs = chaptersOf(m._id)
        if cs then
          for _, c in ipairs(cs) do
            if c.slug == chSlug then chapterId = c._id; break end
          end
        end
        break
      end
    end
  end
  if not chapterId then
    showErr("ZNotes",
      "Topic not found in this course (the site structure may have changed): " .. tostring(url))
    return ""
  end

  local md = topicMarkdown(chapterId)
  if not md then
    showErr("ZNotes unreachable",
      "Could not load the topic content from api.znotes.org. Check your connection and retry.")
    return ""
  end

  local text = mdToText(md, figuresOn())
  if trim(text) == "" then
    showErr("ZNotes", "This topic has no readable content yet (empty cards).")
    return ""
  end
  return text
end

-- ═══════════════════════════════════════════════════════════════════════════
-- Engine hooks + settings
-- ═══════════════════════════════════════════════════════════════════════════

-- Chrome Mobile UA preset: applies to plugin requests AND untagged image
-- loads for the baseUrl host (images.znotes.org included).
function getUserAgentPreset()
  return "Chrome Mobile"
end

function getSettingsSchema()
  local lang = get_preference(PREF_LANG)
  if lang ~= "ar" and lang ~= "zh" then lang = "en" end
  local fig = get_preference(PREF_FIG)
  if fig ~= "0" then fig = "1" end
  local covers = get_preference(PREF_COVER)
  if covers ~= "direct" then covers = "proxy" end
  return {
    {
      key = PREF_LANG, type = "select", label = "Note language", current = lang,
      options = {
        { value = "en", label = "English" },
        { value = "ar", label = "العربية (Arabic)" },
        { value = "zh", label = "中文 (Chinese)" }
      }
    },
    {
      key = PREF_FIG, type = "select", label = "Figures in notes", current = fig,
      options = {
        { value = "1", label = "Show figure links (diagram URLs kept as text)" },
        { value = "0", label = "Hide figures (diagram URLs dropped)" }
      }
    },
    {
      key = PREF_COVER, type = "select", label = "Cover images", current = covers,
      options = {
        { value = "proxy",  label = "Rasterize via wsrv.nl (recommended — icons are SVG)" },
        { value = "direct", label = "Direct from images.znotes.org (SVG)" }
      }
    }
  }
end
