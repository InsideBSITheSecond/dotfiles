import QtQuick
import QtTest
import "../lib/media.js" as Media

TestCase {
    name: "Media"

    readonly property var mpd:     ({ dbusName: "org.mpris.MediaPlayer2.mpd", isPlaying: false })
    readonly property var browser: ({ dbusName: "org.mpris.MediaPlayer2.firefox", isPlaying: true })

    function test_pick_prefers_focus_then_playing_then_first() {
        compare(Media.pickPlayer([mpd, browser], "org.mpris.MediaPlayer2.mpd"), mpd)
        compare(Media.pickPlayer([mpd, browser], ""), browser)
        compare(Media.pickPlayer([mpd, browser], "gone"), browser)
        compare(Media.pickPlayer([mpd], "gone"), mpd)
        compare(Media.pickPlayer([], ""), null)
        compare(Media.pickPlayer(null, ""), null)
    }

    function test_next_player_wraps_both_ways() {
        compare(Media.nextPlayer([mpd, browser], mpd, 1), browser)
        compare(Media.nextPlayer([mpd, browser], browser, 1), mpd)
        compare(Media.nextPlayer([mpd, browser], mpd, -1), browser)
        compare(Media.nextPlayer([], mpd, 1), null)
    }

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
