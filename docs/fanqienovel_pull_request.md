# fanqienovel.lua v1.0.2 — new source plugin for NoveLA (FanqieNovel, fanqienovel.com)

# fanqienovel.lua v1.0.4 — posters load again (cover host normalization)

**Tests:** live smoke suite 63/63 GREEN (new cover-host assertions in §2 + §10)

## TL;DR — the 1.0.4 delta

**Extended-search pages showed every book WITHOUT its poster.** Pages 2+
("load more", v1.0.3) come from the official ByteDance app API, whose book
entries point covers at `p{N}-tt.bytecdn.cn` — a legacy ByteDance CDN brand
that no longer serves most non-China networks. The URLs still answer from
datacenter probes (which is why every sandbox check passed); on-device they
just never load. Reported 2026-11-19.

1. **`bytecdn.cn` → global `byteimg.com`:** the same object store is served
   unsigned by the global byteimg.com pool — verified live, identical bytes
   for every template involved. Every `*.bytecdn.cn` cover is rewritten to
   `p6-novel.byteimg.com`.
2. **Signed covers never expire again:** the covers that DID load pointed at
   signed pools — `p{N}-novel-sign.byteimg.com` (Browse/rank/detail,
   x-expires ≈ 1 month) and `p{N}-reading-sign.fqnovelpic.com` (mirror
   search, x-expires ≈ 2 months) — so library/browse/search posters silently
   vanished once the signature passed. The unsigned `p3-novel.byteimg.com`
   pool serves the exact same objects (`novel-images` AND `novel-pic`, every
   template, verified live; the fqnovelpic pool itself REJECTS unsigned
   requests — 403 verified — so rewriting the host is the only way out).
   Hosts are rewritten and the `x-signature`/`x-expires` query is stripped.
3. **One `coverUrl()` normalizer** applied to every catalog item and to
   `getBookCoverImageUrl`; empty `thumb_url` falls back to the entry's
   `thumb_uri`/`audio_thumb_uri` (always byteimg, always global).
4. **Smoke suite grew 54 → 63 checks:** browse covers must be bytecdn-free
   and unsigned; every search page's covers must be bytecdn-free, unsigned,
   and (for official-API pages) 100 % byteimg.com.

Applies 1:1 to the MiruTime edition (`fanqienovel-miru.lua` → 1.0.4-miru.1,
re-ported from the updated NoveLA build; site logic byte-identical).

---

# fanqienovel.lua v1.0.3 — search "load more" (real pagination)

**Tests:** live smoke suite 54/54 GREEN (new §10 search-pagination battery)

## TL;DR — the 1.0.3 delta

**Search served ~50 hits and hard-stopped.** `getCatalogSearch` returned
everything on page 1 (mirror backend) and `index > 0` → empty + `hasNext=false`,
so the app's "load more" did nothing. The mirror `/search` **drops every
pagination parameter** (page/offset/cursor/limit — all verified live
2026-11-11), so there was nothing to paginate with.

1. **Pages 2+ via the official ByteDance search API:** `novel.snssdk.com`
   (`/api/novel/channel/homepage/search/search/v1/`, plain GET, `aid=1967`,
   offset-paginated; backup `api-lf.fanqiesdk.com`) — same snake_case book
   shape as the mirror, so one mapper serves both (`book_name`/`title`).
   Requests start at **offset 50**, where the mirror's page-1 window ends;
   a batch that lands wholly on already-served books walks forward
   (up to 5 × 10 per page). Live-verified: pages 1/2/3 of "斗罗大陆" are
   mutually duplicate-free.
2. **Page 1 advertises more** (`hasNext=true`); page-1 book ids persist via
   preferences (`fanqienovel_search_state`, `{q, ids≤60}` ≤ 4 KB — same
   mechanism as the translation cache), so later pages dedupe against page 1
   across plugin reloads. A different query naturally resets.
3. **Honest end:** if both official endpoints are unreachable, page 2+
   returns empty with `hasNext=false` instead of re-serving page 1.

---

