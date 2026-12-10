import QtQuick
import QtTest
import "../lib/stats.js" as Stats

TestCase {
    name: "SystemStats"

    function test_cpu_percent_from_two_samples() {
        const a = Stats.cpuSample("cpu  100 0 100 700 100 0 0 0 0 0\ncpu0 ...")
        compare(a.total, 1000); compare(a.idle, 800)
        const b = Stats.cpuSample("cpu  150 0 150 1000 200 0 0 0 0 0")
        compare(Stats.cpuPercent(a, b), 100 * (1 - 400 / 500))
        compare(Stats.cpuPercent(null, b), null)
        compare(Stats.cpuPercent(b, b), null)
    }

    function test_memory_and_swap() {
        const m = Stats.memory("MemTotal:       1000 kB\nMemFree: 1 kB\nMemAvailable:    250 kB\nSwapTotal:  200 kB\nSwapFree:   150 kB\n")
        compare(m.memPct, 75); compare(m.swapPct, 25); compare(m.swapTotalKb, 200)
        const noSwap = Stats.memory("MemTotal: 100 kB\nMemAvailable: 100 kB\nSwapTotal: 0 kB\nSwapFree: 0 kB")
        compare(noSwap.swapPct, 0); compare(noSwap.swapTotalKb, 0)
    }

    function test_default_interface_from_route_table() {
        const route = "Iface\tDestination\tGateway \tFlags\n" +
                      "enp13s0\t0001A8C0\t00000000\t0001\n" +
                      "enp13s0\t00000000\t0101A8C0\t0003\n"
        compare(Stats.defaultInterface(route), "enp13s0")
        compare(Stats.defaultInterface("Iface\tDestination\n"), "")
    }

    function test_rate_ignores_first_reading_and_resets() {
        compare(Stats.rate(null, 5000, 1), 0)
        compare(Stats.rate(1000, 3000, 2), 1000)
        compare(Stats.rate(9000, 100, 1), 0)
    }

    function test_disk_used_percent_for_mount() {
        const df = "Filesystem 1-blocks Used Available Capacity Mounted on\n" +
                   "/dev/nvme0n1p2 1000 370 630 37% /\n" +
                   "/dev/nvme0n1p1 100 50 50 50% /boot\n"
        compare(Stats.diskUsedPercent(df, "/"), 37)
        compare(Stats.diskUsedPercent(df, "/boot"), 50)
        compare(Stats.diskUsedPercent(df, "/home"), null)
    }

    function test_uptime() {
        compare(Stats.uptimeSeconds("3725.42 12000.00\n"), 3725.42)
        compare(Stats.uptimeSeconds("garbage"), null)
        compare(Stats.formatUptime(725), "12m")
        compare(Stats.formatUptime(3725.42), "1h 02m")
        compare(Stats.formatUptime(2 * 86400 + 3 * 3600 + 59), "2d 3h")
    }

    function test_padded() {
        compare(Stats.padded("7%", 4), "7%  ")
        compare(Stats.padded("100%", 3), "100%")
    }

    function test_format_rate() {
        compare(Stats.formatRate(512), "512B/s")
        compare(Stats.formatRate(2048), "2KiB/s")
        compare(Stats.formatRate(3 * 1024 * 1024), "3.00MiB/s")
    }
}
