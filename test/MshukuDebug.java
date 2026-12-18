import org.luaj.vm2.*;
import org.luaj.vm2.lib.jse.JsePlatform;
import java.io.FileReader;

/** Debug: dump actual plugin outputs under the mock rules. Same package → statics accessible. */
public class MshukuDebug {
    public static void main(String[] args) throws Exception {
        MshukuTest.mock("/api/book/detail?bid=1051238230", "detail_1051238230.json");
        MshukuTest.mock("/api/book/chapter-list?bid=1051238230", "chlist_1051238230.json");
        MshukuTest.mock("/api/book/read?bid=1051238230&cid=120", "read_c120.json");
        MshukuTest.mock("/api/book/read?bid=1051238230&cid=2", "read_c2.json");
        MshukuTest.mock("columnId=553428&pageIndex=1&", "rank_553428_p1.json");

        Globals g = MshukuTest.createSandbox();
        MshukuTest.registerApi(g);
        g.load(new FileReader(MshukuTest.PLUGIN), "mshuku.lua").call();

        LuaValue v = g.get("getBookDescription").call(LuaValue.valueOf("https://mshuku.read.qq.com/detail/1051238230"));
        System.out.println("---- DESCRIPTION ----");
        System.out.println(v.tojstring());
        System.out.println("---- END ----");
        LuaTable chs = g.get("getChapterList").call(LuaValue.valueOf("https://mshuku.read.qq.com/detail/1051238230")).checktable();
        for (int i = 94; i <= 97; i++) {
            System.out.println("table idx " + i + ": " + chs.get(i).checktable().get("title").tojstring());
        }
        LuaValue w = g.get("getBookRating").call(LuaValue.valueOf("https://mshuku.read.qq.com/detail/1051238230"));
        System.out.println("rating: " + w);
    }
}