**TL;DR:** New plugin for **fanqienovel.com — the OFFICIAL 番茄小说 (Fanqie
Novel) web reader (ByteDance)**: the largest Chinese web-novel catalog
(millions of titles, the same book-id space as the Fanqie app and every
third-party Fanqie reader). Where `fanqietc.lua` reads the open-source
fanqietc.com mirror, this plugin reads the **official site** — server-rendered
pages with the full catalog state embedded as `__INITIAL_STATE__` JSON, so
catalog, book details, the complete TOC and even the reader page all arrive in
one request each. Chapter bodies are obfuscated with rotating **PUA
(private-use-area) fonts**, which the plugin decodes locally — no extra
requests. Ships with a **7-step translation chain** (catalog titles,
descriptions, statuses, tags — 15 target languages) protected by a circuit
breaker, and a **persistent translation cache** so re-opening a book never
re-translates anything. Verified by a **47-check live smoke suite**
(`test/fanqienovel_smoke.lua`) wired into the scheduled update task.

**Plugin size:** 1,876 lines (~80 KB). **Status:** v1.0.0 (2026-10-01) →
v1.0.1 (2026-10-25, translator rescue) → **v1.0.2 (2026-11-01, clean tags +
persistent translation cache)**.

---

## How the site works (and what the plugin does with it)

| Surface | Mechanism |
|---|---|
| Catalog | SSR homepage + category pages — Editors' Picks and genre rails ship in `__INITIAL_STATE__` of the HTML |
| Book details | `GET /page/{bookId}` — one request carries **every** metadata field *and* the complete TOC (`chapterListWithVolume`) |
| TOC hash | `chapterTotal` + `lastPublishTime` from the (cached) book page — no extra fetch for the app's update check |
| Chapter text | The app downloads `/reader/{itemId}` itself; the body is embedded in that page behind rotating PUA fonts — decoded locally via a 200+-entry map |
| Search | The official site has no usable search endpoint → the plugin falls back to the open-source **fanqie-novel-reader** mirror backend (JSON), translate-mode searches are translated zh⇄ user language |
| Filters | Genre/rank/status rails rebuilt from the state JSON; labels follow the Mode setting (bilingual in raw mode) |

The `__INITIAL_STATE__` blob is extracted with a **string-aware balanced-brace
scanner** (img placeholders inside content strings contain braces, so naive
brace counting mis-slices the JSON), `undefined` is normalized to `null`, then
one `json_parse` serves the whole page.

## The translator chain (v1.0.1)

Google's translate endpoints are per-host, per-client, per-IP rate-limited —
and on carrier CGNAT the anonymous quotas burn fast. v1.0.0's chain could be
left with **no working path**: `gtx /translate_a/single` now answers with
Google's "Sorry…" block page on many networks, and MyMemory's anonymous ~5k
chars/day per-IP quota exhausts within minutes. When the batch endpoints hit a
throttle wave, the breaker tripped and everything passed through raw.

v1.0.1 adds a rescue step **before** MyMemory:
`/translate_a/single?client=dict-chrome-ex&dj=1` — the same client class as
the working `/t` batch endpoint but a **separate rate-limit pool**, verified
live on both hosts while `gtx` was blocked. Full chain, in order:

1. `POST translate.googleapis.com/translate_a/t` (batch, dict-chrome-ex)
2. `POST clients5.google.com/translate_a/t`
3. `GET translate.googleapis.com/translate_a/t` (q in URL — survives
   middleboxes that mangle POST bodies)
4. `GET clients5.google.com/translate_a/t`
5. `/translate_a/single` with `client=dict-chrome-ex` (dj=1 JSON) — per item,
   first 6 of a failed chunk
6. MyMemory (anonymous, quota-limited)
7. Google `gtx` single — final resort (works on residential/mobile networks)

Every failure path returns the **original text** (translation is cosmetic,
never load-bearing), all entry points are `pcall`-armored, and the circuit
breaker passes everything through raw after 3 consecutive failed batches,
half-opening after **5 minutes** (10 → 5 in v1.0.1). Batch calls are chunked
(≤40 items, ≤3000 chars) and every public entry point consults the cache first.

## Clean genre tags (v1.0.2 — first headline fix)

