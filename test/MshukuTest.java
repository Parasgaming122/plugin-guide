import org.luaj.vm2.*;
import org.luaj.vm2.lib.*;
import org.luaj.vm2.lib.jse.JsePlatform;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Element;
import com.google.gson.Gson;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;

/**
 * Test harness for mshuku.lua v1.0.0 (NoveLA API emulation — same semantics
 * as OopTest). mshuku.read.qq.com is API-first, so all fixtures are the
 * captured JSON responses of the site's own endpoints (plus the two SSR
 * chapter pages the engine downloads). Live-verified & captured 2026-11-22.
 */
public class MshukuTest {

    static final Gson gson = new Gson();
    static Globals globals;
    static LuaValue plugin;
    static Map<String, String> prefs = new HashMap<>();
    static final String SITE = "https://mshuku.read.qq.com";
    static final String FIXTURES = "/home/z/my-project/plugin-guide/test/fixtures/mshuku/";
    static final String PLUGIN =
        new File("/home/z/my-project/plugin-guide/plugins/mshuku.lua").exists()
            ? "/home/z/my-project/plugin-guide/plugins/mshuku.lua"
            : "/home/z/my-project/download/mshuku.lua";

    // ── mock rule engine ───────────────────────────────────────────────
    static class Rule {
        String urlContains;
        String file;
        int code = 200;
        String rawBody;
    }
    static final List<Rule> rules = new ArrayList<>();

    static void mock(String urlContains, String file) {
        Rule r = new Rule(); r.urlContains = urlContains; r.file = file; rules.add(r);
    }

    static final Map<String, Integer> urlHitCount = new LinkedHashMap<>();
    static final List<String> fetchedUrls = new ArrayList<>();
    static final List<String[]> showErrorCalls = new ArrayList<>();

    static boolean blockTranslate = false;
    static String cannedTranslate = null;

    static boolean isTranslateHost(String url) {
        return url.contains("translate.googleapis.com") || url.contains("clients5.google.com")
            || url.contains("mymemory.translated.net");
    }

    static class HttpResp { boolean success; String body; int code; }

    static String lastGetUrl = null;
    static String lastSearchUrl = null;

    static HttpResp http(String method, String url, String body, Map<String, String> headers) {
        HttpResp r = new HttpResp();

        if (isTranslateHost(url)) {
            if (cannedTranslate != null && cannedTranslate.startsWith("raw:")) {
                if (url.contains("/translate_a/t")) {
                    String src = "POST".equals(method) ? (body != null ? body : "") : url;
                    int qn = 0, idx = 0;
                    while ((idx = src.indexOf("q=", idx)) >= 0) { qn++; idx += 2; }
                    if (qn > 0) {
                        String val = cannedTranslate.substring(4);
                        StringBuilder sb = new StringBuilder("[");
                        for (int i = 0; i < qn; i++) {
                            if (i > 0) sb.append(',');
                            sb.append('"').append(val).append('"');
                        }
                        sb.append(']');
                        r.success = true; r.body = sb.toString(); r.code = 200;
                        return r;
                    }
                }
                if (url.contains("/translate_a/single")) {
                    r.success = true;
                    r.body = "[[[\"" + cannedTranslate.substring(4) + "\",\"原文\"]],null,\"zh-CN\"]";
                    r.code = 200;
                    return r;
                }
            }
            if (blockTranslate) {
                r.success = false; r.body = "injected failure"; r.code = -1;
                return r;
            }
        }

        if (url.contains("/api/search")) lastSearchUrl = url;
        lastGetUrl = url;

        for (Rule rule : rules) {
            if (url.contains(rule.urlContains)) {
                urlHitCount.merge(rule.urlContains, 1, Integer::sum);
                fetchedUrls.add(url);
                r.code = rule.code;
                r.success = rule.code >= 200 && rule.code < 300;
                if (rule.file != null) {
                    try {
                        r.body = new String(Files.readAllBytes(Paths.get(FIXTURES + rule.file)), StandardCharsets.UTF_8);
                    } catch (Exception e) { r.body = "fixture missing: " + rule.file; r.success = false; r.code = 500; }
                } else if (rule.rawBody != null) {
                    r.body = rule.rawBody;
                } else {
                    r.body = "";
                }
                return r;
            }
        }
        fetchedUrls.add(url);
        r.success = false; r.body = "no mock rule for " + url; r.code = -1;
        return r;
    }

    static LuaTable responseTable(HttpResp r) {
        LuaTable t = new LuaTable();
        t.set("success", LuaValue.valueOf(r.success));
        t.set("body", LuaValue.valueOf(r.body));
        t.set("code", LuaValue.valueOf(r.code));
        return t;
    }

    static Map<String, String> convertHeaders(LuaTable t) {
        Map<String, String> m = new LinkedHashMap<>();
        LuaValue k = LuaValue.NIL;
        while (true) {
            Varargs n = t.next(k);
            if (n.arg1().isnil()) break;
            k = n.arg1();
            m.put(k.tojstring(), t.get(k).optjstring(""));
        }
        return m;
    }

