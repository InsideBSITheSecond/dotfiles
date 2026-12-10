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

    function test_source_urls() {
        compare(Wall.sourceUrl("wallhaven", "", 1, { atleast: "1920x1080", ratio: 1920 / 1080 }),
                "https://wallhaven.cc/api/v1/search?categories=111&purity=100&sorting=toplist&page=1&atleast=1920x1080&ratios=16x9")
        compare(Wall.sourceUrl("wallhaven", " dark forest ", 3, {}),
                "https://wallhaven.cc/api/v1/search?categories=111&purity=100&sorting=relevance&page=3&q=dark%20forest")
        compare(Wall.sourceUrl("konachan", "sky  clouds", 2),
                "https://konachan.net/post.json?limit=24&page=2&tags=sky%20clouds%20rating%3As")
        compare(Wall.sourceUrl("nope", "", 1), "")
        verify(Wall.source("konachan").search)
        compare(Wall.sources().map(s => s.id), ["wallhaven", "konachan", "github"])
    }

    function test_details() {
        compare(Wall.detailsUrl({ id: "wallhaven-9oe8yd" }), "https://wallhaven.cc/api/v1/w/9oe8yd")
        compare(Wall.detailsUrl({ id: "konachan-7" }), "")
        compare(Wall.parseDetails(JSON.stringify({ data: { tags: [{ name: "night" }, { name: "stars" }] } })),
                ["night", "stars"])
        compare(Wall.parseDetails("nope"), [])
        compare(Wall.humanSize(2814332), "2.7 MB"); compare(Wall.humanSize(500), "1 KB"); compare(Wall.humanSize(0), "")
    }

    function test_parse_wallhaven() {
        const r = Wall.parsePage("wallhaven", JSON.stringify({
            data: [{ id: "9oe8yd", path: "https://w.wallhaven.cc/full/9o/wallhaven-9oe8yd.jpg",
                     resolution: "3840x1634", dimension_x: 3840, dimension_y: 1634,
                     thumbs: { large: "https://th.wallhaven.cc/lg/9o/9oe8yd.jpg" } }, { id: "broken" }],
            meta: { last_page: 538 } }), 1)
        compare(r.items.length, 1); verify(r.more)
        compare(r.items[0].file, "wallhaven-9oe8yd.jpg")
        compare(r.items[0].width, 3840)
        compare(Wall.parsePage("wallhaven", "<html>rate limited</html>", 1).items, [])
    }

    function test_parse_konachan() {
        const k = Wall.parsePage("konachan", JSON.stringify([
            { id: 7, rating: "s", width: 3840, height: 2160, jpeg_url: "https://k/jpeg/x.jpg", sample_url: "https://k/s.jpg",
              tags: "clouds landscape  sky", author: "someone", score: 12, file_size: 900, jpeg_file_size: 400 },
            { id: 8, rating: "q", jpeg_url: "https://k/jpeg/y.jpg" }]), 1)
        compare(k.items.length, 1); compare(k.items[0].file, "konachan-7.jpg"); verify(!k.more)
        compare(k.items[0].preview, "https://k/s.jpg")
        compare(k.items[0].meta.tags, ["clouds", "landscape", "sky"])
        compare(k.items[0].meta.size, 400)
        compare(k.items[0].meta.page, "https://konachan.net/post/show/7")
    }

    function test_parse_github() {
        const tree = files => JSON.stringify({ tree: files.map(p => ({ path: p, type: "blob", size: 2048 }))
                                                   .concat([{ path: "anime", type: "tree" }]) })
        const out = "@@repo dharmx/walls\n" + tree(["anime/sky_girl.png", "nord/Road Trip.jpg", "README.md",
                                                     ".github/banner.png"])
                  + "\n@@repo xZepyx/WallBank\n" + tree(["images/lake.jpg", "preview.png"])
                  + "\n@@repo nobody/broken\n{not json\n"
        const all = Wall.parsePage("github", out, 1, "")
        // Repos interleaved; README, dot-folders and files outside `dir` left out.
        compare(all.items.map(i => i.id), ["github-dharmx/walls/anime/sky_girl.png",
                                           "github-xZepyx/WallBank/images/lake.jpg",
                                           "github-dharmx/walls/nord/Road Trip.jpg"])
        verify(!all.more)
        const road = all.items[2]
        compare(road.url, "https://raw.githubusercontent.com/dharmx/walls/HEAD/nord/Road%20Trip.jpg")
        compare(road.file, "github-walls_nord_Road_Trip.jpg")
        compare(road.meta.tags, ["walls", "nord"])
        compare(road.meta.size, 2048)
        verify(road.thumb.startsWith("https://wsrv.nl/?url=https%3A%2F%2Fraw.githubusercontent.com%2F"))
        compare(all.items[1].file, "github-WallBank_lake.jpg")   // the `dir` is not part of the name

        compare(Wall.parsePage("github", out, 1, "Sky").items.length, 1)
        compare(Wall.parsePage("github", out, 1, "road-trip nord").items.length, 1)
        compare(Wall.parsePage("github", out, 1, "wallbank").items[0].id, "github-xZepyx/WallBank/images/lake.jpg")
        compare(Wall.parsePage("github", out, 1, "mountain").items, [])
        compare(Wall.parsePage("github", "", 1, "").items, [])
    }

    function test_github_pages() {
        const files = []
        for (let i = 0; i < 30; i++) files.push({ path: "w" + i + ".png", type: "blob" })
        const out = "@@repo dharmx/walls\n" + JSON.stringify({ tree: files })
        const p1 = Wall.parsePage("github", out, 1, ""), p2 = Wall.parsePage("github", out, 2, "")
        compare(p1.items.length, 24); verify(p1.more)
        compare(p2.items.length, 6); verify(!p2.more)
    }

    function test_source_command() {
        const c = Wall.sourceCommand("wallhaven", "", 2, {}, "/c")
        compare(c[0], "curl"); verify(c[c.length - 1].startsWith("https://wallhaven.cc/api/v1/search?"))
        const g = Wall.sourceCommand("github", "x", 3, {}, "/c/online/")
        compare(g.slice(0, 2), ["sh", "-c"])
        compare(g.slice(3, 5), ["sh", "/c/online/github"])
        verify(g.indexOf("dharmx/walls") > 0 && g.indexOf("JaKooLit/Wallpaper-Bank") > 0)
    }

    function test_ratio() {
        compare(Wall.commonRatio(1920 / 1080), "16x9")
        compare(Wall.commonRatio(2560 / 1080), "21x9")
        compare(Wall.commonRatio(1.1), "")
        compare(Wall.ratioLabel(1920, 1080), "16:9")
        compare(Wall.ratioLabel(1000, 1100), "10:11")
        verify(Wall.fitsRatio({ width: 3840, height: 2160 }, 16 / 9))
        verify(!Wall.fitsRatio({ width: 3840, height: 1634 }, 16 / 9))
        verify(Wall.fitsRatio({ width: 0, height: 0 }, 16 / 9))
        verify(Wall.fitsRatio({ width: 10, height: 99 }, 0))
    }

    function test_cache_path_and_at_least() {
        compare(Wall.cachePath("/c/wall/", { file: "wallhaven-x.png" }), "/c/wall/wallhaven-x.png")
        compare(Wall.atLeast([{ width: 1920, height: 1080 }, { width: 2560, height: 1440 }]), "2560x1440")
        compare(Wall.atLeast([]), "")
    }

    function test_progress_parsing() {
        compare(Wall.curlProgress("####      14.8%"), 0.148)
        compare(Wall.curlProgress("## 3.5%\r#### 27.9%"), 0.279)
        compare(Wall.curlProgress("#=#=#"), -1)
        compare(Wall.wallfxProgress("@progress 0.42 tracing outline"), { value: 0.42, label: "tracing outline" })
        compare(Wall.wallfxProgress("@progress 3/9"), null)
        compare(Wall.wallfxProgress("Downloading model"), null)
    }
}