The book page's `categoryV2` field is a **JSON array string nested inside the
page state** (`[{"ObjectId":1140,"Dim":10,"Name":"Xianxia",…},…]`). v1.0.1 and
earlier fed it through the plain comma splitter, producing **~100 junk "tags"
per book** — `{"ObjectId":1140`, `"AppId":1967`, `"CreateTime":1745390508`
fragments — which were then **sent to the translator** in translate mode
(translateVocab → translateOne → network). That alone accounted for ~53 s of
translator latency on a single book detail call.

v1.0.2 parses the JSON (string or already-decoded table shapes) and keeps only
the human-readable `Name` fields, run through a sanitizer: ≤40 chars, no JSON/
HTML machinery characters, PUA-decoded, deduped — with the plain comma-separated
`category` string as fallback for older page shapes. Live result on a real
book: **8 clean tags** (`Eastern Xianxia, Fantasy Xianxia, Xianxia, Xuanhuan
(Eastern Fantasy), No heroine, Eastern Fantasy, Alternate World, No harem`)
instead of 106 fragments; the book-detail translator path dropped
**55 s → 1.9 s**. Belt-and-suspenders: the translator itself now hard-skips any
string starting with `{` or `[` — data can never be translated as prose again.

## Persistent translation cache (v1.0.2 — second headline fix)

The translation cache was session-lifetime — but NoveLA **reloads the plugin on
every update check**, so a fresh Lua state meant a 553-chapter TOC re-translated
from scratch every single time the user checked for updates.

v1.0.2 persists the cache through NoveLA preferences:

| Property | Value |
|---|---|
| Preference key | `fanqienovel_trcache_<target-language>` (e.g. `_en`) — switching languages starts a fresh cache instead of serving stale translations |
| Format | One JSON object `{original → translated}` via `json_stringify` |
| Bound | 2000 entries, **FIFO-evicted** (insertion-order ring), blob capped at 512 KB |
| Load | Lazy, once per session, merged into the in-memory map; corrupt/foreign blobs are ignored (pcall everywhere) |
| Save | One write-back per translation **batch** (not per item), only when new entries landed |
| Mid-session language switch | Detected on next load — cache resets and reloads under the new language |

In-session behavior is unchanged (memory map first); the persisted layer only
kicks in across plugin reloads. Measured on a live 553-chapter book in
translate mode: **7,952 ms cold → 9 ms warm**, identical titles.

## Settings

| Key | Options | Default |
|---|---|---|
| Mode (模式) | Raw (原文) / Translator (翻譯模式) | Raw |
| Translate To (目標語言) | en, es, pt, ru, fr, de, tr, ar, +7 more | English |
| Translate chapter titles | on / off | on |

