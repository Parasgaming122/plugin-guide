# ZNotes (znotes.org) — v1.0.0 release notes

New source plugin for NoveLA + a 1:1 MiruTime edition (`znotes` / `znotes-miru`).
ZNotes is a community-written revision-notes site for CAIE / Edexcel / IB / AQA /
AP / CBSE / FBISE / WAEC / admissions tests — 152 subjects across 20
board+level programmes (full census 2026-12-04). Everything below was
live-verified against the real site and API on 2026-12-04.

## Architecture: the site's own public read API

The endpoint map comes from the user's **ZNotes PDF Maker** browser extension
(docs/ZNOTES-API.md inside the extension), then re-verified live:

```
GET https://api.znotes.org/v1/boards                       (14 boards, 38 levels, levels embedded)
GET …/v1/subjects?board_slug=&level_slug=[&slug=]          subject list (or one subject)
GET …/v1/modules?subject=<id>                              note sections (Theory, Practical, …)
GET …/v1/chapters?module=<id>                              topics (sortKey-ordered)
GET …/v1/cards?chapter=<id>                                the notes themselves (markdown in `content`)
```

Facts learned and honoured:

- **Read-only, unauthenticated, no CORS for native clients.** The CORS 500 the
  extension fights is a browser-only concern; plain mobile-UA GETs (no Origin)
  answer 200 JSON — verified with an okhttp UA.
- **Transient 5xx under load** → each API call retries twice with backoff
  (300/600 ms), exactly the extension's discipline; the offline suite proves
  it with a `failTimes=2` route (hits 1-2 fail, hit 3 serves).
- **Flags to respect** (extension rules): modules with `moduleType !== "note"`,
  `wip`, `archived`, `deleted` are skipped; chapters with `deleted` skipped;
  cards with `deleted` or empty `content` skipped. Subjects additionally skip
  `wip` (the census counts 36 IGCSE subjects, not 39, for exactly this reason).
- **URL model maps 1:1 onto the reader**: book = `znotes.org/<board>/<level>/<subject>/`,
  chapter = `znotes.org/<board>/<level>/<subject>/<module>/<chapter>/` — the
  site's real URLs, so a topic link opened in a browser lands on the same page.
- **`/v1/search` is 404** (verified). The site itself only filters one level's
  subject list client-side.

## Catalog, filter, search

- **One filter: "Programme (board · level)"** — the 20 combos that actually
  have subjects today (uni-guide/skills have zero; oxfordaqa/zimsec/
  personal-finance levels are wip → excluded). Values are `board|level`
  strings; labels like "CAIE · AS Level", "College Board · AP".
- **Catalog is single-page BY DESIGN** (same precedent as fanqietc/oop): the
  API does not paginate subject lists; `index > 0` is an honest empty page.
- **Search is client-side across ALL 20 programmes**: each programme's subject
  list is fetched sequentially (80 ms apart when not cached, 30-min cache) and
  ranked exact-name > code > name-starts-with > contains > slug. Results page
  20 at a time (cap 50, honest). The pager offset lives in a preference keyed
  by the RAW query (the fanqienovel 1.0.6 lesson) with a 30-min TTL; because
  the ranked list is deterministic, a recompute after a plugin reload still
  serves only fresh urls to "load more" — the engine's fresh-url contract
  holds across reloads, and a foreign query or expired state ends cleanly.

## The Markdown/LaTeX → reader-text pipeline

The reader renders plain text (paragraph = `\n\n`, line = `\n`); notes are
Markdown full of math and diagrams. `mdToText` converts:

- headings `#`–`######` → `◆ `/`▸ ` lines, `**bold**`/`*italic*`/`` `code` ``
  stripped to their text
- **LaTeX → Unicode**: `\frac{a}{b}` → `(a)/(b)` (brace-matching parser, not
  regex), `\sqrt{x}` → `√(x)`, greek letters, `\times/±/≤/→/Σ/∫/∂/…`,
  `^{2}` → `²`, `_{n}` → ₙ, `\vec{v}` → combining arrow, `\text{…}` → text,
  `\mathbb{R}` → ℝ, `\left`/`\right` kept as their delimiter. Unknown
  commands stay verbatim — never mangled, never silently dropped.
  Spacing rules: binary operators get symmetric spaces (`a \times b` →
  `a × b`); greek/prefix symbols attach to an operand (`\Delta s` → `Δs`) but
  only absorb the separator space when an operand follows (`\theta = 15.0`
  keeps `θ = 15.0`); function names render as text (`\cos θ`).
- **images** (znotes diagrams) → `[Figure] alt — url` text lines by default —
  the reader cannot render images, but for study notes the diagrams ARE the
  content, so the URL stays reachable. A settings switch drops them entirely.
  The editor's ` =WxH` size hints are stripped.
