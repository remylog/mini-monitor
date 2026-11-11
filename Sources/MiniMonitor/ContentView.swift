import SwiftUI

struct ContentView: View {
    @StateObject private var m = SystemMonitor()

    /// この幅以上になったら2列レイアウトに切り替える
    private let twoColumnThreshold: CGFloat = 700

    var body: some View {
        ZStack {
            VisualEffect().ignoresSafeArea()
            GeometryReader { geo in
                ScrollView(showsIndicators: false) {
                    Group {
                        if geo.size.width >= twoColumnThreshold {
                            HStack(alignment: .top, spacing: 14) {
                                VStack(spacing: 14) { TopAppsCard(apps: m.apps); memoryCard; diskCard }
                                VStack(spacing: 14) { cpuCard; gpuCard; networkCard }
                            }
                        } else {
                            VStack(spacing: 14) {
                                TopAppsCard(apps: m.apps)
                                cpuCard
                                memoryCard
                                gpuCard
                                networkCard
                                diskCard
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 40)
                    .padding(.bottom, 18)
                    .frame(width: geo.size.width)
                }
            }
            .ignoresSafeArea(.container, edges: .top)
        }
    }

    // MARK: CPU
    private var cpuCard: some View {
        Card(symbol: "cpu", tint: .blue, title: "CPU",
             subtitle: "ユーザー \(Fmt.percent(m.cpu.user)) ・ システム \(Fmt.percent(m.cpu.system))",
             value: Fmt.percent(m.cpu.total)) {
            HistoryChart(values: m.cpuHistory, color: .blue)
            if !m.cpu.cores.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("コアごとの使用率 (\(m.cpu.cores.count) コア)")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    CoreBars(cores: m.cpu.cores, tint: .blue)
                }
            }
        }
    }

    // MARK: Memory
    private var memoryCard: some View {
        let mem = m.memory
        let total = Double(mem.total)
        let swapFrac = m.swap.total > 0 ? Double(m.swap.used) / Double(m.swap.total) : 0
        let swapPeak = max(Double(m.swap.total), Double(m.swap.used), 1)
        let segs = [
            Segment(name: "アプリ", color: .blue, value: Double(mem.app)),
            Segment(name: "確保済み", color: .orange, value: Double(mem.wired)),
            Segment(name: "圧縮", color: .purple, value: Double(mem.compressed)),
            Segment(name: "キャッシュ", color: .green, value: Double(mem.cached)),
        ]
        let pressure: (String, Color) = {
            switch mem.pressure {
            case 4: return ("危険", .red)
            case 2: return ("注意", .yellow)
            default: return ("正常", .green)
            }
        }()
        return Card(symbol: "memorychip", tint: .green, title: "メモリ",
                    subtitle: "合計 \(Fmt.bytes(mem.total))",
                    value: Fmt.bytes(mem.used)) {
            HistoryChart(values: m.memHistory, color: .green)
            VStack(spacing: 10) {
                SegmentBar(segments: segs, total: total)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 6) {
                    ForEach(segs) { s in LegendItem(color: s.color, name: s.name, value: Fmt.bytes(UInt64(s.value))) }
                    LegendItem(color: Color.primary.opacity(0.2), name: "空き", value: Fmt.bytes(mem.free))
                }
                HStack {
                    Text("メモリプレッシャー").font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    HStack(spacing: 5) {
                        Circle().fill(pressure.1).frame(width: 8, height: 8)
                        Text(pressure.0).font(.system(size: 11, weight: .medium))
                    }
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(Capsule().fill(pressure.1.opacity(0.15)))
                }

                Divider().opacity(0.5)

                VStack(spacing: 6) {
                    HStack {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(.orange)
                        Text("スワップ").font(.system(size: 11, weight: .semibold))
                        Spacer()
                        Text(swapFrac > 0 || m.swap.total > 0
                             ? "\(Fmt.bytes(m.swap.used)) / \(Fmt.bytes(m.swap.total))"
                             : "未使用")
                            .font(.system(size: 11, weight: .medium)).monospacedDigit()
                    }
                    LinearMeter(fraction: swapFrac, tint: .orange)
                    HistoryChart(values: m.swapHistory, color: .orange, maxValue: swapPeak, height: 44)
                }
            }
        }
    }

    // MARK: GPU
    private var gpuCard: some View {
        Card(symbol: "display", tint: .purple, title: "GPU",
             subtitle: m.gpu.available ? m.gpu.name : "情報を取得できません",
             value: m.gpu.available ? Fmt.percent(m.gpu.utilization) : "–") {
            HistoryChart(values: m.gpuHistory, color: .purple)
        }
    }

    // MARK: Network
    private var networkCard: some View {
        Card(symbol: "network", tint: .pink, title: "ネットワーク",
             subtitle: "↓ 受信  ↑ 送信",
             value: Fmt.rate(m.netDown + m.netUp)) {
            DualChart(down: m.downHistory, up: m.upHistory)
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(.pink)
                    Text(Fmt.rate(m.netDown)).monospacedDigit()
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.circle.fill").foregroundStyle(.orange)
                    Text(Fmt.rate(m.netUp)).monospacedDigit()
                }
            }
            .font(.system(size: 12, weight: .medium))
        }
    }

    // MARK: Disk
    private var diskCard: some View {
        let d = m.disk
        let frac = d.total > 0 ? Double(d.used) / Double(d.total) : 0
        return Card(symbol: "internaldrive", tint: .teal, title: "ストレージ",
                    subtitle: "合計 \(Fmt.bytes(d.total))",
                    value: Fmt.percent(frac * 100)) {
            VStack(spacing: 6) {
                LinearMeter(fraction: frac, tint: .teal)
                HStack {
                    Text("使用済み \(Fmt.bytes(d.used))").font(.system(size: 11)).foregroundStyle(.secondary)
                    Spacer()
                    Text("空き \(Fmt.bytes(d.available))").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
    }
}
