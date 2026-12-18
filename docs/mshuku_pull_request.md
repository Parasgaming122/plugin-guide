# mshuku.lua v1.0.0 — new source plugin for NoveLA (MShuku 科幻小说 / QQ阅读, mshuku.read.qq.com)

**TL;DR:** New plugin for **MShuku (科幻小说)** — QQ Reading's free web-reading
vertical (`mshuku.read.qq.com`, the "kehuan" channel of Yuewen's m-site family;
simplified Chinese, millions of titles from the QQ阅读 / 起点中文网 catalogue).
The m-site is a Nuxt 3 SSR app whose big HTML pages stall on slow links, but
the site's **own JSON API** (the exact endpoints the SPA calls, discovered in
`useApi.97e518c2.js`) is small, fast and stable — so this plugin is
**API-first**: every datum comes from `/api/*` JSON; only chapter text
additionally parses the SSR HTML that the engine itself downloads, with the
read API as a fallback. Browse = **9 rank boards** (热门/月票/完本/新书/飙升/
封神/会员/比心/免费爆款) + **15 categories** (玄幻…短篇); search is **really
paginated** (20/page up to 10 pages); the **complete TOC comes in ONE call**
(verified with a 1998-chapter book). QQ Reading's VIP model is handled
honestly: the free window serves full text, gated chapters are `[VIP]`-marked
in the TOC and serve a preview plus a bilingual note — never a silent
truncation, never a fake error.

## Site facts (live-verified 2026-11-22)

| Endpoint (GET, on `https://mshuku.read.qq.com`) | Returns |
|---|---|
| `/api/book/rank?columnId={id}&pageIndex={n}&pageSize=20` | `data.column.books` (20/page), `data.pages` — boards 553444 会员榜, 553426 月票榜, 553428 热门榜, 553446 完本榜, 553448 新书榜, 553430 飙升榜, 553433 封神榜, 553449 比心榜, 553451 免费爆款 |
| `/api/book/category?cid={id}&pageIndex={n}&pageSize=20` | `data.novels` (20/page) + `data.category.list` (sub-categories) — top cats 20001 玄幻, 20005 奇幻, 20010 武侠, 20014 仙侠, 20019 都市, 20065 现实, 20028 历史, 20032 军事, 20050 游戏, 20054 体育, 20042 科幻, 20037 悬疑, 20059 轻小说, 20109 诸天无限, 20076 短篇 |
| `/api/search?keywords={q}&pageIndex={n}&pageSize=20` | `data.books` (20/page, `data.pages` ≤ 10). **No match → HTTP 200 body `{code:404, msg:"不在关键词库中"}`** — handled as a clean empty page, not an error |
| `/api/book/detail?bid={id}` | `data.book` (title/author/intro/cover/categories/finished/totalWords/totalChapters/bookUpdatetime/brand/lastChapterName), `data.bookScore.score`, favorNum/fansNum |
| `/api/book/chapter-list?bid={id}` | `data.chapters` — **the COMPLETE list in one call**; each `{free, publishTime, seq, title, uuid}`; seq is contiguous 1..N and is the URL parameter |
| `/api/book/read?bid={id}&cid={seq}` | `data{title, content, vip, isAuth, wordsTotal}` — the API twin of the chapter page |

URL scheme: book `https://mshuku.read.qq.com/detail/{bid}` · chapter
`https://mshuku.read.qq.com/read/{bid}/{seq}`. All API calls work with or
without the `platform: m-kehuan` header (the plugin sends it anyway).

## The VIP model (the honest limit of an anonymous reader)

QQ Reading books open with a free window (test book 1051238230 *MC仙人*:
96 free of 168 — seqs 1–95 + the final leave note 168; the 1998-chapter
*大唐：神级熊孩子* has exactly 20 free) and gate the rest behind
login/membership. Both the `/read/` page and `/api/book/read` serve a short
preview (a few paragraphs ending in "...") for gated chapters — never the
full text. The plugin therefore:

1. **marks** preview-only chapters `[VIP] ` in the TOC (setting, default on;
   applied AFTER translation so the marker survives translated titles),
2. **serves** the preview text plus a bilingual note
   (`[VIP 章节预览 — 完整内容需登录QQ阅读App或开通会员]` / English counterpart),
