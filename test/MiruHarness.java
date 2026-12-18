import org.luaj.vm2.*;
import org.luaj.vm2.lib.*;
import org.luaj.vm2.lib.jse.JsePlatform;
import com.google.gson.*;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Document;
import org.jsoup.nodes.Element;
import org.jsoup.nodes.TextNode;
import org.jsoup.select.Elements;

import java.io.FileReader;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpHeaders;
import java.net.http.HttpResponse;
import java.nio.charset.Charset;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.*;

/**
 * MiruTime-semantics test harness (engine: dev.mirutime.core.engine.*).
 *
 * Mirrors MiruTime's documented Lua surface:
 *  - sandbox: luajava, io, load, loadstring, dofile, require, package, debug,
 *    collectgarbage, string.dump removed; os narrowed to time/date/clock/difftime
 *    (createSandboxGlobals)
 *  - http_get(url[, config]): follows redirects BY DEFAULT (followRedirects=false opt-out),
 *    timeout (ms, single attempt), method GET/HEAD, charset, headers override;
 *    default headers UA (getUserAgentPreset-resolved) + Referer origin + Accept-Language;
 *    response {success, body, code, headers} with headers[name] = {v1..vn} (lowercase names)
 *  - http_post(url, body[, config]): JSON vs form content-type auto-detect
 *  - http_get_batch(items[, config]): parallel, per-item overrides, element failures isolated
 *  - html_remove, faithful html_text (paragraph breaks, br newlines), url_encode_charset
 *  - preferences in-memory, cookies/localStorage stubs
 */
public class MiruHarness {

