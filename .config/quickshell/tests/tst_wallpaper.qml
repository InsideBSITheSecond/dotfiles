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
}
