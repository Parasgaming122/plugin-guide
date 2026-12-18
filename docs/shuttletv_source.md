# ShuttleTV — new video source (2026-11-19)

Two editions of a brand-new video plugin (`content_type = "video"`) for
ShuttleTV (https://shuttletv.pk/, mirrors shuttletv.cr / shuttletv.ga), built
from live reverse-engineering of the site, its JS bundles and CineSrc's
player. This is a NEW source, not a port — both editions were written together
and share identical site logic.

| | NoveLA edition | MiruTime edition |
|---|---|---|
| file / id | `plugins/shuttletv.lua` → `shuttletv` | `plugins-miru/shuttletv-miru.lua` → `shuttletv-miru` |
| version | `1.1.0` | `1.1.0` |
| preference keys | `shuttletv_*` | `shuttletv_miru_*` (never shared) |
| webview_fetch | absent in NoveLA → CineSrc layer always skipped, logged | present in release builds (`AndroidWebviewFetcher`) → CineSrc layer active |

## How ShuttleTV actually works (verified live, 2026-11-19)

- The site is a **TMDB front-end**: its Next.js chunks call
  `api.themoviedb.org/3` directly with a public web-client key
  (`ea021b…`), image CDN `image.tmdb.org/t/p/w342`; home rows map 1:1 to
  `trending/{movie,tv}/week`, `{movie,tv}/popular`, `{movie,tv}/top_rated`,
  `movie/upcoming` and `discover/…&with_watch_providers=8&watch_region=US`
  (Netflix rows). A second public client key (CineSrc's, `2799a7…`) is used as
  automatic failover.
- Playback goes through **CineSrc** embeds:
  `cinesrc.st/embed/movie/{tmdb_id}` and
  `cinesrc.st/embed/tv/{tmdb_id}?s={s}&e={e}` (cinesrc.st/docs). CineSrc also
  exposes two *public, keyless* TMDB proxies that were verified live and are
  handy for diagnosis: `/api/tmdb/tv/{id}` and `/api/tmdb/tv/{id}/season/{n}`.

## Why the streams are the hard part

CineSrc guards its stream resolver behind a rotating anti-bot stack: an
obfuscated challenge VM (`/ac-*.js` + `/pow-worker-*.js` WASM proof-of-work +
`/donut.js` decryptor) gates `POST /api/c/bootstrap` (`x-cs-q` base64url of
`JSON.stringify([type, id, s, e])`) and the `getStream` Next.js server action;
responses come back encrypted and are decrypted by the same VM
(`getProviderList` → `getStream` → `d8.dr()`). Reimplementing that in Lua is
not feasible and would rot on every rotation (the filenames are dated).

Therefore `getVideoList` runs two honest layers and **never returns an embed
page URL** (media3 cannot play HTML):

1. **CineSrc embed via `webview_fetch`** (MiruTime only) — the embed is
   rendered in a hidden WebView where DDoS-Guard, the challenge VM and the
   player all run natively. `expect` is a literal-substring poll of the
   rendered DOM (AndroidWebviewFetcher re-reads `outerHTML` every 500 ms for
   up to 20 s and returns null unless the marker appears): the first pass
   waits for `"m3u8"`, the second for `".mp4"`. Native-HLS engines —
   Android's WebView, whose `canPlayType("application/vnd.apple.mpegurl")`
   reports `"maybe"` — bind the resolved url directly as `video.src`, so the
   real m3u8 lands in the DOM; the SSR shell contains no media url that
   could false-fire (verified against the live embed page). Extracted from
   the rendered DOM: direct-file bindings (`src="https://….mp4"`), natively
   attached HLS (`src="….m3u8"`), plus JSON-escaped copies inside Next.js
   flight payloads (`https:\/\/….m3u8?tag=7\u0026t=x` → unescaped) and
   `&amp;` entities (outerHTML escapes attribute query strings). Each stream
   carries `Referer: https://cinesrc.st/` and a quality label from the URL
   (`1080p` / path-segment heights whitelisted against 144…4320 so a TMDB id
   in the path never becomes "550p"). Known limits: hls.js/MSE playback
   binds `blob:` to the video element, so MSE-only resolutions surface
   nothing (both passes return null — logged, never faked); the WebView lane
   allows 4 launches/minute per source, so resolutions are session-cached per
   embed. NoveLA has no `webview_fetch` — the layer is skipped there with a
   log line and CineSrc streams are only reachable through layer 2.
2. **Febbox premium layer** — CineSrc's documented premium path (the
   `febbox` parameter in cinesrc.st/docs): a plain, challenge-free JSON API on
   `fembox.aether.bar` —
   `GET /hls/movie/{id}?ui={token}` / `/hls/tv/{id}/{s}/{e}?ui={token}` →
   `{hls, subtitles}` and `GET /movie/{id}?ui={token}` /
   `/tv/{id}-{s}-{e}?ui={token}` → `{sources[{quality,url,size}], subtitles}`.
   Requires a Febbox account token. Settings sheets are select-only in BOTH
   apps (MiruTime's `parsePluginSettings` drops every non-select widget; the
   guide documents select-only too), so the token is entered through the one
   text input every source owns — **the search box**: search
   `febbox:YOURTOKEN` once and the token is stored via `set_preference`
   (engine API, both editions); `febbox:clear` wipes it. The layer is
   toggled by the "Febbox premium server" setting and reads the token from
   preference `shuttletv[_miru]_febbox_token`. Without a token the layer is
   skipped with a log line.
   Note: `fembox.aether.bar` did not resolve from the sandbox (NXDOMAIN) —
   reachability on-device is expected but unverified from here.

## What works out of the box (no account needed)

Catalog (9 ShuttleTV rows, switchable in settings), search (TMDB multi,
people filtered out), filters (type / movie-genre / series-genre / streaming
service / year / sort — genre ids only reach the API when they match the
chosen type), details (title, poster, synopsis, runtime/seasons, genres,
status, TMDB rating), episode lists for every season ≥ 1 in one batch
(specials `s=0` skipped — the CineSrc embed cannot resolve them), volume =
season, and settings for metadata language (15 locales incl. ur-PK), poster
size, site mirror and default catalog. TMDB requests fail over between the
two public keys; seasons reuse the proven key.

## Tests (all four combos green, 2026-11-19, v1.1.0)

| Suite | What it covers | MiruTime edition | NoveLA edition |
|---|---|---|---|
| `test/miru_smoke_shuttletv.lua` (live) | metadata, catalog rows + pagination, multi-search, febbox token save/clear via search, discover filters, details, chapters (BB: 62 eps, S1E1 → S5E16), getVideoList harness behavior, settings schema, preference-driven behavior (poster size, mirror, language, default catalog) | 61/61 (MiruHarness) | 61/61 (NoveLaHarness) |
| `test/miru_fx_shuttletv.lua` (offline, stubbed webview) | extraction pipeline: clean src + JSON-escaped m3u8 + `\u0026` + `&amp;`, quality whitelist, host labels, Referer, subtitle tracks, blob-exclusion, nil-DOM, decoys, TV embed construction, dedupe, the `m3u8`/`.mp4` expect passes, session cache, febbox token search entry | 43/43 | 43/43 |

Lua gotchas found and fixed during testing (documented in code comments):
Lua patterns have **no alternation** (`(movie|tv)` matches the literal text),
`find(x, 1, true)` needs an **unescaped needle** (`".mp4"`, never `"%.mp4"`),
and a **bare `\` is a literal in patterns** (only `%` escapes) — one
backslash char per escaped slash, never `\\`.

## Install

- MiruTime: import `download/shuttletv-miru.lua` (side-by-side safe;
  ids/keys cannot collide with anything).
- NoveLA: import `download/shuttletv.lua`.
- Streams: open any title → Play. On MiruTime the CineSrc embed resolves in
  the hidden WebView (native-HLS path puts the real m3u8 into the DOM; give
  it a few seconds — the challenge VM runs first). On NoveLA there is no
  WebView lane: streams need the Febbox premium server. Enable it by
  searching `febbox:YOURTOKEN` once (then the premium server joins the
  source list); `febbox:clear` removes the token. Without a token the
  source list stays empty on NoveLA and whenever CineSrc resolves MSE-only.