Chapter **text** is never translated (mode affects titles, descriptions,
statuses, tags and search queries only — the reading experience stays the
author's prose, decoded from the PUA fonts).

## Testing

`test/fanqienovel_smoke.lua` — 47 live checks run against the real site by the
repo's luaj harness (NoveLA-style sandbox with real networking), wired into the
scheduled update task's LIVE=1 block:

- **Load + metadata** — 15-function surface, version literal, id
- **Catalog** — SSR homepage picks, item shape, single-page contract
- **Search** — mirror backend, result shape, degraded-page contract
- **Book details** — title/cover/description/genres/status/last-update/rating, **clean-tag assertions** (no JSON junk, sane count)
- **TOC + hash** — chapter shape, /reader/ URLs, hash stability
- **Chapter text** — app-path (caller-supplied HTML), PUA decode, no private-use glyphs left
- **Translator mode** — raw CJK baseline → `set_preference` translate → title returns `English (原文)` wrap, description translated, static status/genre vocab, raw-mode restore
- **Persistent cache** — cold vs warm TOC in translate mode: identical titles, strictly faster second pass

Latest runs: **47/47 GREEN** (2026-11-04), plus the full-repo sweep (LuaTest,
Novel543Test, S69RealSeed, FanqietcTest, Wuxiabox/Oop/Bixiange/S69Tw) all green
the same day.

### Known environment notes

- On datacenter IPs the GET fallbacks (3–5) and `gtx` (7) may answer with
  Google's 302 "sorry" redirect or 429 while the POST `/t` endpoints stay
  healthy — by design each step is an independent rate-limit pool, so the chain
  degrades gracefully and residential/mobile networks typically behave
  differently.
- The mirror search backend is best-effort: if it is down, search returns a
  visible degraded page instead of an error.

---

# UPDATE: fanqienovel.lua v1.0.5 — search "load more" dedup actually works (2026-11-21)

**Version:** 1.0.5 · **File:** `fanqienovel.lua`
**Verified:** live smoke 63/63 GREEN; the state round-trip verified on live
data (urls format, 2.6 KB, dedup set now matches 50/50 page-1 books)

## The bug (found by the v1.0.4 smoke battery, deterministic "2 dupes")

The v1.0.3 pagination state stored the **bare 19-digit book ids**
(`{"q":…,"ids":[7659683388898413630,…]}`). Pure-digit LuaStrings are
treated as NUMBERS by the JSON encoder (`isnumber() == true`), and
7.6e18 is beyond double's exact-integer range (2^53 ≈ 9e15) — the ids
round-tripped as `7.659…E18` scientific notation. The loaded dedup set
built urls like `/page/7.60752086489185E18` which matched **nothing**, so
whenever the official offset window overlapped the mirror's page-1 list
(site-side ranking drift — the overlap is 1-2 books today), page 2
re-served page-1 books. The bug existed since v1.0.3; it became visible
only when the site's two backends drifted out of sync at the window
boundary.

## The fix

`searchStateSave` now stores the **full book URLs** (`urls: ["https://
fanqienovel.com/page/7659683388898413630", …]`) — a URL can never be
mistaken for a number, so the JSON round-trip is lossless. The loader
accepts both formats best-effort (legacy string ids still resolve; numeric
garbage is skipped; the next page-1 save overwrites the state). After a
fully-filtered batch the forward-walk naturally tops the page up from the
next offset — page 2 now serves 10+ NEW books with zero duplicates.

---

# fanqienovel.lua v1.0.6 — extended-search dedup hardened (search audit follow-up)

**Date:** 2026-11-25 · **Tests:** live smoke 63/63 GREEN ×2 editions · live pagination audit 4/4 (pages 1–3, zero duplicates)

## TL;DR — the 1.0.6 delta

A full suite-wide **search "load more" audit** (page 1 → 2 → 3 with
freshness assertions, driven through the real engine contract) found
fanqienovel's pages working, but page 3 re-served **one page-2 book**
(1 of 18 items). The engine's own url-dedupe hid it from users, but it
was a real dedup hole at the source. Three hardening changes:

1. **Raw-query state key.** The search state was keyed by the *effective*
   (translated) query. NoveLA reloads the plugin between "load more" taps,
   so the translation re-ran from scratch each tap — a flaky/nil translation
   on a later tap silently discarded the whole dedup set. The state is now
   keyed by the RAW (user-typed) query, which is identical on every tap.
2. **Effective keyword carried in the state** (`zh` field): pages 2+ query
   the official ByteDance API with the exact keyword page 1 used instead of
   re-translating — deterministic pagination regardless of translator state.
3. **The state accumulates every served url** (page 1 AND pages 2+, cap 60
   kept freshest-first). The old keep-first-60 trim dropped the newest
   page's urls while retaining the deep page-1 tail — exactly the page-3
   re-serve the audit caught. The official-offset walk only ever overlaps
   the previous page or two, so when the cap bites, the oldest urls are the
   safe ones to drop.

Legacy v1.0.5 states (`{q=<effective>}` key) no longer match: at worst ONE
load-more tap after the upgrade dedupes via the engine only; the next
page-1 save overwrites the state with the raw-keyed format.

## Audit evidence (2026-11-25)

- wtr-lab.com deployed a new Next.js build (dpl=3073981141) the same week:
  verified the buildId-less `/en/novel-finder.json` route is 404, but the
  buildId `_next/data/{buildId}/…` routes this plugin lineage uses still
  serve 200, and the HTML-first catalog/search route is intact (pages 1–3
  distinct, `count` honored). No wtrlab change required.
- fanqietc's search API confirmed single-shot: every pagination parameter
  (`page/offset/cursor/skip`) returns byte-identical responses (md5-verified)
  and the official client passes only `query` — the plugin's single page is
  site-accurate.
- novel543's `/search/` (CF-blocked from datacenter IPs) got the real fix:
  pager-following load-more (see its own PR section).

## 1.0.7 (2026-11-28) — book screen loads again when the HTML page fails

Reported 2026-11-28: on the novel detail screen BOTH the cover image and the description stopped loading. Root cause: every detail getter (title, cover, description, genres, status, last-update, rating) reads the book page's `__INITIAL_STATE__` via `fetchBookState`, so ONE failed ~2 MB `/page/{id}` HTML fetch blanks the whole screen — while the chapter list survives via its directory-API fallback. There was no second source for the metadata (long novels keep growing the page; slow networks time out; some regions get walled).

- New mirror-detail fallback: `GET api.fanqietc.com /proxy?api=…&action=detail&book_id=…` returns the full metadata as JSON (abstract, thumb_url, audio_thumb_uri, book_name, author, category, tags, creation_status, last_publish_time, score — verified live on the 凡骨 probe). `mirrorDetailToState` maps it onto the page-state's camelCase field names; `bookMeta()` tries the HTML state first and falls back to the mirror JSON. Mirror covers go through the same `coverUrl()` normalizer (unsigned byteimg, never expire).
- `fetchSitePage` negatively caches failed/unparseable pages for 60 s (`NEG_TTL_MS`) — without it every getter re-paid the full two-attempt HTML fetch before the fallback answered (seven getters per book screen).
- TOC fallback chain extended: book-page state → official directory API → mirror `action=directory` (flat `item_data_list`, verified live with 4051 items). `getBookRating` surfaces the mirror score when the HTML state is unavailable (the official page has no per-book score).

Tests: `fanqienovel_smoke.lua` 73/73 (new section 4b forces a fanqienovel.com outage by stubbing `http_get` and proves title/cover/description/genres/status/lastUpdate/rating all answer from the mirror with a signature-free byteimg cover), `miru_smoke_fanqienovel.lua` 63/63. Published as `download/fanqienovel.lua` v1.0.7 + `download/fanqienovel-miru.lua` v1.0.7-miru.1 (md5 repo == download).

# Addendum — fanqienovel.lua v1.0.8: search page 1 survives a mirror outage

## TL;DR — the 1.0.8 delta
Reported 2026-12-01: **both editions** showed search broken and every locked chapter as "⚠ preview only".
Root cause (verified live): the fanqie-novel-reader mirror backend (`api.fanqietc.com`) answered
`503 {"error":"Upstream temporarily unavailable"}` on **every action** (search, detail, directory, content —
all five `api=` pool entries). That took down search **page 1** (`mirrorSearch`) and the locked-chapter text
fallback (`mirrorChapterText`) at once. The official ByteDance search API (`novel.snssdk.com`) kept answering
throughout — pages 2+ were never affected.

## Fix
1. **Search page 1 → official-API fallback.** When the mirror yields nothing, page 1 now walks the official
   search API from offset 0 (same endpoint pages 2+ use; translated-query retry included). The search state
   gains `next` — the offset page 2 resumes at (50 = mirror window end when the mirror served; 10/20/… after
   an official page 1) — so "load more" continues seamlessly in either backend state. Legacy states (no
   `next`) keep the old fixed-50 formula. The both-backends-down warning item says so honestly.
2. **Chapter text: no new source, by design.** Every simple official content endpoint is dead (empty 200s on
   `/api/reader/full`, `novel.snssdk.com/api/novel/*/reader/*`); the real app protocol
   (`/reading/reader/batch_full/v`) needs device registration + AES keys + ByteDance's four-signature headers
   (fanqie-re) — out of scope for a plugin and duplicates exactly what the mirror backend does when healthy.
   The "⚠ preview only" marker stays the designed degradation until the mirror recovers; the plugin retries
   it on every chapter open, so reading restores automatically with no re-import.

## Tests
- NEW `test/fanqienovel_search_fallback_test.lua` (offline, mocked HTTP): 23/23 per edition — outage page 1
  (10 official items, state.next=10), page 2 at 10, page 3 at 20, honest end, mirror-UP page 1 (50 items,
  state.next=50) with page 2 at 50, both-down warning, legacy-state formula. Fixture gotcha re-confirmed:
  19-digit ids collapse as Lua doubles (v1.0.5 lesson) — fixtures use exact-range ids.
- Live smoke re-run during a mid-outage window: NoveLA 73/73, miru 63/63 (the suite probes mirror health at
  start and skips the mirror-only 4b section honestly when the backend is down).

# fanqienovel.lua v1.0.9 — filtered search: a secondary search IN the filter panel (2026-12-05)

## Requested
The official Fanqie app filters its search results (category, status, word count…), but the reader apps'
search bar has NO filter UI — NoveLA/MiruTime render search as a bare query box. Request: make a
**secondary, filterable search** reachable from the filters.

## Design — the filter panel IS the second search (wtrlab precedent)
The catalog filter panel (`getFilterList`) gains three groups alongside the existing Page select:
1. **`search_q`** — `type="text"`, "Search (filtered) / 搜索（带筛选）" — the secondary search box.
2. **`search_cat`** — Category, 16 options: Any + 15 substring families (都市/玄幻/仙侠/历史/科幻/悬疑/
   现言/总裁/衍生/精品/现实/婚恋/双男主/影视/种田), labels bilingual via `flLabel`.
3. **`search_status`** — Status: Any / Completed 完结 (`creation_status "0"`) / Ongoing 连载 (`"1"`).

`getCatalogFiltered` routes to the new `filteredSearch(index, filters, q)` whenever `search_q` is
non-empty; the Page lists keep working unchanged otherwise. Each result carries a
`〈category·status〉` suffix (e.g. `〈都市脑洞·连载〉`; books with an empty category get `〈连载〉`)
showing WHY it matched.

## Why client-side (verified live 2026-12-05)
- The official search endpoint **ignores every filter parameter** — appending
  `creation_status=1`, `category=…`, `sort=…`, `word_count=…` to the query changed nothing in the
  response (same books, same mixed statuses).
- The search response carries **no `word_number`** at all, and its `score` is a constant placeholder
  ("8.5" on every book) with `add_bookshelf_count`/`toutiao_click_rate` empty — so any word-count
  filter or relevance-defeating "sort" would be fake and is NOT offered.
- ⇒ the plugin filters CLIENT-SIDE over an enlarged candidate pool: the mirror page-1 window (~50)
  + official offset batches (10 each) until `SEARCH_FPOOL=100` candidates or the server runs dry.
  When the mirror served, the walk starts PAST the mirror window (offset 50) — those books are the
  official API's own low offsets.

## Behavior contract
- **Single page per apply** — every apply rebuilds the pool from scratch: no persisted pagination
  state, nothing to corrupt, pages 2+ are empty (`hasNext=false`). Search-state preference is never
  written by the filtered path.
- **Strict field filtering** — a book whose `category`/`creation_status` is absent cannot confirm
  the requested family/status and is dropped; zero matches return an honest ⚠ page that names the
  candidate count ("#N candidates scanned").
- Category matching is a **plain substring find** (`string.find(cat, family, 1, true)`) — the site's
  labels are compound (玄幻脑洞/传统玄幻/东方仙侠/都市种田…), so the family selects survive label
  drift by construction.
- Non-CJK queries translate exactly like plain search; `translateCatalogItems` still applies in
  translate mode; covers keep the v1.0.4 host normalization.

## Tests
- `test/fanqienovel_search_fallback_test.lua` extended 23 → **40 checks per edition** (new §G–K:
  category-family exactness vs a regenerated fixture formula, status filter across BOTH JSON shapes
  (string `"1"` / number `1`), combined category+status intersection, honest zero-match page naming
  the pool size, pool cap (100 candidates → 50 served, exactly 10 walk batches), single-shot page 2,
  and no state writes). **Wired into the update pipeline AND run_all.sh for BOTH editions** (was
  ad-hoc only until now).
- Live smokes: NoveLA §11 (82 checks total) asserts the panel groups/16 families, a live
  `status=Completed` apply (every item marked 〈…·完结〉), cover normalization on filtered items, and
  single-shot page 2; miru §11 (70 checks total) mirrors it with `status=Ongoing`. Full pipeline
  GREEN on 2026-12-05 (report-20261205-173653.md): offline battery 40/40 BOTH editions, live 82/82
  NoveLA + 70/70 miru.
- Fixture gotcha honored: 13-digit ids (exact in Lua doubles) — the v1.0.5 19-digit lesson.
