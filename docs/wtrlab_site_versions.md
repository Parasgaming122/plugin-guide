# WTR-Lab site version log

**Standing convention (user directive, 2026-12-11):** every time a `wtrlab`
plugin is updated, record the **wtr-lab.com website's own version** observed at
that moment next to the plugin version shipped. "Site version" is the version
string wtr-lab displays for itself (page footer / release banner) — it is NOT
the plugin version. When a wtrlab plugin update ships, add a row here with the
site version current at that moment and note any site-behavior deltas the
update had to absorb.

| Date (UTC) | Plugin version shipped | wtr-lab site version | Site facts observed / absorbed |
|---|---|---|---|
| 2026-12-11 | `wtrlab.lua` v1.2.4 · `wtrlab-miru.lua` v1.2.4-miru.1 (re-verified GREEN, no code change this run) | **v1.13.19** (verified live in the page footer, matches the user's report) | Endpoints healthy from this vantage: `_next/data` search, book/TOC, `api/reader/get` with AES-GCM `arr:` payload all live (LuaTest 72/72, miru_smoke_wtrlab 23/23). Chapter URLs canonical form `/en/novel/<id>/<slug>/tts?service=ai#chapter-N` confirmed live (book 93618, slug `primordial-era-transcending-to-the-heavens-im-not-signing-the-investiture-of-the-gods`, now 387 chapters — grew from 70; the suites' thresholds are drift-tolerant). v1.2.4 absorbed: the `/en/…/tts?service=ai#chapter-N` redirect form + the app-side REDACT of long error details (3-arg `show_error` diagnostics gateway). |
| 2026-12-14 | `wtrlab.lua` v1.2.5 · `wtrlab-miru.lua` v1.2.5-miru.1 (re-landed into the repo from plugin-updates/backup after another tree recycle; recreated the lost miru suites: miru_fx_wtrlab 22 checks, miru_smoke_wtrlab 23 checks — both GREEN) | **v1.13.19** (verified live this run via novel-list page footer) | No site delta to absorb — version unchanged since 2026-12-11. Book 93618 TOC grew 387 → **395 chapters** (drift-tolerant thresholds hold); direct `api/reader/get` still answers, reader URLs still canonical `/en/novel/<id>/<slug>/tts?service=ai#chapter-N`; legacy `/chapter-N` still accepted. |
| 2026-12-16 | `wtrlab.lua` v1.2.5 · `wtrlab-miru.lua` v1.2.5-miru.1 (no code change this run — suites re-verified GREEN) | **v1.14.0** (verified live in the page footer `legacy.min.css?v=v1.14.0`; upgraded from v1.13.19 which had held since 2026-12-11) | Site upgrade absorbed with zero plugin changes: LuaTest 72/72 + miru_smoke_wtrlab 23/23 + miru_fx_wtrlab 22/22 all GREEN against v1.14.0 (run 2026-12-16 12:29 UTC). No new endpoints or response-shape deltas observed by the suites; canonical `/en/novel/<id>/<slug>/tts?service=ai#chapter-N` URLs unchanged. |
