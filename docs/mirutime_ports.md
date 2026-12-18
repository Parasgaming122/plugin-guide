# MiruTime ports — the `-miru` plugin editions (2026-11-16)

MiruTime (https://github.com/HnDK0/MiruTime) is the NoveLA author's new reader
app. Its Lua plugin engine (`mirutime-core/.../engine/`) is the same lineage as
NoveLA's `LuaSourceLoader` — MiruTime's `Sandbox.kt` even says "Mirrors NoveLA's
createLuaSandboxGlobals" — so this suite's plugins were ported **1:1** rather
than rewritten: all site logic, translator chains, mirror health systems and
caches are byte-identical to the NoveLA builds in `plugins/`.

## Why the ports exist

The upstream plugin repo for MiruTime is `HnDK0/external-sources` branch `v2`
(index: `https://raw.githubusercontent.com/HnDK0/external-sources/refs/heads/v2/index.yaml`).
Its `zh/novel543.lua` etc. are the NoveLA-era files re-uploaded — importing this
suite's plugins next to them collides on `id` and preference keys, and the
user-visible result is exactly the reported "don't work correctly". The ports
solve that and align with the app contract:

| Change | NoveLA build | MiruTime edition |
|---|---|---|
| id / filename | `fanqienovel` | `fanqienovel-miru` (id must equal filename; no collision with community sources) |
| display name | FanqieNovel | FanqieNovel (Miru) |
| version | `1.0.4` | `1.0.4-miru.1` (edition-suffixed, still a quoted literal) |
| preference keys | `fanqienovel_mode` | `fanqienovel_miru_mode` (never share stored state with the NoveLA build or community plugins) |
| file location | `plugins/` | `plugins-miru/` |
| engine notes | NoveLA `http_get` does NOT follow redirects | MiruTime `http_get` follows by default (`followRedirects=false` opt-out) — the NoveLA follow-wrappers (`httpGetFollow` etc.) degrade to pass-through, no edits needed |
| UA preset | `getUserAgentPreset() = "Chrome Mobile"` | same alias resolves to Chrome 150 (Android) in `UserAgentPresets.kt` |
| `cf_options` (69shubaTw) | tolerated unknown global | documented engine feature (WebView Turnstile bypass) — kept |

wtrlab **is** ported now (2026-12-07, Task 33): `plugins-miru/wtrlab-miru.lua`
(id "wtrlab-miru", pref keys carry a `_miru_` segment) — ported 1:1 from the
NoveLA build of the same version, pure-Lua AES-256-GCM so it needs no engine
crypto bindings. Current: **wtrlab-miru 1.2.5-miru.1** (canonical tts reader
URLs, 3-arg `show_error` diagnostics gateway, login-gated metadata recovery).
Test surface (recreated 2026-12-14 after the untracked originals were lost in
a tree recycle): `test/miru_fx_wtrlab.lua` — 22-check OFFLINE diagnostics
battery (http_get/http_post monkey-patched, embedded arr: AES-GCM fixture,
proxy-fallback + Turnstile show_error/authUrl gateway assertions,
tagSearchResolve semantics) and `test/miru_smoke_wtrlab.lua` — 23-check live
smoke (HTML-route catalog, Honghuang tag end-to-end, canonical tts TOC +
chapter text in both URL forms).

## Engine API compatibility (verified against MiruTime sources)

- Adapter calls (`adapter/LuaPluginSource.kt`): `getCatalogList(index)` (0-based,
  `{items={title,url,cover,rating?}, hasNext}`), `getCatalogSearch(index, query)`,
  `getCatalogFiltered(index, filters)`, `getBookTitle/getBookCoverImageUrl/
  getBookDescription/getBookGenres/getBookRating/getBookStatus/getBookLastUpdate`,
  `getChapterList`, `getChapterListHash`, `parsePage`, `getChapterText(html, url)`,
  `getFilterList`, `getSettingsSchema`, `getUserAgentPreset` — all already the
  NoveLA surface.
- Bindings (`engine/binding/`): `http_get/http_post/http_get_batch`, `html_*`,
  `string_*`, `regex_*`, `url_encode_charset`, `json_parse/stringify`,
  `get/set_preference`, `os_time`, `sleep`, `show_error`, `log_*`, cookies,
  `get_localStorage` — every function this suite calls exists.
- Sandbox: `luajava/io/load/require/package/debug/collectgarbage/string.dump`
  removed, `os` narrowed to `time/date/clock/difftime` — the suite uses none of
  the removed globals (verified by a global-surface audit of all 7 plugins).

## Test harness (MiruHarness.java)

`test/MiruHarness.java` re-implements the MiruTime semantics on the same luaj +
jsoup + Gson chassis as `NoveLaHarness.java`: redirect-following `http_get`
with `followRedirects/timeout/method=HEAD/charset` options and list-valued
response `headers`, `http_get_batch` (parallel), `html_remove`, faithful
`html_text` (`<p>`→`\n\n`, `<br>`→`\n`), `url_encode_charset`, UA-preset
resolution, metadata-`charset` defaults (GBK for bixiange), and an offline
fixture override mode (`-Dmiru.fixtures=<properties>` — fragment→file, split on
the LAST `=` because fragments may contain `=`).

## Test evidence

| Edition | Live | Fixture |
|---|---|---|
| fanqienovel-miru | 63/63 (translator mode, persistent tr-cache, §10 search load-more + cover normalization) | — |
| fanqietc-miru | 86/86 (full adapted FanqietcTest.lua battery) | — |
| novel543-miru | 31/31 (catalog page 2 pagination, details, TOC, chapter text) | — |
| bixiange-miru | 24/24 (GBK end-to-end, no mojibake) | — |
| wuxiabox-miru | — | 19/19 (`miru_fx_wuxiabox.properties`) |
| oop-miru | — | 22/22 (TXT-header chapters, 2-page TOC, search) |
| 69shubatw-miru | — | 19/19 (`parsePage` + `/read/{bid}/{cid}` text, cover id, ad strip) |

Live runs for wuxiabox/oop/69shubaTw are blocked by per-IP Cloudflare/Tencent
EdgeOne challenges against **datacenter** IPs (verified with curl: 403 with
challenge markers regardless of UA). On-device, MiruTime's engine-level CF
bypass (and 69shubaTw's declared `cf_options`) covers exactly this path; the
fixture suites prove the parsing layer against the same recorded site
responses the NoveLA suites use.

## Install

Import the `.lua` file directly (same flow as NoveLA), or self-host a copy of
`index.yaml`-style catalog: every edition lists `id/name/version/url/icon/
language` exactly like the `external-sources` v2 index entries. Both editions
can coexist on one device; the `-miru` ids and `_miru_` preference keys make
their stored state fully independent.
