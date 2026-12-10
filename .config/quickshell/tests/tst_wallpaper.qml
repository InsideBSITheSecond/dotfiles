import QtQuick
import QtTest
import "../lib/wallpaper.js" as Wall

TestCase {
    name: "Wallpaper"

    function test_is_image() {
        verify(Wall.isImage("a.png")); verify(Wall.isImage("B.JPG")); verify(Wall.isImage("c.jpeg"))
        verify(Wall.isImage("d.webp")); verify(!Wall.isImage("notes.txt")); verify(!Wall.isImage("png"))
        verify(Wall.isImage("girl.1920x1080.mp4.gif")); verify(!Wall.isImage("raws/girl.1920x1080.mp4"))
    }

    function test_images_in_find_output() {
        const out = "/w/b.png\n/w/raws/clip.mp4\n/v/A.gif\n\n/w/sub/c.jpg\n/w/b.png\n"
        compare(Wall.imagesIn(out), ["/v/A.gif", "/w/b.png", "/w/sub/c.jpg"])
        compare(Wall.imagesIn(""), [])
    }

    function test_cover_crop_wider_image_is_cropped_left_and_right() {
        const c = Wall.coverCrop(3840, 1080, 1920, 1080)   // 32:9 on 16:9
        fuzzyCompare(c.w, 0.5, 1e-9); fuzzyCompare(c.x, 0.25, 1e-9)
        compare(c.y, 0); compare(c.h, 1)
    }

    function test_cover_crop_taller_image_is_cropped_top_and_bottom() {
        const c = Wall.coverCrop(1080, 1920, 1920, 1080)
        compare(c.x, 0); compare(c.w, 1)
        fuzzyCompare(c.h, (1080 / 1920) / (1920 / 1080), 1e-9)
        fuzzyCompare(c.y + c.h / 2, 0.5, 1e-9)
    }

    function test_cover_crop_same_aspect_and_degenerate() {
        const c = Wall.coverCrop(2560, 1440, 1920, 1080)
        fuzzyCompare(c.w, 1, 1e-9); fuzzyCompare(c.h, 1, 1e-9)
        const z = Wall.coverCrop(0, 0, 1920, 1080)
        compare(z.w, 1); compare(z.h, 1)
    }

    function test_displayed_reads_first_image() {
        const q = "DP-2: 1920x1080, scale: 1, currently displaying: image: /home/u/Pictures/a b.png\n" +
                  "HDMI-A-1: 1920x1080, scale: 1, currently displaying: image: /home/u/c.png\n"
        compare(Wall.displayed(q), "/home/u/Pictures/a b.png")
        compare(Wall.displayed("DP-2: 1920x1080, scale: 1, currently displaying: color: 000000"), "")
        compare(Wall.displayed(""), "")
    }

    function test_pick_other_avoids_current() {
        const paths = ["/a", "/b", "/c"]
        compare(Wall.pickOther(paths, "/a", () => 0), "/b")
        compare(Wall.pickOther(paths, "/a", () => 0.999), "/c")
        compare(Wall.pickOther(["/a"], "/a", () => 0.5), "/a")
        compare(Wall.pickOther([], "/a", () => 0.5), "")
    }

    function test_search_url() {
        compare(Wall.searchUrl("", 1, "1920x1080"),
                "https://wallhaven.cc/api/v1/search?categories=111&purity=100&sorting=toplist&page=1&atleast=1920x1080")
        compare(Wall.searchUrl(" dark forest ", 3, ""),
                "https://wallhaven.cc/api/v1/search?categories=111&purity=100&sorting=relevance&page=3&q=dark%20forest")
        verify(Wall.searchUrl("a&b", 0).indexOf("page=1&q=a%26b") > 0)
    }

    function test_parse_search() {
        const json = JSON.stringify({
            data: [
                { id: "9oe8yd", path: "https://w.wallhaven.cc/full/9o/wallhaven-9oe8yd.jpg", resolution: "3840x1634",
                  thumbs: { large: "https://th.wallhaven.cc/lg/9o/9oe8yd.jpg", small: "s" } },
                { id: "broken" },
            ],
            meta: { current_page: 1, last_page: 538 },
        })
        const r = Wall.parseSearch(json)
        compare(r.lastPage, 538)
        compare(r.items.length, 1)
        compare(r.items[0].file, "wallhaven-9oe8yd.jpg")
        compare(r.items[0].thumb, "https://th.wallhaven.cc/lg/9o/9oe8yd.jpg")
        compare(r.items[0].resolution, "3840x1634")
        compare(Wall.parseSearch("<html>rate limited</html>").items, [])
        compare(Wall.parseSearch("").lastPage, 0)
    }

    function test_cache_path_and_at_least() {
        compare(Wall.cachePath("/c/wall/", { file: "wallhaven-x.png" }), "/c/wall/wallhaven-x.png")
        compare(Wall.atLeast([{ width: 1920, height: 1080 }, { width: 2560, height: 1440 }]), "2560x1440")
        compare(Wall.atLeast([]), "")
    }
}