3. **never** pretends a gated chapter failed to load, and never silently
   truncates.

Free chapters come through complete — verified live end-to-end (7063 chars
for chapter 2, spot-checked content).

## Chapter text pipeline

1. The engine downloads `/read/{bid}/{seq}` (SSR HTML, any UA) — the plugin
   extracts `.chapter-content` `<p>` paragraphs. A `part un-login` wall div
   (`后续精彩内容…`) in that HTML marks VIP preview pages.
2. If the HTML yields no paragraphs (engine fetch degraded / throttled), the
   plugin falls back to `/api/book/read` for the same chapter and splits
   `data.content` on CRLF; `vip==1 and isAuth~=true` marks the preview case.
3. Nothing readable at all → `show_error(title, msg, authUrl=chapterUrl)` —
   the 3-arg form, so the app's error card renders the open-in-browser
   button (the lesson of 69shubaTw v1.5.0).

## Everything else

- **Covers**: ccstatic / wfqqreader `.myqcloud.com` (Tencent CDN) — verified
  fast and globally reachable; direct by default, wsrv.nl proxy option.
- **Caching**: 60 s / 12-entry response cache — opening a book fires
  getBookTitle/Cover/Description/Genres/Status/Rating/LastUpdate/ChapterListHash
  as ONE `/api/book/detail` call (asserted: 8 getters → 1 request).
- **Translator**: the suite's battle-tested engine, zh-CN source (Google
  dict POST→GET ×2 hosts → MyMemory → gtx singles; 3-failed-batch breaker;
  persistent per-language FIFO cache ≤2000 entries via preferences).
  Search queries without CJK are translated to Simplified Chinese first.
- **Settings**: covers (direct/proxy), VIP marking, mode (raw/translate),
  target language (15), translate chapter titles.

## Gotchas found

- **luaj's `string.format("%.1f", x)` does NOT truncate** — it emitted
  "36.1232万字" for 36.1万字. Fixed by manual rounding + tostring (the
  offline suite caught it; assert your formatters, don't trust them).
- The `/chapter/{bid}` SSR page renders only the first 100 catalogue items
  (virtual scroller) — the full list lives in the page's Nuxt devalue
  payload OR the chapter-list API. The plugin uses the API (cleaner, one
  call, no index-dereferencing needed).
- Search pagination is NOT in the URL (`?page=`, `?pageIndex=`, `?p=`,
  `?pn=` all ignored; `/search/{kw}_2` → 410) — pages 2+ only exist through
  the `/api/search` endpoint.
- The site throttles datacenter IPs **intermittently** (0.3 s ↔ minutes for
  the same endpoint). The plugin adds no artificial retries on the reading
  path (the engine retries); the live smoke retries list endpoints up to 3×.

## Tests

- **`test/MshukuTest.java` — 111/111**: captured API fixtures. Rank/category
  pagination + last pages, filter list (16 + 10 options), category-vs-rank
  precedence, search p1/p2/no-match(404)/empty-query, all detail getters,
  168-ch TOC with the exact 72 `[VIP]` marks (96-167 gated, 168 free),
  1998-ch big book, chapter text via real SSR HTML (free + VIP), API
  fallback paths, total-failure `show_error` with authUrl, detail-cache
  collapse (8 getters → 1 call), translate mode (titles/vocab/query/
  description, `[VIP]` survives translation), breaker pass-through,
  settings, cover proxy.
- **`test/mshuku_smoke.lua` — 43/43 live** (one complete run against the
  real site) + **`test/mshuku_focus.lua` — 14/14** (chapter-text focus,
  run separately while the site throttled).
- **`test/miru_fx_mshuku.lua` — 33/33** through `MiruHarness` with the same
  fixtures (`-Dmiru.fixtures=miru_fx_mshuku.properties`).
- Regression neighbors after the addition: OopTest 97/97, BixiangeTest
  90/90, Novel543Test PASS, WuxiaboxTest PASS.

## MiruTime edition

`plugins-miru/mshuku-miru.lua` (id `mshuku-miru`, version `1.0.0-miru.1`)
generated by `scripts/port_mshuku_miru.py` — the suite's established
transformation (banner + id/name/version + `_miru_`-segmented preference
keys, 32-line diff surface asserted).