    static Element elementFromValue(LuaValue v) {
        if (v.istable()) {
            LuaValue user = v.checktable().get("__element");
            if (user.isuserdata(Element.class)) return (Element) user.touserdata(Element.class);
        }
        return null;
    }

    static LuaTable elementToTable(Element el) {
        LuaTable tab = new LuaTable();
        tab.set("__element", new LuaUserdata(el));
        LuaTable mt = new LuaTable();
        mt.set(LuaValue.INDEX, new TwoArgFunction() {
            @Override public LuaValue call(LuaValue table, LuaValue key) {
                String keyStr = key.optjstring(null);
                if (keyStr == null) return LuaValue.NIL;
                LuaValue value;
                switch (keyStr) {
                    case "text": value = LuaValue.valueOf(el.text()); break;
                    case "html": value = LuaValue.valueOf(el.html()); break;
                    case "href": value = LuaValue.valueOf(el.attr("abs:href").isEmpty() ? el.attr("href") : el.attr("abs:href")); break;
                    case "src": value = LuaValue.valueOf(el.attr("abs:src").isEmpty() ? el.attr("src") : el.attr("abs:src")); break;
                    case "title": value = LuaValue.valueOf(el.attr("title")); break;
                    case "class": value = LuaValue.valueOf(el.attr("class")); break;
                    case "id": value = LuaValue.valueOf(el.attr("id")); break;
                    case "attr": value = new OneArgFunction() { @Override public LuaValue call(LuaValue a) { return LuaValue.valueOf(el.attr(a.checkjstring())); } }; break;
                    case "select": value = new OneArgFunction() { @Override public LuaValue call(LuaValue a) {
                        LuaTable rt = new LuaTable(); int i = 1;
                        for (Element e : el.select(a.checkjstring())) rt.set(i++, elementToTable(e));
                        return rt;
                    } }; break;
                    default: value = LuaValue.NIL;
                }
                if (!value.isnil()) table.set(key, value);
                return value;
            }
        });
        tab.setmetatable(mt);
        return tab;
    }