    static final Map<String, String> prefs = new ConcurrentHashMap<>();
    static final Gson gson = new Gson();
    static final HttpClient FOLLOW = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15))
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build();
    static final HttpClient NOFOLLOW = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15))
            .followRedirects(HttpClient.Redirect.NEVER)
            .build();
    // UserAgentPresets.kt equivalents (full names + aliases)
    static final String UA_DESKTOP_CHROME = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36";
    static final Map<String, String> UA_PRESETS = new HashMap<>();
    static volatile String UA = UA_DESKTOP_CHROME;
    static volatile Charset META_CHARSET = java.nio.charset.StandardCharsets.UTF_8; // plugin metadata `charset`
    static String lastShowError = null;

    // offline fixture overrides: fragment → file path (miru.fixtures=<properties file>)
    static final Map<String, String> FIXTURES = new LinkedHashMap<>();
    static boolean REQUEST_LOG = false;

    static void loadFixtures() {
        String path = System.getProperty("miru.fixtures");
        REQUEST_LOG = Boolean.getBoolean("miru.logrequests");
        if (path == null) return;
        try {
            for (String line : java.nio.file.Files.readAllLines(java.nio.file.Paths.get(path))) {
                line = line.trim();
                if (line.isEmpty() || line.startsWith("#")) continue;
                int eq = line.lastIndexOf('='); // fragments may contain '=' (searchget=1, searchkey=)
                if (eq > 0) FIXTURES.put(line.substring(0, eq), line.substring(eq + 1));
            }
            System.out.println("[FIXTURES] " + FIXTURES.size() + " overrides from " + path);
        } catch (Exception e) {
            System.err.println("[FIXTURES] failed to load " + path + ": " + e.getMessage());
        }
    }

    // returns the fixture body for url, or null when no override matches
    static String fixtureFor(String url) {
        for (Map.Entry<String, String> e : FIXTURES.entrySet()) {
            if (url.contains(e.getKey())) {
                try {
                    byte[] raw = java.nio.file.Files.readAllBytes(java.nio.file.Paths.get(e.getValue()));
                    return new String(raw, META_CHARSET);
                } catch (Exception ex) {
                    System.err.println("[FIXTURES] read failed: " + e.getValue() + " " + ex.getMessage());
                    return null;
                }
            }
        }
        return null;
    }


    static {
        UA_PRESETS.put("Chrome 150 (Windows)", UA_DESKTOP_CHROME);
        UA_PRESETS.put("Chrome Desktop", UA_DESKTOP_CHROME);
        UA_PRESETS.put("Chrome 150 (Android)", "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Mobile Safari/537.36");
        UA_PRESETS.put("Chrome Mobile", "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Mobile Safari/537.36");
        UA_PRESETS.put("Safari 18 (macOS)", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15");
        UA_PRESETS.put("Safari Desktop", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15");
        UA_PRESETS.put("Safari 18 (iOS)", "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1");
        UA_PRESETS.put("Safari Mobile", "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1");
        UA_PRESETS.put("Firefox 152 (Windows)", "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:152.0) Gecko/20100101 Firefox/152.0");
        UA_PRESETS.put("Firefox Desktop", "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:152.0) Gecko/20100101 Firefox/152.0");
        UA_PRESETS.put("Firefox 152 (Android)", "Mozilla/5.0 (Android 14; Mobile; rv:152.0) Gecko/152.0 Firefox/152.0");
        UA_PRESETS.put("Firefox Mobile", "Mozilla/5.0 (Android 14; Mobile; rv:152.0) Gecko/152.0 Firefox/152.0");
        UA_PRESETS.put("Edge 150 (Windows)", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36 Edg/150.0.0.0");
        UA_PRESETS.put("Edge Desktop", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36 Edg/150.0.0.0");
        UA_PRESETS.put("Edge 150 (Android)", "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Mobile Safari/537.36 Edg/150.0.0.0");
        UA_PRESETS.put("Edge Mobile", "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Mobile Safari/537.36 Edg/150.0.0.0");
        UA_PRESETS.put("Samsung Internet 30.0 (Android)", "Mozilla/5.0 (Linux; Android 14; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/30.0 Chrome/150.0.0.0 Mobile Safari/537.36");
        UA_PRESETS.put("Samsung Mobile", "Mozilla/5.0 (Linux; Android 14; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/30.0 Chrome/150.0.0.0 Mobile Safari/537.36");
    }

    public static void main(String[] args) throws Exception {
        Globals g = JsePlatform.standardGlobals();
        // MiruTime createSandboxGlobals removals
        g.set("luajava", LuaValue.NIL);
        g.set("io", LuaValue.NIL);
        g.set("load", LuaValue.NIL);
        g.set("loadfile", LuaValue.NIL);
        g.set("loadstring", LuaValue.NIL);
        g.set("dofile", LuaValue.NIL);
        g.set("require", LuaValue.NIL);
        g.set("package", LuaValue.NIL);
        g.set("debug", LuaValue.NIL);
        g.set("collectgarbage", LuaValue.NIL);
        LuaTable stringt = (LuaTable) g.get("string");
        stringt.set("dump", LuaValue.NIL);
        LuaTable os = (LuaTable) g.get("os");
        Set<String> keep = new HashSet<>(Arrays.asList("time", "date", "clock", "difftime"));
        LuaValue k0 = LuaValue.NIL;
        while (true) {
            Varargs n = os.next(k0);
            if (n.arg1().isnil()) break;
            k0 = n.arg1();
            if (!keep.contains(k0.tojstring())) os.set(k0, LuaValue.NIL);
        }

        registerApi(g);
        loadFixtures();

        String file = args[0];
        LuaValue chunk = g.load(new FileReader(file), file);
        try {
            LuaValue result = chunk.call();
            if (!result.isnil()) g.set("plugin", result);
            else g.set("plugin", g);
        } catch (LuaError e) {
            System.err.println("PLUGIN LOAD ERROR: " + e.getMessage());
            System.exit(1);
        }

        // resolve the plugin's UA preset against its id (registerUAPreset semantics)
        try {
            LuaValue f = g.get("getUserAgentPreset");
            if (f.isfunction()) {
                LuaValue r = f.call();
                String preset = r.tojstring();
                String ua = UA_PRESETS.get(preset);
                if (ua != null) UA = ua;
                else System.out.println("[WARN] invalid UA preset '" + preset + "' ignored");
            }
        } catch (Exception ignored) {
        }

        // metadata `charset` = default response encoding for this plugin (MiruTime semantics)
        try {
            LuaValue cs = g.get("charset");
            if (cs.isstring() && !cs.tojstring().isEmpty()) {
                META_CHARSET = Charset.forName(cs.tojstring());
                System.out.println("[META] charset=" + cs.tojstring());
            }
        } catch (Exception ignored) {
        }

        java.io.File main = new java.io.File(args[1]);
        LuaValue test = g.load(new InputStreamReader(new java.io.FileInputStream(main)), main.getName());
        test.call();
        System.exit(0);
    }

    static void registerApi(Globals g) {
        // ── HTTP ──────────────────────────────────────────────────────────
        g.set("http_get", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a1, LuaValue a2) {
                String url = a1.checkjstring();
                if (REQUEST_LOG) System.err.println("[REQ] GET " + url);
                String fx = fixtureFor(url);
                if (fx != null) return fixtureTable(fx);
                Config cfg = Config.parse(a2);
                if (cfg.methodError != null) throw new LuaError(cfg.methodError);
                Map<String, String> headers = defaultHeaders(url);
                headers.putAll(cfg.headers);
                if ("HEAD".equals(cfg.method)) headers.put("Cache-Control", "no-cache");
                try {
                    HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(url));
                    if (cfg.timeoutMs > 0) b.timeout(Duration.ofMillis(cfg.timeoutMs));
                    else b.timeout(Duration.ofSeconds(60));
                    if ("HEAD".equals(cfg.method)) b.method("HEAD", HttpRequest.BodyPublishers.noBody());
                    else b.GET();
                    headers.forEach(b::header);
                    HttpClient c = cfg.followRedirects ? FOLLOW : NOFOLLOW;
                    HttpResponse<byte[]> resp = c.send(b.build(), HttpResponse.BodyHandlers.ofByteArray());
                    String body = ("HEAD".equals(cfg.method)) ? "" : new String(resp.body(), cfg.charset);
                    boolean success = resp.statusCode() >= 200 && ("HEAD".equals(cfg.method) ? resp.statusCode() < 400 : resp.statusCode() < 300);
                    return responseTable(success, body, resp.statusCode(), resp.headers());
                } catch (Exception e) {
                    return failTable(String.valueOf(e.getMessage()));
                }
            }
        });

        g.set("http_post", new ThreeArgFunction() {
            @Override
            public LuaValue call(LuaValue a1, LuaValue a2, LuaValue a3) {
                String url = a1.checkjstring();
                String body = a2.checkjstring();
                Map<String, String> headers = defaultHeaders(url);
                String contentType = (body.startsWith("{") || body.startsWith("[")) ?
                        "application/json" : "application/x-www-form-urlencoded";
                Charset charset = META_CHARSET;
                if (a3.istable()) {
                    LuaTable cfg = a3.checktable();
                    LuaTable h = cfg.get("headers").opttable(new LuaTable());
                    LuaValue k = LuaValue.NIL;
                    while (true) {
                        Varargs n = h.next(k);
                        if (n.arg1().isnil()) break;
                        k = n.arg1();
                        String key = k.tojstring();
                        String val = n.arg(2).tojstring();
                        if (key.equalsIgnoreCase("content-type")) contentType = val;
                        else headers.put(key, val);
                    }
                    LuaValue cs = cfg.get("charset");
                    if (cs.isstring()) charset = Charset.forName(cs.tojstring());
                }
                headers.put("Content-Type", contentType);
                try {
                    HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(url))
                            .timeout(Duration.ofSeconds(60))
                            .POST(HttpRequest.BodyPublishers.ofByteArray(body.getBytes(charset)));
                    headers.forEach(b::header);
                    HttpResponse<byte[]> resp = FOLLOW.send(b.build(), HttpResponse.BodyHandlers.ofByteArray());
                    String respBody = new String(resp.body(), charset);
                    return responseTable(resp.statusCode() >= 200 && resp.statusCode() < 300, respBody, resp.statusCode(), resp.headers());
                } catch (Exception e) {
                    return failTable(String.valueOf(e.getMessage()));
                }
            }
        });

        g.set("http_get_batch", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a1, LuaValue a2) {
                // validate before any network
                List<BatchItem> items = new ArrayList<>();
                LuaTable arr = a1.checktable();
                Config global = Config.parse(a2);
                if (global.methodError != null) throw new LuaError(global.methodError);
                for (int i = 1; i <= arr.length(); i++) {
                    LuaValue e = arr.get(i);
                    if (e.isstring()) {
                        items.add(new BatchItem(e.tojstring(), new LinkedHashMap<>(), global.charset, global.timeoutMs,
                                global.method, global.followRedirects, global.binary));
                    } else if (e.istable()) {
                        LuaTable t = e.checktable();
                        LuaValue u = t.get("url");
                        if (u.isnil()) throw new LuaError("http_get_batch: element " + i + " has no url");
                        Config one = Config.parse(e);
                        if (one.methodError != null) throw new LuaError(one.methodError);
                        Map<String, String> hh = new LinkedHashMap<>(global.headers);
                        hh.putAll(one.headers);
                        int to = one.timeoutMs > 0 ? one.timeoutMs : global.timeoutMs;
                        String m = !one.method.equals("GET") ? one.method : global.method;
                        boolean fr = (e.get("followRedirects").isnil() && a2.isnil()) ? global.followRedirects
                                : (one.followRedirectsSet ? one.followRedirects : global.followRedirects);
                        Charset cs = !one.charset.equals(java.nio.charset.StandardCharsets.UTF_8) ? one.charset : global.charset;
                        items.add(new BatchItem(u.tojstring(), hh, cs, to, m, fr, one.binary || global.binary));
                    } else {
                        throw new LuaError("http_get_batch: element " + i + " is neither string nor table");
                    }
                }
                ExecutorService pool = Executors.newFixedThreadPool(Math.min(items.size(), 8));
                try {
                    List<Future<LuaTable>> futures = new ArrayList<>();
                    for (BatchItem it : items) futures.add(pool.submit(() -> batchFetch(it)));
                    LuaTable out = new LuaTable();
                    for (int i = 0; i < futures.size(); i++) out.set(i + 1, futures.get(i).get());
                    return out;
                } catch (Exception e) {
                    throw new LuaError("http_get_batch: " + e.getMessage());
                } finally {
                    pool.shutdownNow();
                }
            }
        });

        // ── Preferences / storage ─────────────────────────────────────────
        g.set("get_preference", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(prefs.getOrDefault(a.checkjstring(), ""));
            }
        });
        g.set("set_preference", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                prefs.put(a.checkjstring(), b.tojstring());
                return LuaValue.NIL;
            }
        });
        g.set("get_cookies", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return new LuaTable();
            }
        });
        g.set("set_cookies", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                return LuaValue.NIL;
            }
        });
        g.set("get_localStorage", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                return LuaValue.NIL;
            }
        });
        g.set("show_error", new ThreeArgFunction() {
            @Override
            public LuaValue call(LuaValue title, LuaValue message, LuaValue authUrl) {
                // v1.5.0 engine contract: 3rd arg = authUrl (Open-login gateway button)
                String a = authUrl.optjstring("");
                lastShowError = title.tojstring() + ": " + message.tojstring()
                    + (a.isEmpty() ? "" : " [authUrl=" + a + "]");
                System.out.println("[SHOW_ERROR] " + lastShowError + (a.isEmpty() ? "" : " [authUrl=" + a + "]"));
                return LuaValue.NIL;
            }
        });

        // ── JSON (Gson) ──────────────────────────────────────────────────
        g.set("json_parse", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                try {
                    JsonElement el = JsonParser.parseString(a.checkjstring());
                    return jsonToLua(el);
                } catch (Exception e) {
                    return LuaValue.NIL;
                }
            }
        });
        g.set("json_stringify", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                try {
                    return LuaValue.valueOf(gson.toJson(luaToJson(a)));
                } catch (Exception e) {
                    return LuaValue.NIL;
                }
            }
        });

        // ── HTML (Jsoup) ─────────────────────────────────────────────────
        g.set("html_parse", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                Document doc = Jsoup.parse(a.checkjstring());
                LuaTable t = new LuaTable();
                t.set("text", doc.text());
                t.set("html", doc.html());
                t.set("title", doc.title());
                t.set("body", doc.body() != null ? LuaValue.valueOf(doc.body().html()) : LuaValue.NIL);
                return t;
            }
        });
        g.set("html_select", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                Elements els;
                if (a.isuserdata(Element.class)) {
                    els = ((Element) a.touserdata()).select(b.checkjstring());
                } else {
                    els = Jsoup.parse(a.checkjstring()).select(b.checkjstring());
                }
                LuaTable out = new LuaTable();
                for (Element e : els) out.set(out.length() + 1, elementToTable(e));
                return out;
            }
        });
        g.set("html_select_first", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                Element el;
                if (a.isuserdata(Element.class)) {
                    el = ((Element) a.touserdata()).selectFirst(b.checkjstring());
                } else {
                    el = Jsoup.parse(a.checkjstring()).selectFirst(b.checkjstring());
                }
                return el != null ? elementToTable(el) : LuaValue.NIL;
            }
        });
        g.set("html_attr", new ThreeArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b, LuaValue c) {
                try {
                    Element el;
                    if (a.isuserdata(Element.class)) {
                        el = ((Element) a.touserdata()).selectFirst(b.checkjstring());
                    } else {
                        el = Jsoup.parse(a.checkjstring()).selectFirst(b.checkjstring());
                    }
                    if (el == null) return LuaValue.valueOf("");
                    String attr = c.checkjstring();
                    String val = el.hasAttr(attr) ? el.attr(attr) : el.absUrl(attr);
                    return LuaValue.valueOf(val != null ? val : "");
                } catch (Exception e) {
                    return LuaValue.valueOf("");
                }
            }
        });
        g.set("html_text", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                Element root;
                if (a.isuserdata(Element.class)) {
                    root = (Element) a.touserdata();
                } else {
                    root = Jsoup.parseBodyFragment(a.checkjstring()).body();
                }
                String s = extractText(root);
                return LuaValue.valueOf(s);
            }
        });
        g.set("html_remove", new VarArgFunction() {
            @Override
            public Varargs invoke(Varargs args) {
                try {
                    String html = args.arg(1).checkjstring();
                    Document doc = Jsoup.parse(html);
                    for (int i = 2; i <= args.narg(); i++) {
                        if (args.arg(i).isstring()) {
                            doc.select(args.arg(i).tojstring()).remove();
                        }
                    }
                    return LuaValue.valueOf(doc.html());
                } catch (Exception e) {
                    return args.arg(1);
                }
            }
        });

        // ── URL / strings ────────────────────────────────────────────────
        g.set("url_encode", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(java.net.URLEncoder.encode(a.checkjstring(),
                        java.nio.charset.StandardCharsets.UTF_8).replace("+", "%20"));
            }
        });
        g.set("url_encode_charset", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                try {
                    return LuaValue.valueOf(java.net.URLEncoder.encode(a.checkjstring(),
                            java.nio.charset.Charset.forName(b.checkjstring())).replace("+", "%20"));
                } catch (Exception e) {
                    return url_encode(a);
                }
            }
            private LuaValue url_encode(LuaValue a) {
                return LuaValue.valueOf(java.net.URLEncoder.encode(a.checkjstring(),
                        java.nio.charset.StandardCharsets.UTF_8).replace("+", "%20"));
            }
        });
        g.set("url_resolve", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                try {
                    return LuaValue.valueOf(java.net.URI.create(a.checkjstring())
                            .resolve(b.checkjstring()).toString());
                } catch (Exception e) {
                    return LuaValue.valueOf(b.checkjstring());
                }
            }
        });
        g.set("regex_match", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                try {
                    java.util.regex.Matcher m = java.util.regex.Pattern.compile(b.checkjstring())
                            .matcher(a.checkjstring());
                    LuaTable t = new LuaTable();
                    if (m.find()) {
                        t.set(1, m.group());
                        for (int i = 1; i <= m.groupCount(); i++) t.set(i + 1, m.group(i));
                    }
                    return t;
                } catch (Exception e) {
                    return new LuaTable();
                }
            }
        });
        g.set("regex_replace", new ThreeArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b, LuaValue c) {
                try {
                    return LuaValue.valueOf(java.util.regex.Pattern.compile(b.checkjstring())
                            .matcher(a.checkjstring()).replaceAll(c.checkjstring()));
                } catch (Exception e) {
                    return a;
                }
            }
        });
        g.set("string_normalize", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(java.text.Normalizer.normalize(a.checkjstring(),
                        java.text.Normalizer.Form.NFKC));
            }
        });
        g.set("string_split", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                String[] parts = a.checkjstring().split(java.util.regex.Pattern.quote(b.checkjstring()), -1);
                LuaTable t = new LuaTable();
                for (String p : parts) t.set(t.length() + 1, p);
                return t;
            }
        });
        g.set("string_trim", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(a.checkjstring().trim());
            }
        });
        g.set("string_starts_with", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                return LuaValue.valueOf(a.checkjstring().startsWith(b.checkjstring()));
            }
        });
        g.set("string_ends_with", new TwoArgFunction() {
            @Override
            public LuaValue call(LuaValue a, LuaValue b) {
                return LuaValue.valueOf(a.checkjstring().endsWith(b.checkjstring()));
            }
        });
        g.set("string_clean", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                String s = java.text.Normalizer.normalize(a.checkjstring(), java.text.Normalizer.Form.NFKC);
                s = s.replaceAll("\\s+", " ").trim();
                return LuaValue.valueOf(s);
            }
        });
        g.set("unescape_unicode", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                String s = a.checkjstring();
                StringBuilder sb = new StringBuilder();
                java.util.regex.Matcher m = java.util.regex.Pattern.compile("\\\\u([0-9a-fA-F]{4})").matcher(s);
                int last = 0;
                while (m.find()) {
                    sb.append(s, last, m.start());
                    sb.append((char) Integer.parseInt(m.group(1), 16));
                    last = m.end();
                }
                sb.append(s.substring(last));
                return LuaValue.valueOf(sb.toString());
            }
        });
        g.set("base64_decode", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                try {
                    return LuaValue.valueOf(new String(Base64.getDecoder().decode(a.checkjstring()),
                            java.nio.charset.StandardCharsets.UTF_8));
                } catch (Exception e) {
                    return LuaValue.NIL;
                }
            }
        });
        g.set("base64_encode", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                return LuaValue.valueOf(Base64.getEncoder().encodeToString(
                        a.checkjstring().getBytes(java.nio.charset.StandardCharsets.UTF_8)));
            }
        });
        g.set("sleep", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                try {
                    Thread.sleep(Math.max(0, (long) a.optdouble(500)));
                } catch (InterruptedException ignored) {
                }
                return LuaValue.NIL;
            }
        });
        g.set("os_time", new ZeroArgFunction() {
            @Override
            public LuaValue call() {
                return LuaValue.valueOf(System.currentTimeMillis());
            }
        });
        // test-inspection helpers: read/clear the captured show_error state
        g.set("miru_last_error", new ZeroArgFunction() {
            @Override public LuaValue call() {
                return lastShowError == null ? LuaValue.NIL : LuaValue.valueOf(lastShowError);
            }
        });
        g.set("miru_reset_error", new ZeroArgFunction() {
            @Override public LuaValue call() { lastShowError = null; return LuaValue.NIL; }
        });
        g.set("log_info", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                System.out.println("[INFO] " + a.tojstring());
                return LuaValue.NIL;
            }
        });
        g.set("log_error", new OneArgFunction() {
            @Override
            public LuaValue call(LuaValue a) {
                System.out.println("[ERROR] " + a.tojstring());
                return LuaValue.NIL;
            }
        });
    }

    // ── helpers ───────────────────────────────────────────────────────────

    static Map<String, String> defaultHeaders(String url) {
        Map<String, String> h = new LinkedHashMap<>();
        h.put("User-Agent", UA);
        h.put("Referer", origin(url));
        h.put("Accept-Language", "en-US,en;q=0.9");
        return h;
    }

    static String origin(String url) {
        try {
            URI u = URI.create(url);
            return u.getScheme() + "://" + u.getHost() + "/";
        } catch (Exception e) {
            return "";
        }
    }

    static LuaTable failTable(String msg) {
        LuaTable t = new LuaTable();
        t.set("success", LuaValue.FALSE);
        t.set("body", LuaValue.valueOf(msg));
        t.set("code", LuaValue.valueOf(-1));
        t.set("headers", new LuaTable());
        return t;
    }

    static LuaTable responseTable(boolean success, String body, int code, HttpHeaders hh) {
        LuaTable t = new LuaTable();
        t.set("success", LuaValue.valueOf(success));
        t.set("body", LuaValue.valueOf(body));
        t.set("code", LuaValue.valueOf(code));
        LuaTable hdrs = new LuaTable();
        Map<String, List<String>> map = hh.map();
        for (Map.Entry<String, List<String>> e : map.entrySet()) {
            String name = e.getKey() == null ? "" : e.getKey().toLowerCase(Locale.ROOT);
            LuaTable vals = new LuaTable();
            int i = 1;
            if (e.getValue() != null) {
                for (String v : e.getValue()) {
                    if (v != null) vals.set(i++, v);
                }
            }
            hdrs.set(name, vals);
        }
        t.set("headers", hdrs);
        return t;
    }

    static LuaTable fixtureTable(String body) {
        LuaTable t = new LuaTable();
        t.set("success", LuaValue.TRUE);
        t.set("body", LuaValue.valueOf(body));
        t.set("code", LuaValue.valueOf(200));
        t.set("headers", new LuaTable());
        return t;
    }

    static LuaTable batchFetch(BatchItem it) {
        try {
            if (REQUEST_LOG) System.err.println("[REQ] BATCH " + it.url);
            String fx = fixtureFor(it.url);
            if (fx != null) return fixtureTable(fx);
            Map<String, String> headers = defaultHeaders(it.url);
            headers.putAll(it.headers);
            if ("HEAD".equals(it.method)) headers.put("Cache-Control", "no-cache");
            HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(it.url));
            b.timeout(it.timeoutMs > 0 ? Duration.ofMillis(it.timeoutMs) : Duration.ofSeconds(60));
            if ("HEAD".equals(it.method)) b.method("HEAD", HttpRequest.BodyPublishers.noBody());
            else b.GET();
            headers.forEach(b::header);
            HttpClient c = it.followRedirects ? FOLLOW : NOFOLLOW;
            HttpResponse<byte[]> resp = c.send(b.build(), HttpResponse.BodyHandlers.ofByteArray());
            String body = ("HEAD".equals(it.method)) ? "" : new String(resp.body(), it.charset);
            boolean success = resp.statusCode() >= 200 && ("HEAD".equals(it.method) ? resp.statusCode() < 400 : resp.statusCode() < 300);
            return responseTable(success, body, resp.statusCode(), resp.headers());
        } catch (Exception e) {
            return failTable(String.valueOf(e.getMessage()));
        }
    }

    // faithful MiruTime TextExtractor approximation: <p>/<hr> -> \n\n, <br> -> \n
    static String extractText(Element el) {
        StringBuilder sb = new StringBuilder();
        for (org.jsoup.nodes.Node n : el.childNodes()) {
            if (n instanceof TextNode) {
                sb.append(((TextNode) n).getWholeText());
            } else if (n instanceof Element) {
                Element e = (Element) n;
                String tag = e.tagName();
                if (tag.equals("br")) {
                    sb.append("\n");
                } else if (tag.equals("hr")) {
                    sb.append("\n\n");
                } else if (tag.equals("p") || tag.equals("div")) {
                    sb.append("\n\n").append(extractText(e));
                } else {
                    sb.append(extractText(e));
                }
            }
        }
        return sb.toString();
    }

    static LuaTable elementToTable(Element el) {
        LuaTable t = new LuaTable();
        t.set("text", el.text());
        t.set("html", el.html());
        String href = el.hasAttr("href") ? el.attr("href") : "";
        if (href.isEmpty() && el.hasAttr("abs:href")) href = el.absUrl("href");
        t.set("href", href);
        String src = el.hasAttr("src") ? el.attr("src") : "";
        if (src.isEmpty()) src = el.absUrl("src");
        t.set("src", src);
        t.set("title", el.attr("title"));
        t.set("class", el.className());
        t.set("id", el.id());
        t.set("__element", new LuaUserdata(el));
        return t;
    }

    static LuaValue jsonToLua(JsonElement el) {
        if (el == null || el.isJsonNull()) return LuaValue.NIL;
        if (el.isJsonPrimitive()) {
            JsonPrimitive p = el.getAsJsonPrimitive();
            if (p.isBoolean()) return LuaValue.valueOf(p.getAsBoolean());
            if (p.isNumber()) {
                double d = p.getAsDouble();
                if (d == Math.floor(d) && !Double.isInfinite(d) && Math.abs(d) < 1e15) {
                    return LuaValue.valueOf((long) d);
                }
                return LuaValue.valueOf(d);
            }
            return LuaValue.valueOf(p.getAsString());
        }
        if (el.isJsonArray()) {
            JsonArray arr = el.getAsJsonArray();
            LuaTable t = new LuaTable();
            for (int i = 0; i < arr.size(); i++) t.set(i + 1, jsonToLua(arr.get(i)));
            return t;
        }
        if (el.isJsonObject()) {
            JsonObject obj = el.getAsJsonObject();
            LuaTable t = new LuaTable();
            for (Map.Entry<String, JsonElement> e : obj.entrySet()) {
                t.set(e.getKey(), jsonToLua(e.getValue()));
            }
            return t;
        }
        return LuaValue.NIL;
    }

    static JsonElement luaToJson(LuaValue v) {
        if (v.isnil()) return JsonNull.INSTANCE;
        if (v.isboolean()) return new JsonPrimitive(v.toboolean());
        if (v.isnumber()) {
            double d = v.todouble();
            if (d == Math.floor(d) && Math.abs(d) < 1e15) return new JsonPrimitive((long) d);
            return new JsonPrimitive(d);
        }
        if (v.isstring()) return new JsonPrimitive(v.tojstring());
        if (v.istable()) {
            LuaTable t = v.checktable();
            if (t.length() > 0) {
                JsonArray arr = new JsonArray();
                for (int i = 1; i <= t.length(); i++) arr.add(luaToJson(t.get(i)));
                return arr;
            }
            JsonObject obj = new JsonObject();
            LuaValue k = LuaValue.NIL;
            while (true) {
                Varargs n = t.next(k);
                if (n.arg1().isnil()) break;
                k = n.arg1();
                obj.add(k.tojstring(), luaToJson(n.arg(2)));
            }
            return obj;
        }
        return JsonNull.INSTANCE;
    }

    // ── config parsing ────────────────────────────────────────────────────

    static class Config {
        Map<String, String> headers = new LinkedHashMap<>();
        Charset charset = META_CHARSET;
        int timeoutMs = 0;
        String method = "GET";
        boolean followRedirects = true;
        boolean followRedirectsSet = false;
        boolean binary = false;
        String methodError;

        static Config parse(LuaValue v) {
            Config c = new Config();
            if (!v.istable()) return c;
            LuaTable t = v.checktable();
            LuaTable h = t.get("headers").opttable(new LuaTable());
            LuaValue k = LuaValue.NIL;
            while (true) {
                Varargs n = h.next(k);
                if (n.arg1().isnil()) break;
                k = n.arg1();
                c.headers.put(k.tojstring(), n.arg(2).tojstring());
            }
            LuaValue cs = t.get("charset");
            if (cs.isstring()) {
                try {
                    c.charset = Charset.forName(cs.tojstring());
                } catch (Exception ignored) {
                }
            }
            LuaValue to = t.get("timeout");
            if (to.isnumber() && to.todouble() > 0) c.timeoutMs = (int) to.todouble();
            LuaValue m = t.get("method");
            if (m.isstring()) {
                String mm = m.tojstring().toUpperCase(Locale.ROOT);
                if (mm.equals("GET") || mm.equals("HEAD")) c.method = mm;
                else c.methodError = "http: method " + m.tojstring() + " not allowed: GET, HEAD";
            }
            LuaValue fr = t.get("followRedirects");
            if (!fr.isnil()) {
                c.followRedirects = fr.toboolean();
                c.followRedirectsSet = true;
            }
            LuaValue bi = t.get("binary");
            if (!bi.isnil()) c.binary = bi.toboolean();
            return c;
        }
    }

    static class BatchItem {
        final String url;
        final Map<String, String> headers;
        final Charset charset;
        final int timeoutMs;
        final String method;
        final boolean followRedirects;
        final boolean binary;

        BatchItem(String url, Map<String, String> headers, Charset charset, int timeoutMs,
                  String method, boolean followRedirects, boolean binary) {
            this.url = url;
            this.headers = headers;
            this.charset = charset;
            this.timeoutMs = timeoutMs;
            this.method = method;
            this.followRedirects = followRedirects;
            this.binary = binary;
        }
    }
}
