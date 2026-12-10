import QtQuick
import QtTest
import "../lib/media.js" as Media

TestCase {
    name: "Media"

    function test_format_time() {
        compare(Media.formatTime(0), "0:00")
        compare(Media.formatTime(65.9), "1:05")
        compare(Media.formatTime(3725), "1:02:05")
        compare(Media.formatTime(-3), "0:00")
        compare(Media.formatTime(undefined), "0:00")
    }

    function test_track_label() {
        compare(Media.trackLabel("Song", "Band"), "Song — Band")
        compare(Media.trackLabel(" Song ", ""), "Song")
        compare(Media.trackLabel("", "Band"), "Band")
        compare(Media.trackLabel("", "", "mpd"), "mpd")
    }

    function test_progress() {
        compare(Media.progress(30, 120), 0.25)
        compare(Media.progress(30, 0), 0)
        compare(Media.progress(200, 120), 1)
        compare(Media.progress(30, 9.2e12), 0)
    }

    function test_has_length_rejects_live_stream_sentinels() {
        verify(Media.hasLength(36000))
        verify(!Media.hasLength(0))
        verify(!Media.hasLength(9223372036854.775))
        verify(!Media.hasLength(undefined))
    }
}