- **tables** → `cell | cell` rows (separator rows dropped) with a math-aware
  cell splitter (`|` inside `$…$` — absolute values — does not split cells)
- lists → `• ` bullets (nested indented), ordered lists kept, blockquotes →
  `» `, `---` → `———`, trailing-backslash forced breaks honoured

### The editor's escaping quirks (learned from captured cards)

The card markdown is NOT clean markdown — the editor stores:

- **doubled backslash escapes**: `\(...\)` inline math is stored as `\\(…\\)`,
  `\theta` as `\\theta`
- **escaped braces**: `\text{ m}` is stored as `\text\{ m\}`
- **escaped carets**: `^\circ` is stored as `\^\circ`
- **`$$…$$` used INLINE** (mid-sentence, e.g. `* Vertical component:
  $$N \cos\theta\\$$`) with a trailing `\\` linebreak inside

`latexContent()` normalizes all of this before conversion (collapse doubled
backslashes, unescape braces/carets, drop trailing linebreak backslashes), and
the inline converter handles `$$…$$` spans on their own lines AND mid-line.

**GOTCHA (cost us three debug rounds):** Lua patterns escape with `%`, not
`\` — a literal backslash byte in a pattern matches itself. The 2-char pattern
`\\` (Lua source `"\\\\"`) matches a DOUBLED backslash; `"\\{"` matches an
escaped brace; `"\\+%((.-)\\+%)"` matches one-or-more backslashes + a literal
paren. Writing `"\\\\\\\\"` matches FOUR backslashes (nothing), and
`"\\("` is a capture open, not a literal paren — literal parens in patterns
are `%(` / `%)`.

## Covers, languages, settings

- **Subject icons are SVG** on images.znotes.org, with RELATIVE paths in list
  responses (`subject_icons_new/biology.svg`). Default cover URL rasterizes
  through wsrv.nl (`SVG → PNG` verified live); a settings switch serves the
  raw SVG.
- **Card languages**: cards carry `content` / `content_arabic` /
  `content_chinese` (verified populated). A settings switch picks the note
  language; a card missing the chosen translation falls back to its English
  content per-card — never blank.
- Settings (all edition-scoped): note language (en/ar/zh), figures
  (show/hide), covers (proxy/direct). `getUserAgentPreset` = "Chrome Mobile"
  (covers plugin requests AND image loads for the baseUrl host).
- No site ratings → `getBookRating` stays absent (SyntaxCheck 14/15, same as
  novel543/oop/bixiange). Detail getters share one cached subject fetch;
  chapter opens cost one `/cards` call after the first (in-memory caches:
  lists/meta 30 min, cards 10 min).

## Tests

- `test/znotes_offline_test.lua` — **89 checks, edition-aware** (the SAME file
  under NoveLaHarness on `plugins/znotes.lua` and MiruHarness on
  `plugins-miru/znotes-miru.lua`), on captured-API fixtures with the real
  markdown quirks: converter units, wip filtering, single-page catalog,
  ranked search pagination (20 + 7, fresh-url contract, raw-query state under
  the edition's pref key), detail getters, module-ordered TOC (video/wip
  excluded, theory-first, module-prefixed titles), **5xx retry discipline**
  (a `failTimes=2` route proves the 3rd attempt serves), honest-failure
  `show_error`, card languages (script byte-range assertions + per-card
  english fallback), edition-scoped settings. 89/89 on BOTH editions.
- `test/znotes_smoke.lua` — 65 live checks (NoveLA edition) against the real
  API: converter units, catalog counts, ranked search (rank + code + broad
  20/20/10 pagination), details, TOC, live chapter math on motion-in-a-circle
  (no `$`, no `\frac`, figure lines), language switch. 65/65.
- `test/miru_smoke_znotes.lua` — 32 live checks (miru edition): edition
  metadata, miru-scoped settings, live catalog/filter/search/details/TOC/
  chapter text. 32/32.
- Fixture generator: `scripts/gen_znotes_offline_test.py` (template:
  `scripts/znotes_offline_template.lua`); miru port: `scripts/port_znotes_miru.py`
  (asserts the 16-function surface is identical and no unrenamed pref literal
  survives).

## Integration

- `scripts/update_lua_plugins.sh`: `znotes` added to `PLUGINS` (syntax check +
  report rows + rollback protection), the offline test runs under BOTH
  harnesses in the offline phase, `znotes_smoke` runs in the live phase, and
  `miru_smoke_znotes` joined the miru live-smoke loop.
- Politeness: sequential programme fetches with 80 ms spacing, single `/cards`
  call per chapter after the first, retry ×2 with backoff — the same
  discipline the extension documents.
