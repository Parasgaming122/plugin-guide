# NoveLA Plugin Suite — 7 Sources, Fully Tested & Live-Verified

**Archive date:** 2026-09-30 (rev 2) · **All suites green: 830 checks, 0 failures** · All 7 sites visited and verified live on this date.

Seven production Lua source plugins for the [NoveLA](https://github.com/HnDK0/NoveLA) reader app, covering Chinese / zh-TW / MTL novel sites — each with a full offline test harness, live-verified selectors, and maintenance documentation.

> **rev 2 note:** all plugins now ship `version = "x.y.z"` as a **string literal** — NoveLA's extension manager parses that line with a regex that only matches quoted values; the old `version = VERSION` variable form fell back to "1.0.0" and created update/re-import conflicts. Fixed across 69shubaTw, bixiange, novel543 and oop (wtrlab and wuxiabox were already literal). New in rev 2: **fanqietc** (FanqieTC / 番閒) — the first JSON-API plugin in the suite, with health-checked mirror failover and a full diagnostics self-test.

---

## Quick start

1. Pick a plugin from [`plugins/`](plugins/) below.
2. In NoveLA: **Settings → Sources → Add external source**, load the `.lua` file.
3. Per-plugin options (translation mode, covers, mirrors, tag search…) live in that source's settings screen — see each plugin's doc in [`docs/`](docs/).

---

## `plugins/` — the ten production plugins

| Plugin | Version | Site | What it is |
|---|---|---|---|
| [`plugins/fanqietc.lua`](plugins/fanqietc.lua) | 1.0.1 | fanqietc.com (番閒) | zh source for the **Fanqie Novel** catalog via the site's **JSON backend**: 7 rank boards + recommendations + search, health-checked 10-mirror failover on the reading path, retry + visible degraded pages on the backend's own list endpoints, novel543 translator, ⚡ Self-Test diagnostics |
| [`plugins/wtrlab.lua`](plugins/wtrlab.lua) | 1.2.4 | wtr-lab.com | MTL (Chinese→English) source: novel-finder filters, 888-tag search, local AES-GCM chapter decryption, AI / Raw / Web+ modes, content_url follow + session-cookie reader API. v1.2.4: canonical `/en/novel/<id>/<slug>/tts?service=ai#chapter-N` chapter URLs (the site's redirect target) + 3-arg `show_error` diagnostics gateway — auth/guest-limit/challenge/decrypt failures render a short message with an open-in-browser authUrl (long details are REDACTED by the app's error renderer) |
| [`plugins/novel543.lua`](plugins/novel543.lua) | 1.0.6 | novel543.com (稷下書院) | zh source: bookstack/ranking/shudan browsing, page-scoped filters, built-in Translator mode (15 targets), pager-following search "load more" (v1.0.6: page 1 persists the site pager's next href and pages 2+ follow it — the old hard-empty page 2 killed load-more whenever the search had more pages) |
| [`plugins/wuxiabox.lua`](plugins/wuxiabox.lua) | 2.3.0 | wuxiabox.com + wuxiaspot.com mirror | en source: curated 755-tag picker, smart mirror switching with persistent circuit breaker, 502 self-heal |
| [`plugins/oop.lua`](plugins/oop.lua) | 1.2.0 | oop.tw | zh-TW source: Cloudflare-solver-storm fix (paginated `parsePage` TOC + early-abort walk + persistent page cache). v1.2.0: split-chapter assembly (`a{c}_{i}a.html` parts merged in order, mid-part entry URLs accepted) + anti-scrape restore (`data-ct="N"` reversed paragraph tails un-reversed code-point-wise) |
| [`plugins/bixiange.lua`](plugins/bixiange.lua) | 1.0.1 | bixiange.top + bxg123.cc mirror | zh source on a GB2312/EmpireCMS site: end-to-end GBK handling, mirror failover, translator |
| [`plugins/69shubaTw.lua`](plugins/69shubaTw.lua) | 1.5.0 | 69shuba.tw | zh-TW source behind Tencent EdgeOne: v1.5.0 **verification gateway** — every challenge error carries `show_error(title, msg, authUrl)` so the app's error card renders the open-in-browser button (v1.4.0's 2-arg errors launched NOTHING — the reported "no in-app verification" bug), `getChapterText` challenge guard (was: silent blank chapter), fail-fast (no 3× same-URL retry that re-opened the ladder and burned 60s no-popup cooldowns), cache poisoning guard + 10-min page cache + persistent TOC cache unchanged, 100-ch/page catalogs, protected-span harvesting |
| [`plugins/fanqienovel.lua`](plugins/fanqienovel.lua) | 1.1.0 | fanqienovel.com (番茄小说官方) | zh source for the **official Fanqie Novel web reader (ByteDance)**: SSR `__INITIAL_STATE__` catalog/TOC in one request per page, local PUA font decode, paginated search (v1.0.8: mirror page 1 **with official-API fallback** — the 2026-11-30 mirror outage took search page 1 down while the official API kept answering; the search state carries the resume offset `next` so "load more" continues seamlessly whichever backend served page 1; v1.0.6: raw-query-keyed state, page 3 can never re-serve a page-2 book), **v1.1.0: self-healing extraction layer** (Scrapling/Gemini-consulted four-pattern design in plain Lua — multi-strategy state anchor chain with a persistent fingerprint cache `fanqienovel_state_fp`, deep-scan fallbacks for renamed chapterData/TOC paths, `<br>`-density body fallback, reshaped-font two-pattern hash chain; zero new dependencies), **v1.0.9: filtered search — a secondary search IN THE FILTER PANEL** (the app search bar has no filter UI; the panel gains a "Search (filtered)" text box + Category [16 substring families] + Status [Completed/Ongoing] selects applied as one query — the search API takes no filter params and its responses carry no word_count/score, so the plugin filters CLIENT-SIDE over a 100-candidate pool; single page per apply, matched books show a `〈category·status〉` suffix), v1.0.7: book-screen mirror-detail fallback (a failed ~2 MB /page/ HTML fetch no longer blanks the cover AND description), cover-host normalization (legacy bytecdn/fqnovelpic-signed covers → unsigned global byteimg.com), 7-step translator chain with circuit breaker, clean genre tags, persistent translation cache (see [`docs/fanqienovel_pull_request.md`](docs/fanqienovel_pull_request.md)) |
| [`plugins/mshuku.lua`](plugins/mshuku.lua) | 1.0.0 | mshuku.read.qq.com (QQ阅读·科幻小说) | zh source for **QQ Reading's free web vertical** — API-first: the site's own JSON endpoints (rank boards, 15 categories, paginated search, detail, complete TOC in ONE call — 1998-chapter book verified) with SSR-HTML chapter parsing + API fallback; honest VIP model (free window full text, `[VIP]`-marked preview chapters with a bilingual note, never a silent truncation); 3-arg `show_error` on unreachable chapters; suite translator (zh-CN) with persistent cache (see [`docs/mshuku_pull_request.md`](docs/mshuku_pull_request.md)) |
| [`plugins/znotes.lua`](plugins/znotes.lua) | 1.0.0 | znotes.org | en study-notes source for **ZNotes** (CAIE/Edexcel/IB/AQA/AP/… revision notes) via the site's own public read API (`api.znotes.org/v1`, endpoint map from the user's ZNotes PDF Maker extension, re-verified live): one "Programme" filter over the 20 board+level combos that have subjects, single-page subject catalogs (the API does not paginate — site-accurate), **client-side search across ALL 20 programmes** (the API has no search endpoint; ranked, 20/page, offset persisted raw-query-keyed so "load more" survives reloads), TOC = note modules × sortKey-ordered topics, and a **Markdown→reader-text pipeline**: LaTeX (`$…$`, `$$…$$`, `\(…\)`, the editor's doubled-backslash escapes and `\text\{…\}` escaped braces) → Unicode math, diagrams kept as `[Figure] alt — url` lines (reader cannot render images, URL stays reachable), tables/lists/quotes/hr, per-card English/Arabic/Chinese content language with per-card fallback, SVG covers rasterized via wsrv.nl (see [`docs/znotes_pull_request.md`](docs/znotes_pull_request.md)) |

## `plugins-miru/` — the MiruTime editions (NoveLA plugins ported 1:1)

Same site logic as `plugins/`, packaged for the author's new **MiruTime** app
(engine API is the same lineage; differences handled per file — see
[`docs/mirutime_ports.md`](docs/mirutime_ports.md)). Distinct `-miru` ids and
`_miru_`-prefixed preference keys so both editions install side-by-side. The
NoveLA `plugins/` suite is untouched. wtrlab ships its own MiruTime edition
as of v1.2.4-miru.1 (the earlier note about relying on the community port no
longer applies — the suite edition carries the diagnostics gateway).

| Edition | Version | MiruTime id | Ported from | Verified |
|---|---|---|---|---|
| [`plugins-miru/fanqienovel-miru.lua`](plugins-miru/fanqienovel-miru.lua) | 1.1.0-miru.1 | `fanqienovel-miru` | fanqienovel 1.1.0 | 71/71 live + 57/57 fallback mock |
| [`plugins-miru/fanqietc-miru.lua`](plugins-miru/fanqietc-miru.lua) | 1.0.1-miru.1 | `fanqietc-miru` | fanqietc 1.0.1 | 86/86 live |
| [`plugins-miru/novel543-miru.lua`](plugins-miru/novel543-miru.lua) | 1.0.6-miru.1 | `novel543-miru` | novel543 1.0.6 | 31/31 pagination mock (live suite skips /search/: CF) |
| [`plugins-miru/bixiange-miru.lua`](plugins-miru/bixiange-miru.lua) | 1.0.1-miru.1 | `bixiange-miru` | bixiange 1.0.1 | 24/24 live (GBK end-to-end) |
| [`plugins-miru/wuxiabox-miru.lua`](plugins-miru/wuxiabox-miru.lua) | 2.3.0-miru.1 | `wuxiabox-miru` | wuxiabox 2.3.0 | 19/19 fixture (site CF-challenges datacenter IPs) |
| [`plugins-miru/oop-miru.lua`](plugins-miru/oop-miru.lua) | 1.2.0-miru.1 | `oop-miru` | oop 1.2.0 | 32/32 fixture (incl. the user's-novel battery) + live smoke GREEN |
| [`plugins-miru/wtrlab-miru.lua`](plugins-miru/wtrlab-miru.lua) | 1.2.4-miru.1 | `wtrlab-miru` | wtrlab 1.2.4 (canonical tts URLs + diagnostics gateway) | 15/15 fixture (zero-traffic diagnostics battery) + 23/23 live |
| [`plugins-miru/69shubatw-miru.lua`](plugins-miru/69shubatw-miru.lua) | 1.5.0-miru.1 | `69shubatw-miru` | 69shubaTw 1.5.0 (verification gateway: 3-arg show_error → MiruTime Open-login button, chapter challenge guard, fail-fast) | 22/22 fixture battery |
| [`plugins-miru/mshuku-miru.lua`](plugins-miru/mshuku-miru.lua) | 1.0.0-miru.1 | `mshuku-miru` | mshuku 1.0.0 (API-first QQ阅读 vertical, same VIP handling) | 33/33 fixture battery |
| [`plugins-miru/znotes-miru.lua`](plugins-miru/znotes-miru.lua) | 1.0.0-miru.1 | `znotes-miru` | znotes 1.0.0 (API-first study notes, markdown/latex pipeline, edition-scoped settings) | 89/89 offline (both editions) + 32/32 live |

## `docs/` — documentation

| Doc | What it covers |
|---|---|
| [`docs/MAINTENANCE.md`](docs/MAINTENANCE.md) | **The master guide** — architecture maps of all plugins, site facts, engine contracts, triage workflows, the full gotcha list, and the 2026-09-30 seven-site sweep report (Part 0.95) |
| [`docs/fanqietc_pull_request.md`](docs/fanqietc_pull_request.md) | FanqieTC v1.0.0 release notes — JSON-API architecture, mirror failover, the version-literal rule, 86/86 live tests |
| [`docs/wtrlab_README.md`](docs/wtrlab_README.md) | WTR-Lab user guide (install, settings, modes) |
| [`docs/wtrlab_pull_request.md`](docs/wtrlab_pull_request.md) | WTR-Lab v1.2.1→1.2.2 change notes |
| [`docs/wtrlab_50ch_test.md`](docs/wtrlab_50ch_test.md) | WTR-Lab 50-chapter end-to-end test report (ai/web/webplus modes) |
| [`docs/novel543_pull_request.md`](docs/novel543_pull_request.md) | Novel543 v1.0.4/1.0.5/1.0.6 change notes (page-scoped filters, poster fix, pager-following search pagination) |
| [`docs/wuxiabox_pull_request.md`](docs/wuxiabox_pull_request.md) | WuxiaBox v2.3.0 change notes (mirror switcher, tag curation) |
| [`docs/oop_pull_request.md`](docs/oop_pull_request.md) | OOP v1.1.0→v1.2.0 change notes (TOC solver-storm fix; v1.2.0 split-chapter assembly + data-ct anti-scrape restore) |
| [`docs/wtrlab_site_versions.md`](docs/wtrlab_site_versions.md) | WTR-Lab SITE version log — the website's own release versions recorded at every wtrlab plugin update (standing convention) |
| [`docs/bixiange_pull_request.md`](docs/bixiange_pull_request.md) | Bixiange v1.0.1 change notes (incl. the 2026-09-30 URL-scheme change report) |
| [`docs/69shubatw_pull_request.md`](docs/69shubatw_pull_request.md) | 69shubaTw v1.3.0 change notes (EdgeOne case-sensitive WAF discovery) |
| [`docs/fanqienovel_pull_request.md`](docs/fanqienovel_pull_request.md) | FanqieNovel v1.0.0→1.1.0 release notes — official-site SSR architecture, PUA decode, translator rescue chain, clean genre tags, persistent translation cache, search load-more pagination, cover-host normalization (bytecdn/fqnovelpic → unsigned byteimg), search page-1 outage fallback, filtered search in the filter panel (v1.0.9), **v1.1.0 self-healing extraction layer + the five-Lua-library verdict**, 83-check smoke suite |
| [`docs/mshuku_pull_request.md`](docs/mshuku_pull_request.md) | MShuku v1.0.0 release notes — API-first architecture (the site's own JSON endpoints), the VIP preview model, chapter-text pipeline (SSR HTML + API fallback + 3-arg show_error), the luaj `%.1f` gotcha, 111/111 offline + 43/43 live |
| [`docs/znotes_pull_request.md`](docs/znotes_pull_request.md) | ZNotes v1.0.0 release notes — public-read-API architecture (endpoint map from the ZNotes PDF Maker extension), programme filter + all-programme client-side search, the Markdown/LaTeX→reader-text pipeline (doubled-escape normalization, `$$…$$` inline math, escaped braces, figure URLs, tables/lists), SVG-cover rasterization, card languages, the Lua-pattern-bytes-vs-`%`-escapes gotchas, 89/89 offline (both editions) + 65/65 live + 32/32 miru live |
| [`docs/mirutime_ports.md`](docs/mirutime_ports.md) | The MiruTime `-miru` editions — engine-compatibility audit (Sandbox/LuaPluginSource/binding sources), per-file port table, MiruHarness semantics, live + fixture test evidence, install notes |

## `test/` — test harnesses & fixtures

See [`test/README.md`](test/README.md) for how to compile and run everything (incl. the fixture path notes).
**Suites (all green 2026-12-11):** LuaTest 72/72 (incl. the TEST 12 diagnostics battery) · Novel543Test PASS · WuxiaboxTest PASS · OopTest 120/120 · BixiangeTest PASS · S69TwTest PASS · S69RealSeed PASS · fanqienovel fallback battery 57/57 × BOTH editions · fanqienovel_smoke 83/83 live · znotes offline 89/89 ×2 + smoke live · miru_fx wuxiabox 19 / oop 32 / 69shubatw 22 / wtrlab 15 · miru live smokes fanqienovel 71 / wtrlab 23 / znotes 32 (oop/69shubatw/wuxiabox skip-by-design behind CF from datacenter IPs).

| File | Suite for | What it proves |
|---|---|---|
| [`test/FanqietcTest.lua`](test/FanqietcTest.lua) | fanqietc | 86 live checks: rankings ×7, search, 4051-chapter book end-to-end (incl. 番外), translator, mirror failover, degraded-state pages |
| [`test/NoveLaHarness.java`](test/NoveLaHarness.java) | all | the faithful NoveLA Lua sandbox harness (runs `.lua` test scripts with real networking) |
| [`test/LuaTest.java`](test/LuaTest.java) | wtrlab | live API flow + mock decryption/translation batteries |
| [`test/Novel543Test.java`](test/Novel543Test.java) | novel543 | live site + translator fault-injection (hermetic GET fallback) |
| [`test/WuxiaboxTest.java`](test/WuxiaboxTest.java) | wuxiabox | 147 fixture tests incl. mirror circuit-breaker restarts |
| [`test/OopTest.java`](test/OopTest.java) | oop | 120 checks: catalog/cards/TOC pagination/caches/breaker + T19 split-chapter merge (86+92+51=229 ¶) + T20 mid-part entry + T21 zero-request single page + T22 option-count fallback + T23 user's-novel metadata + data-ct restore |
| [`test/BixiangeTest.java`](test/BixiangeTest.java) | bixiange | 90 checks incl. T23 — the live-captured 2026-09-30 URL scheme |
| [`test/S69TwTest.java`](test/S69TwTest.java) | 69shubaTw | 145 checks: real /Indexlist/ fixtures, challenge detection, v1.5.0 verification-gateway authUrl assertions, fail-fast request budgets, T13b chapter-gateway + T22 solve-once-window flows |
| [`test/MshukuTest.java`](test/MshukuTest.java) | mshuku | 111 checks: captured API fixtures (rank/category/search pagination incl. code-404 no-match, detail getters, 168-ch TOC with exact 72 [VIP] marks, 1998-ch big book, free/VIP chapter text via SSR HTML + API fallback + total-failure authUrl, detail-cache collapse, translate mode, settings) |
| [`test/mshuku_smoke.lua`](test/mshuku_smoke.lua) + [`test/mshuku_focus.lua`](test/mshuku_focus.lua) | mshuku | live batteries: 43/43 (full) + 14/14 (chapter-text focus) against the real site |
| [`test/znotes_offline_test.lua`](test/znotes_offline_test.lua) | znotes (BOTH editions) | 89 checks on captured-API fixtures, edition-aware (same file under NoveLaHarness AND MiruHarness): the real markdown quirks end-to-end (doubled-backslash `\\(…\\)` delimiters, `\\text\\{…\\}` escaped braces, `$$…$$` inline math with trailing `\\` linebreaks, image size hints), wip filtering, single-page-by-design catalog, ranked all-programme search pagination (20+7, fresh-url contract, raw-query state under the edition's pref key), detail getters, module-ordered TOC (video/wip excluded, theory-first), 5xx retry discipline (failTimes=2 → 3rd attempt serves), honest-failure show_error, card languages (arabic/chinese bytes + per-card english fallback), edition-scoped settings |
| [`test/S69RealSeed.java`](test/S69RealSeed.java) | 69shubaTw | 20 real-capture end-to-end checks (450-chapter book) |
| [`test/SyntaxCheck.java`](test/SyntaxCheck.java) | all | load + function-surface check for any plugin |
| [`test/MiruHarness.java`](test/MiruHarness.java) | plugins-miru | the MiruTime-semantics harness: redirect-following http_get (followRedirects/timeout/HEAD), http_get_batch, html_remove, faithful html_text, url_encode_charset, UA presets, metadata charset, fixture overrides (`-Dmiru.fixtures=`) + runtime fixtures (`miru_set_fixture`/`miru_clear_fixture`/`miru_clear_all_fixtures` wired into http_get/http_post/batchFetch, checked before properties), `HTTPFIX:` canned statuses, crypto mirrors (`base64_decode_bytes`, `aes_gcm_decrypt`), `require_lib` |
| [`test/miru_smoke_*.lua`](test/) | plugins-miru | live batteries: fanqienovel 71 (incl. translator + load-more + cover normalization + filter-panel filtered search + extraction-fingerprint persistence), fanqietc 86, novel543 31, bixiange 24, znotes 32, wtrlab 23 (canonical tts-URL check + drift-tolerant live flow) |
| [`test/znotes_smoke.lua`](test/znotes_smoke.lua) | znotes (NoveLA) | 65 live checks: converter units (headings/frac/√/±/figures/tables/lists), 20-programme filter, catalog counts, ranked search (physics rank + code search + broad-query 20/20/10 pagination with cap 50), detail getters, TOC with module prefixes, live chapter math (motion-in-a-circle: no `$`, no `\\frac`, figure lines), card-language switch |
| [`test/miru_fx_*.lua`](test/) + `miru_fx_*.properties` | plugins-miru | offline fixture batteries: wuxiabox 19, oop 32 (user's-novel battery: metadata, 249-ch TOC walk, 3-part chapter with restored tails), 69shubatw 22 (sites CF-challenge datacenter IPs; parsing proven on recorded responses; 69shubatw battery also asserts the v1.5.0 gateway: challenge chapter → show_error authUrl), wtrlab 15 (zero-traffic diagnostics battery: auth/guest-limit/challenge/API-error/decrypt-failure/empty-chapter scenarios via runtime fixtures), mshuku 33 |
| [`test/run_all.sh`](test/run_all.sh) | all | one command: compile + run all suites |
| [`test/lib/`](test/lib), [`test/lib2/`](test/lib2) | — | jars: luaj-jse, jsoup, gson, ecj compiler, okhttp/okio/kotlin-stdlib |
| [`test/fixtures/`](test/fixtures) | — | every HTML/JSON fixture the suites read (wuxiabox/, newsites/, 69shubatw/, wtrlab samples) |
| [`test/logs-20260930/`](test/logs-20260930) | — | full output logs of the final green run |

## `scripts/` — build pipeline & research tooling

The assembly pipeline (source parts → final plugin), fixture generators, live-capture tooling, and the research probes used to map each site. Highlights:

| Script | Purpose |
|---|---|
| [`scripts/run_all_tests.sh`](scripts/run_all_tests.sh) | compile + run all suites, print summary |
| [`scripts/live_site_sweep.py`](scripts/live_site_sweep.py) | visit all sites, verify plugin markers |
| [`scripts/quick_probe.py`](scripts/quick_probe.py) | one-URL marker probe helper |
| [`scripts/capture_bixiange_2026.py`](scripts/capture_bixiange_2026.py) | captured the 2026-09-30 bixiange URL-scheme fixtures |
| [`scripts/assemble_69shubatw_v130.py`](scripts/assemble_69shubatw_v130.py) | splice 69shubaTw v1.3.0 from source parts |
| [`scripts/assemble_bixiange.py`](scripts/assemble_bixiange.py) / [`assemble_oop.py`](scripts/assemble_oop.py) / [`assemble_plugin.py`](scripts/assemble_plugin.py) | assemble bixiange / oop / wuxiabox from source parts |
| [`scripts/gen_69shubatw_v130_fixtures.py`](scripts/gen_69shubatw_v130_fixtures.py) | de-GT-ify real captures into test fixtures |
| [`scripts/build_structured_zip_20260930.py`](scripts/build_structured_zip_20260930.py) | builds THIS archive |
| [`scripts/`](scripts/) (all 100+) | tag pipelines (harvest/curate/index), patch/splice history per version, backup-zip builders, site research probes |

## `source-parts/` — hand-written Lua sources

The plugins' maintainable source parts (the top-level `.lua` files in `plugins/` are assembled from these):

- [`source-parts/69shubatw/`](source-parts/69shubatw/) — part1–4 + the v1.3.0 TOC core
- [`source-parts/bixiange/`](source-parts/bixiange/) — part1–4
- [`source-parts/fanqietc/`](source-parts/fanqietc/) — part1 (header/metadata) · part2 (API layer + mirror failover) · part3 (translator core) · part4 (catalog + self-test) · part5 (book/chapters/settings) — assembled by [`scripts/fanqietc_plugin/assemble_fanqietc.py`](scripts/fanqietc_plugin/assemble_fanqietc.py)
- [`source-parts/oop/`](source-parts/oop/) — part1–3
- [`source-parts/wuxiabox/`](source-parts/wuxiabox/) — part1–4

---

## The 2026-09-30 verification sweep

Every site was visited live on archive day; every selector was checked against current markup:

- **fanqietc.com** — **NEW** (rev 2). JSON backend `api.fanqietc.com` mapped end-to-end: 7 rank boards, 2 recommend sections, fuzzy search (~50 hits, single page), detail/directory/content proxy actions, /status mirror health, creation_status semantics ('0' = finished), single-`\n` chapter paragraphs. Observed a 25-minute outage of the backend's own /rank//search upstream while sg-1/sg-2 served every proxy request — the plugin's split failure-domain design (mirror failover for reading, retry + degraded pages for discovery) is built around exactly this.
- **wtr-lab.com** — APIs unchanged (`_next/data` search, `api/chapters/{id}`, `api/reader/get` with service strings + AES-GCM `arr:` payload). Site version at the 2026-12-11 re-verification: v1.13.19 (see [`docs/wtrlab_site_versions.md`](docs/wtrlab_site_versions.md)).
- **novel543.com** — book URLs moved to `/{bookId}/`; the plugin follows site hrefs so nothing broke. Multi-page chapters verified live (`8096_1.html` → `8096_1_2.html`).
- **wuxiabox.com / wuxiaspot.com** — unchanged (CF challenge is datacenter-only; devices pass).
- **oop.tw** — v1.2.0 era: split chapters (`a{c}_{i}a.html`) + `data-ct` reversed paragraph tails (anti-scrape) absorbed; `/abooka/`, `/areada/`, `?p=N` catalogs unchanged.
- **bixiange.top** — **URL scheme changed** (`/cat/{id}/` is now 404; books are `/{cat}/{id}`); plugin survived with **zero code changes** (href-following design), documented in v1.0.1 + 14 new live-capture checks.
- **69shuba.tw** — the capital-I `/Indexlist/` WAF bypass still returns 200 on all catalog pages.

Full report: [`docs/MAINTENANCE.md`](docs/MAINTENANCE.md) → Part 0.95.