    static void registerApi(Globals g) {
        g.set("http_get", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2) {
                String url = a1.checkjstring();
                Map<String, String> headers = new LinkedHashMap<>();
                if (a2.istable()) headers = convertHeaders(a2.checktable().get("headers").opttable(new LuaTable()));
                return responseTable(http("GET", url, null, headers));
            }
        });
        g.set("http_post", new ThreeArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2, LuaValue a3) {
                String url = a1.checkjstring(), body = a2.checkjstring();
                Map<String, String> headers = new LinkedHashMap<>();
                if (a3.istable()) headers = convertHeaders(a3.checktable().get("headers").opttable(new LuaTable()));
                return responseTable(http("POST", url, body, headers));
            }
        });
        g.set("get_preference", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) { return LuaValue.valueOf(prefs.getOrDefault(a.checkjstring(), "")); }
        });
        g.set("set_preference", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a, LuaValue b) { prefs.put(a.checkjstring(), b.tojstring()); return LuaValue.NIL; }
        });
        g.set("os_time", new ZeroArgFunction() {
            @Override public LuaValue call() { return LuaValue.valueOf((double) System.currentTimeMillis()); }
        });
        g.set("url_encode", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                try { return LuaValue.valueOf(URLEncoder.encode(a.checkjstring(), "UTF-8")); }
                catch (Exception e) { return a; }
            }
        });
        g.set("url_resolve", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2) {
                try { return LuaValue.valueOf(URI.create(a1.checkjstring()).resolve(a2.checkjstring()).toString()); }
                catch (Exception e) { return a2; }
            }
        });
        g.set("log_info", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) { return LuaValue.NIL; }
        });
        g.set("show_error", new VarArgFunction() {
            @Override public Varargs invoke(Varargs args) {
                String[] call = new String[]{
                    args.arg(1).optjstring(""), args.arg(2).optjstring(""), args.arg(3).optjstring("")};
                showErrorCalls.add(call);
                return LuaValue.NIL;
            }
        });
        g.set("html_select", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2) {
                try {
                    Element el = elementFromValue(a1);
                    org.jsoup.select.Elements elems = el != null ? el.select(a2.checkjstring()) : Jsoup.parse(a1.checkjstring()).select(a2.checkjstring());
                    LuaTable t = new LuaTable();
                    for (int i = 0; i < elems.size(); i++) t.set(i + 1, elementToTable(elems.get(i)));
                    return t;
                } catch (Exception e) { return new LuaTable(); }
            }
        });
        g.set("html_select_first", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2) {
                try {
                    Element el = elementFromValue(a1);
                    Element first = el != null ? el.selectFirst(a2.checkjstring()) : Jsoup.parse(a1.checkjstring()).selectFirst(a2.checkjstring());
                    return first != null ? elementToTable(first) : LuaValue.NIL;
                } catch (Exception e) { return LuaValue.NIL; }
            }
        });
        g.set("html_attr", new ThreeArgFunction() {
            @Override public LuaValue call(LuaValue a1, LuaValue a2, LuaValue a3) {
                try {
                    Element el = elementFromValue(a1);
                    Element target = el != null ? el.selectFirst(a2.checkjstring()) : Jsoup.parse(a1.checkjstring()).selectFirst(a2.checkjstring());
                    return LuaValue.valueOf(target != null ? target.attr(a3.checkjstring()) : "");
                } catch (Exception e) { return LuaValue.valueOf(""); }
            }
        });
        g.set("html_text", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                try { return LuaValue.valueOf(Jsoup.parse(a.checkjstring()).text()); }
                catch (Exception e) { return LuaValue.valueOf(""); }
            }
        });
        g.set("string_clean", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(a.optjstring("").replaceAll("[\\s\\u00A0\\u3000]+", " ").trim());
            }
        });
        g.set("string_trim", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(a.optjstring("").trim());
            }
        });
        g.set("string_starts_with", new TwoArgFunction() {
            @Override public LuaValue call(LuaValue a, LuaValue b) {
                return LuaValue.valueOf(a.optjstring("").startsWith(b.optjstring("")));
            }
        });
        g.set("json_parse", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                try {
                    Object o = gson.fromJson(a.checkjstring(), Object.class);
                    return jsonToLua(o);
                } catch (Exception e) { return LuaValue.NIL; }
            }
        });
        g.set("json_stringify", new OneArgFunction() {
            @Override public LuaValue call(LuaValue a) {
                try { return LuaValue.valueOf(jsonFromLua(a.checktable())); }
                catch (Exception e) { return LuaValue.NIL; }
            }
        });
    }

    static String jsonFromLua(LuaValue v) {
        StringBuilder sb = new StringBuilder();
        jsonFromLuaBuf(v, sb);
        return sb.toString();
    }

    static void jsonFromLuaBuf(LuaValue v, StringBuilder sb) {
        if (v.isstring()) { sb.append('"').append(v.tojstring().replace("\\", "\\\\").replace("\"", "\\\"")).append('"'); }
        else if (v.isnumber()) { sb.append(v.todouble()); }
        else if (v.isboolean()) { sb.append(v.toboolean()); }
        else if (v.istable()) {
            LuaTable t = v.checktable();
            // array?
            boolean array = t.get(1) != LuaValue.NIL && t.length() > 0;
            if (array) {
                sb.append('[');
                for (int i = 1; i <= t.length(); i++) {
                    if (i > 1) sb.append(',');
                    jsonFromLuaBuf(t.get(i), sb);
                }
                sb.append(']');
            } else {
                sb.append('{');
                LuaValue k = LuaValue.NIL;
                boolean first = true;
                while (true) {
                    Varargs n = t.next(k);
                    if (n.arg1().isnil()) break;
                    k = n.arg1();
                    if (!first) sb.append(',');
                    first = false;
                    sb.append('"').append(k.tojstring()).append("\":");
                    jsonFromLuaBuf(n.arg(2), sb);
                }
                sb.append('}');
            }
        } else {
            sb.append("null");
        }
    }

    static LuaValue jsonToLua(Object o) {
        if (o == null) return LuaValue.NIL;
        if (o instanceof String) return LuaValue.valueOf((String) o);
        if (o instanceof Boolean) return LuaValue.valueOf((Boolean) o);
        if (o instanceof Number) return LuaValue.valueOf(((Number) o).doubleValue());
        if (o instanceof Map) {
            LuaTable t = new LuaTable();
            for (Object e : ((Map<?, ?>) o).entrySet()) {
                Map.Entry<?, ?> en = (Map.Entry<?, ?>) e;
                t.set(LuaValue.valueOf(String.valueOf(en.getKey())), jsonToLua(en.getValue()));
            }
            return t;
        }
        if (o instanceof List) {
            LuaTable t = new LuaTable();
            int i = 1;
            for (Object v : (List<?>) o) t.set(i++, jsonToLua(v));
            return t;
        }
        return LuaValue.valueOf(String.valueOf(o));
    }

    static Globals createSandbox() {
        Globals g = JsePlatform.standardGlobals();
        g.set("luajava", LuaValue.NIL); g.set("io", LuaValue.NIL);
        g.set("load", LuaValue.NIL); g.set("loadfile", LuaValue.NIL);
        g.set("loadstring", LuaValue.NIL); g.set("dofile", LuaValue.NIL);
        g.set("require", LuaValue.NIL); g.set("package", LuaValue.NIL);
        g.set("debug", LuaValue.NIL);
        LuaTable os = (LuaTable) g.get("os");
        if (os != null) {
            os.set("execute", LuaValue.NIL); os.set("exit", LuaValue.NIL); os.set("getenv", LuaValue.NIL);
            os.set("rename", LuaValue.NIL); os.set("remove", LuaValue.NIL); os.set("tmpname", LuaValue.NIL);
        }
        return g;
    }

    // ── test scaffolding ───────────────────────────────────────────────
    static int pass = 0, fail = 0;
    static void check(boolean cond, String name) {
        if (cond) { pass++; System.out.println("  PASS  " + name); }
        else { fail++; System.out.println("  FAIL  " + name); }
    }
    static void section(String s) { System.out.println("\n== " + s + " =="); }

    static void loadPlugin() throws Exception {
        globals = createSandbox();
        registerApi(globals);
        plugin = globals.load(new FileReader(PLUGIN), "mshuku.lua").call();
    }
    static void freshPlugin() throws Exception { loadPlugin(); }

    static LuaTable catalog(int index) {
        return globals.get("getCatalogList").call(LuaValue.valueOf((double) index)).checktable();
    }
    static LuaTable filtered(int index, String k1, String v1) {
        LuaTable f = new LuaTable();
        f.set(k1, LuaValue.valueOf(v1));
        return globals.get("getCatalogFiltered").call(LuaValue.valueOf((double) index), f).checktable();
    }
    static LuaTable filtered2(int index, String k1, String v1, String k2, String v2) {
        LuaTable f = new LuaTable();
        f.set(k1, LuaValue.valueOf(v1));
        f.set(k2, LuaValue.valueOf(v2));
        return globals.get("getCatalogFiltered").call(LuaValue.valueOf((double) index), f).checktable();
    }
    static LuaTable search(int index, String q) {
        return globals.get("getCatalogSearch").call(
            LuaValue.valueOf((double) index), LuaValue.valueOf(q)).checktable();
    }
    static LuaTable chapters(String bookUrl) {
        return globals.get("getChapterList").call(LuaValue.valueOf(bookUrl)).checktable();
    }
    static String chapterText(String html, String url) {
        LuaValue v = globals.get("getChapterText").call(
            LuaValue.valueOf(html), LuaValue.valueOf(url));
        return v.isnil() ? null : v.tojstring();
    }
    static String g(String fn, String arg) {
        LuaValue v = globals.get(fn).call(LuaValue.valueOf(arg));
        return v.isnil() ? null : v.tojstring();
    }
    static void resetMockState() {
        urlHitCount.clear(); fetchedUrls.clear(); showErrorCalls.clear();
        lastGetUrl = null; lastSearchUrl = null;
    }
    static void resetAll() throws Exception {
        prefs.clear(); rules.clear(); resetMockState();
        cannedTranslate = null; blockTranslate = false;
        freshPlugin();
    }

    static String fixture(String name) throws Exception {
        return new String(Files.readAllBytes(Paths.get(FIXTURES + name)), StandardCharsets.UTF_8);
    }

    public static void main(String[] args) throws Exception {
        System.out.println("MshukuTest — mode: MOCK (captured API fixtures)");
        System.out.println("plugin: " + PLUGIN);

        // ── default rule set ───────────────────────────────────────────
        mock("/api/book/detail?bid=1051238230", "detail_1051238230.json");
        mock("/api/book/chapter-list?bid=1033922296", "chlist_1033922296.json");
        mock("/api/book/chapter-list?bid=1051238230", "chlist_1051238230.json");
        mock("/api/book/read?bid=1051238230&cid=120", "read_c120.json");
        mock("/api/book/read?bid=1051238230&cid=2", "read_c2.json");
        mock("columnId=553428&pageIndex=10&", "rank_553428_p10.json");
        mock("columnId=553428&pageIndex=1&", "rank_553428_p1.json");
        mock("cid=20028&pageIndex=1&", "cat_20028_p1.json");
        mock("cid=20028&pageIndex=2&", "cat_20028_p2.json");
        mock("cid=20028&pageIndex=3&", "cat_20028_p3.json");
        mock("/api/search?keywords=%E5%A4%A7%E5%94%90&pageIndex=1&", "search_daq_p1.json");
        mock("/api/search?keywords=%E5%A4%A7%E5%94%90&pageIndex=2&", "search_daq_p2.json");
        mock("keywords=zzqqxxyy", "search_empty.json");

        loadPlugin();

        // ── T0 metadata ────────────────────────────────────────────────
        section("T0 metadata");
        check("mshuku".equals(globals.get("id").tojstring()), "id = mshuku");
        check(globals.get("version").tojstring().equals("1.0.0"), "version = 1.0.0");
        check(globals.get("baseUrl").tojstring().equals("https://mshuku.read.qq.com/"), "baseUrl");
        check(globals.get("language").tojstring().equals("zh"), "language = zh");
        check(!globals.get("getBookRating").isnil(), "getBookRating defined");
        check(globals.get("getUserAgentPreset").call().tojstring().equals("Chrome Mobile"), "UA preset");

        // ── T1 default catalog (Hot Board rank) ────────────────────────
        section("T1 default catalog = Hot Board rank");
        resetMockState();
        LuaTable r = catalog(0);
        LuaTable items = r.get("items").checktable();
        check(items.length() == 20, "page 1 has 20 items (" + items.length() + ")");
        check(r.get("hasNext").toboolean(), "hasNext = true (10 pages)");
        LuaTable it0 = items.get(1).checktable();
        check("夜无疆".equals(it0.get("title").tojstring()), "first item title = 夜无疆");
        check(it0.get("url").tojstring().equals(SITE + "/detail/1050765373"), "first item url");
        boolean allCovers = true, allTitles = true, allUrls = true;
        for (int i = 1; i <= items.length(); i++) {
            LuaTable it = items.get(i).checktable();
            String u = it.get("url").tojstring();
            String c = it.get("cover").optjstring("");
            if (!u.matches("https://mshuku\\.read\\.qq\\.com/detail/\\d+")) allUrls = false;
            if (!c.contains("myqcloud.com")) allCovers = false;
            if (it.get("title").tojstring().isEmpty()) allTitles = false;
        }
        check(allUrls, "all item urls are /detail/{digits}");
        check(allCovers, "all covers on myqcloud CDN (direct default)");
        check(allTitles, "all titles non-empty");
        check(urlHitCount.getOrDefault("columnId=553428&pageIndex=1&", 0) == 1, "one rank API call");

        // ── T2 catalog pagination (last page) ──────────────────────────
        section("T2 catalog pagination");
        r = catalog(9); // page 10 of the Hot Board
        items = r.get("items").checktable();
        check(items.length() == 20, "page 10 has 20 items");
        check(!r.get("hasNext").toboolean(), "page 10 hasNext = false (pages=10)");
        check("江湖都是前女友？".equals(items.get(1).checktable().get("title").tojstring()),
            "page-10 first item = 江湖都是前女友？");
        // page beyond the end → mock rule still matches pageIndex=10? No: pageIndex=11
        // has no rule → transport failure → clean empty + show_error
        resetMockState();
        r = catalog(10); // pageIndex=11 → no rule → failure path
        items = r.get("items").checktable();
        check(items.length() == 0 && !r.get("hasNext").toboolean(), "page beyond end → clean empty");
        check(showErrorCalls.size() == 1, "page beyond end surfaces show_error (1 call)");

        // ── T3 category filter ─────────────────────────────────────────
        section("T3 category filter (cid=20028 历史)");
        resetMockState();
        r = filtered(0, "category", "20028");
        items = r.get("items").checktable();
        check(items.length() == 20, "category page 1 = 20 items");
        check(r.get("hasNext").toboolean(), "category page 1 hasNext (pages=3)");
        check("大唐贞观逆孙：请陛下称太子！".equals(items.get(1).checktable().get("title").tojstring()),
            "first category item");
        r = filtered(2, "category", "20028"); // page 3 of 3
        check(!r.get("hasNext").toboolean(), "category page 3 hasNext = false");
        // "all" → default rank (fresh plugin: the 60 s apiCache would mask the hit)
        resetMockState();
        freshPlugin();
        r = filtered(0, "category", "all");
        check(urlHitCount.getOrDefault("columnId=553428&pageIndex=1&", 0) == 1,
            "category=all falls back to the default rank board");

        // ── T4 rank filter + precedence ────────────────────────────────
        section("T4 rank filter & precedence");
        resetMockState(); freshPlugin();
        r = filtered(0, "rank", "553428");
        check(r.get("items").checktable().length() == 20, "rank filter loads the board");
        check(urlHitCount.getOrDefault("columnId=553428&pageIndex=1&", 0) == 1, "rank filter URL hit");
        // both set → category wins
        resetMockState(); freshPlugin();
        r = filtered2(0, "category", "20028", "rank", "553428");
        check(urlHitCount.getOrDefault("cid=20028&pageIndex=1&", 0) == 1, "both filters → category wins");
        check(urlHitCount.getOrDefault("columnId=553428&pageIndex=1&", 0) == 0, "rank not fetched when category set");
        // neither → default
        resetMockState(); freshPlugin();
        r = filtered2(0, "category", "", "rank", "");
        check(urlHitCount.getOrDefault("columnId=553428&pageIndex=1&", 0) == 1, "no filters → default Hot Board");

        // ── T5 filter list ─────────────────────────────────────────────
        section("T5 filter list");
        LuaTable fl = globals.get("getFilterList").call().checktable();
        check(fl.length() == 2, "two filter groups");
        LuaTable cat = fl.get(1).checktable();
        LuaTable rnk = fl.get(2).checktable();
        check("select".equals(cat.get("type").tojstring()) && "category".equals(cat.get("key").tojstring()),
            "group 1 = select category");
        check("select".equals(rnk.get("type").tojstring()) && "rank".equals(rnk.get("key").tojstring()),
            "group 2 = select rank");
        check(cat.get("options").checktable().length() == 16, "category options = 16 (all + 15)");
        check(rnk.get("options").checktable().length() == 10, "rank options = 10 (none + 9)");
        check(cat.get("options").checktable().get(1).checktable().get("value").tojstring().equals("all"),
            "category default = all");
        check(rnk.get("options").checktable().get(1).checktable().get("value").tojstring().equals(""),
            "rank default = empty");

        // ── T6 search ──────────────────────────────────────────────────
        section("T6 search");
        resetMockState();
        r = search(0, "大唐");
        items = r.get("items").checktable();
        check(items.length() == 20, "search page 1 = 20 items");
        check(r.get("hasNext").toboolean(), "search hasNext (pages=10)");
        check("大唐李二：恁祖宗来了！".equals(items.get(1).checktable().get("title").tojstring()),
            "search first result");
        check(lastSearchUrl != null && lastSearchUrl.contains("keywords=%E5%A4%A7%E5%94%90&pageIndex=1"),
            "search URL built with encoded keywords + pageIndex=1");
        r = search(1, "大唐"); // page 2
        items = r.get("items").checktable();
        check(items.length() == 20, "search page 2 = 20 items");
        check("大唐：岳父，隋朝快完了，造反吧".equals(items.get(1).checktable().get("title").tojstring()),
            "search page 2 first result differs");
        // gibberish → code 404 no-match → clean empty, NO error
        resetMockState();
        r = search(0, "zzqqxxyy");
        items = r.get("items").checktable();
        check(items.length() == 0 && !r.get("hasNext").toboolean(), "no-match query → clean empty page");
        check(showErrorCalls.size() == 0, "no-match query raises NO show_error");
        // empty query
        r = search(0, "");
        check(r.get("items").checktable().length() == 0, "empty query → empty");

        // ── T7 book info ───────────────────────────────────────────────
        section("T7 book info (1051238230)");
        String bookUrl = SITE + "/detail/1051238230";
        check("MC仙人：我在大唐呼风唤雨".equals(g("getBookTitle", bookUrl)), "title");
        String cover = g("getBookCoverImageUrl", bookUrl);
        check(cover != null && cover.contains("myqcloud.com"), "cover URL");
        String desc = g("getBookDescription", bookUrl);
        check(desc != null && desc.contains("梦枕冰河"), "description has author");
        check(desc != null && desc.contains("当林易穿越"), "description has intro");
        check(desc != null && desc.contains("起点中文网"), "description has copyright");
        check(desc != null && desc.contains("36.1万字"), "description has word count");
        check(desc != null && desc.contains("连载"), "description has status");
        // genres
        LuaTable genres = globals.get("getBookGenres").call(LuaValue.valueOf(bookUrl)).checktable();
        check(genres.length() == 2 && "历史".equals(genres.get(1).tojstring())
              && "两晋隋唐".equals(genres.get(2).tojstring()), "genres = 历史/两晋隋唐 (root 小说 skipped)");
        check("连载".equals(g("getBookStatus", bookUrl)), "status = 连载中");
        LuaValue rating = globals.get("getBookRating").call(LuaValue.valueOf(bookUrl));
        check(!rating.isnil() && Math.abs(rating.todouble() - 6.7) < 0.01, "rating = 6.7");
        check("2024-10-04".equals(g("getBookLastUpdate", bookUrl)), "lastUpdate = 2024-10-04");
        String hash = g("getChapterListHash", bookUrl);
        check(hash != null && hash.contains("168"), "hash contains totalChapters=168");

        // ── T8 chapter list ────────────────────────────────────────────
        section("T8 chapter list (168 chapters, VIP marks)");
        LuaTable chs = chapters(bookUrl);
        check(chs.length() == 168, "168 chapters");
        LuaTable c1 = chs.get(1).checktable();
        check("第1章 系统，快救命！".equals(c1.get("title").tojstring()), "ch1 title");
        check(c1.get("url").tojstring().equals(SITE + "/read/1051238230/1"), "ch1 url");
        LuaTable cLast = chs.get(168).checktable();
        check("请假条".equals(cLast.get("title").tojstring()), "ch168 title = 请假条 (free leave note)");
        check(cLast.get("url").tojstring().equals(SITE + "/read/1051238230/168"), "ch168 url");
        // VIP block: seqs 96..167 gated, 1-95 and 168 free (table is 1-based = seq)
        check(chs.get(96).checktable().get("title").tojstring().startsWith("[VIP] "),
            "ch96 [VIP] prefix (first gated)");
        check(!chs.get(95).checktable().get("title").tojstring().startsWith("[VIP]"),
            "ch95 no prefix");
        check(chs.get(167).checktable().get("title").tojstring().startsWith("[VIP] "),
            "ch167 [VIP] prefix");
        check(!chs.get(168).checktable().get("title").tojstring().startsWith("[VIP]"),
            "ch168 (final free note) no prefix");
        int vipCount = 0;
        for (int i = 1; i <= chs.length(); i++)
            if (chs.get(i).checktable().get("title").tojstring().startsWith("[VIP] ")) vipCount++;
        check(vipCount == 72, "72 [VIP]-marked chapters");

        // ── T9 free chapter text from SSR HTML ─────────────────────────
        section("T9 chapter text — free chapter via SSR HTML");
        resetMockState();
        String html = fixture("read_c2.html");
        String txt = chapterText(html, SITE + "/read/1051238230/2");
        check(txt != null && txt.contains("原本刚刚还一脸志得意满的强盗"), "paragraph text extracted");
        check(txt != null && txt.contains("贞观"), "mid-chapter content present");
        check(txt != null && !txt.contains("VIP 章节预览"), "no VIP note on free chapter");
        check(urlHitCount.isEmpty(), "HTML path made zero API calls");
        check(showErrorCalls.size() == 0, "no show_error");

        // ── T10 VIP chapter text from SSR HTML ─────────────────────────
        section("T10 chapter text — VIP preview via SSR HTML");
        resetMockState();
        html = fixture("read_c120.html");
        txt = chapterText(html, SITE + "/read/1051238230/120");
        check(txt != null && txt.contains("又过了几日"), "preview paragraphs extracted");
        check(txt != null && txt.contains("VIP 章节预览"), "VIP note appended");
        check(txt != null && txt.contains("QQ Reading account"), "bilingual note present");
        check(showErrorCalls.size() == 0, "VIP preview is not an error");

        // ── T11 API fallback (engine HTML empty) ───────────────────────
        section("T11 chapter text — API fallback");
        resetMockState();
        txt = chapterText("", SITE + "/read/1051238230/2");
        check(txt != null && txt.contains("原本刚刚还一脸志得意满的强盗"), "API fallback content");
        check(txt != null && !txt.contains("VIP 章节预览"), "free chapter → no VIP note");
        check(urlHitCount.getOrDefault("/api/book/read?bid=1051238230&cid=2", 0) == 1,
            "read API hit once");
        // garbage HTML → fallback too
        resetMockState();
        txt = chapterText("<html><body>challenge</body></html>", SITE + "/read/1051238230/2");
        check(txt != null && txt.contains("原本刚刚还一脸志得意满"), "garbage HTML → API fallback");

        // ── T12 VIP API fallback ───────────────────────────────────────
        section("T12 chapter text — VIP via API fallback");
        resetMockState();
        txt = chapterText("", SITE + "/read/1051238230/120");
        check(txt != null && txt.contains("又过了几日"), "API preview content");
        check(txt != null && txt.contains("VIP 章节预览"), "VIP note from API flags (vip=1,isAuth=false)");

        // ── T13 total failure → actionable error ───────────────────────
        section("T13 total failure");
        resetMockState();
        txt = chapterText("", SITE + "/read/1051238230/999");
        check(txt != null && txt.isEmpty(), "no source → empty string");
        check(showErrorCalls.size() == 1, "show_error raised");
        if (showErrorCalls.size() == 1) {
            String[] e = showErrorCalls.get(0);
            check(e[2].equals(SITE + "/read/1051238230/999"), "authUrl = the chapter URL (3rd arg)");
            check(e[0].contains("unreachable") || e[0].contains("Chapter"), "error title");
        }

        // ── T14 request-cache collapse ─────────────────────────────────
        section("T14 detail cache");
        resetMockState(); freshPlugin();
        g("getBookTitle", bookUrl);
        g("getBookCoverImageUrl", bookUrl);
        g("getBookDescription", bookUrl);
        globals.get("getBookGenres").call(LuaValue.valueOf(bookUrl));
        g("getBookStatus", bookUrl);
        globals.get("getBookRating").call(LuaValue.valueOf(bookUrl));
        g("getBookLastUpdate", bookUrl);
        g("getChapterListHash", bookUrl);
        check(urlHitCount.getOrDefault("/api/book/detail?bid=1051238230", 0) == 1,
            "8 getters → exactly ONE detail API call");

        // ── T15 settings schema ────────────────────────────────────────
        section("T15 settings schema");
        LuaTable schema = globals.get("getSettingsSchema").call().checktable();
        check(schema.length() == 5, "5 settings");
        LuaTable s0 = schema.get(1).checktable();
        check("mshuku_covers".equals(s0.get("key").tojstring()) && "direct".equals(s0.get("current").tojstring()),
            "covers default = direct");
        boolean hasVip = false, hasMode = false, hasTl = false, hasTrCh = false;
        for (int i = 1; i <= schema.length(); i++) {
            String k = schema.get(i).checktable().get("key").tojstring();
            if (k.equals("mshuku_vipmark")) hasVip = true;
            if (k.equals("mshuku_mode")) hasMode = true;
            if (k.equals("mshuku_tlang")) hasTl = true;
            if (k.equals("mshuku_tr_chapters")) hasTrCh = true;
        }
        check(hasVip && hasMode && hasTl && hasTrCh, "vipmark/mode/tlang/tr_chapters present");

        // ── T16 VIP mark off ───────────────────────────────────────────
        section("T16 VIP mark setting off");
        prefs.put("mshuku_vipmark", "0");
        chs = chapters(bookUrl);
        boolean anyVip = false;
        for (int i = 1; i <= chs.length(); i++)
            if (chs.get(i).checktable().get("title").tojstring().startsWith("[VIP]")) anyVip = true;
        check(!anyVip, "no [VIP] prefixes when the setting is off");
        check("第96章 太子难当".equals(chs.get(96).checktable().get("title").tojstring()) ||
              chs.get(96).checktable().get("title").tojstring().startsWith("第96章"),
            "ch96 plain title when marking off");
        prefs.remove("mshuku_vipmark");

        // ── T17 translate mode ─────────────────────────────────────────
        section("T17 translate mode");
        resetAll();
        // re-register the default rules after resetAll()
        mock("/api/book/detail?bid=1051238230", "detail_1051238230.json");
        mock("/api/book/chapter-list?bid=1033922296", "chlist_1033922296.json");
        mock("/api/book/chapter-list?bid=1051238230", "chlist_1051238230.json");
        mock("/api/book/read?bid=1051238230&cid=120", "read_c120.json");
        mock("/api/book/read?bid=1051238230&cid=2", "read_c2.json");
        mock("columnId=553428&pageIndex=10&", "rank_553428_p10.json");
        mock("columnId=553428&pageIndex=1&", "rank_553428_p1.json");
        mock("cid=20028&pageIndex=1&", "cat_20028_p1.json");
        mock("cid=20028&pageIndex=2&", "cat_20028_p2.json");
        mock("cid=20028&pageIndex=3&", "cat_20028_p3.json");
        mock("/api/search?keywords=%E5%A4%A7%E5%94%90&pageIndex=1&", "search_daq_p1.json");
        mock("/api/search?keywords=%E5%A4%A7%E5%94%90&pageIndex=2&", "search_daq_p2.json");
        mock("keywords=zzqqxxyy", "search_empty.json");
        prefs.put("mshuku_mode", "translate");
        cannedTranslate = "raw:TRANSLATED";
        freshPlugin();
        r = catalog(0);
        items = r.get("items").checktable();
        check("TRANSLATED".equals(items.get(1).checktable().get("title").tojstring()),
            "catalog titles translated");
        // genres: STATIC_EN short-circuits (en target)
        LuaTable g2 = globals.get("getBookGenres").call(LuaValue.valueOf(bookUrl)).checktable();
        check(g2.length() == 2 && "History".equals(g2.get(1).tojstring()), "genre 历史 → History (static vocab)");
        // book title: translated + original in parens
        String t2 = g("getBookTitle", bookUrl);
        check(t2 != null && t2.startsWith("TRANSLATED (MC仙人"), "book title translated with original");
        // chapter titles translated AND vip prefix preserved
        chs = chapters(bookUrl);
        check("TRANSLATED".equals(chs.get(1).checktable().get("title").tojstring()), "ch titles translated");
        check(chs.get(96).checktable().get("title").tojstring().equals("[VIP] TRANSLATED"),
            "[VIP] prefix survives translation");
        // search query translation: latin query → zh-CN
        resetMockState();
        cannedTranslate = "raw:大唐";
        r = search(0, "tang dynasty");
        check(lastSearchUrl != null && lastSearchUrl.contains("keywords=%E5%A4%A7%E5%94%90"),
            "latin query translated to 大唐 for search");
        cannedTranslate = "raw:TRANSLATED";
        // description translated
        String d2 = g("getBookDescription", bookUrl);
        check(d2 != null && d2.contains("TRANSLATED"), "intro translated in description");

        // ── T18 translate mode: chapter titles off + breaker ───────────
        section("T18 translate settings");
        prefs.put("mshuku_tr_chapters", "0");
        freshPlugin();
        chs = chapters(bookUrl);
        check("第1章 系统，快救命！".equals(chs.get(1).checktable().get("title").tojstring()),
            "chapter titles NOT translated when setting off");
        prefs.remove("mshuku_tr_chapters");
        // translator dead → pass-through (breaker). NOTE: drop the persisted
        // tr-cache preference too — T17's translate batches saved "TRANSLATED"
        // for every catalog title and the cache would (correctly) serve them.
        prefs.remove("mshuku_trcache_en");
        freshPlugin();
        cannedTranslate = null;
        blockTranslate = true;
        r = catalog(0);
        items = r.get("items").checktable();
        check("夜无疆".equals(items.get(1).checktable().get("title").tojstring()),
            "translator failure → raw titles pass through");
        check(r.get("items").checktable().length() == 20, "catalog intact when translator dead");
        blockTranslate = false;

        // ── T19 unknown book ───────────────────────────────────────────
        section("T19 unknown / failure paths");
        resetMockState();
        String ghost = SITE + "/detail/9999999999";
        LuaValue v = globals.get("getBookTitle").call(LuaValue.valueOf(ghost));
        check(v.isnil(), "unknown book title → nil (no crash)");
        chs = chapters(ghost);
        check(chs.length() == 0, "unknown book chapter list → {}");
        check(showErrorCalls.size() >= 1, "unknown book surfaces show_error");
        // non-book URL
        v = globals.get("getBookTitle").call(LuaValue.valueOf("https://example.com/x"));
        check(v.isnil(), "non-book URL → nil");

        // ── T20 big book TOC (1998 chapters) ───────────────────────────
        section("T20 big book TOC");
        String bigUrl = SITE + "/detail/1033922296";
        chs = chapters(bigUrl);
        check(chs.length() == 1998, "1998 chapters in one list");
        check(!chs.get(20).checktable().get("title").tojstring().startsWith("[VIP]"), "ch20 free");
        check(chs.get(21).checktable().get("title").tojstring().startsWith("[VIP] "), "ch21 [VIP]");
        LuaTable bigLast = chs.get(1998).checktable();
        check(bigLast.get("url").tojstring().equals(SITE + "/read/1033922296/1998"), "last chapter url");

        // ── T21 cover proxy setting ────────────────────────────────────
        section("T21 cover proxy setting");
        prefs.put("mshuku_covers", "proxy");
        freshPlugin();
        mock("/api/book/detail?bid=1051238230", "detail_1051238230.json");
        String pc = g("getBookCoverImageUrl", bookUrl);
        check(pc != null && pc.startsWith("https://wsrv.nl/?url="), "proxy setting rewrites covers");
        prefs.remove("mshuku_covers");

        System.out.println();
        System.out.println((pass + fail) + " checks: " + pass + " PASS, " + fail + " FAIL");
        if (fail > 0) System.exit(1);
    }
}
