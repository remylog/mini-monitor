import SwiftUI
import Charts
import AppKit

// MARK: - Window background (translucent, like Apple's sidebars)

struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .underWindowBackground
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Card

struct Card<Content: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let value: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(LinearGradient(colors: [tint.opacity(0.95), tint.opacity(0.65)],
                                                 startPoint: .top, endPoint: .bottom))
                    )
                    .shadow(color: tint.opacity(0.35), radius: 4, y: 2)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 6)
                Text(value)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .contentTransition(.numericText())
            }
            content
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }
}

// MARK: - Charts

struct HistoryChart: View {
    let values: [Double]
    let color: Color
    var maxValue: Double = 100
    var height: CGFloat = 78

    var body: some View {
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                AreaMark(x: .value("t", i), y: .value("v", v))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [color.opacity(0.45), color.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("t", i), y: .value("v", v))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
        .chartXScale(domain: 0...max(1, values.count - 1))
        .chartYScale(domain: 0...max(maxValue, 0.0001))
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: [0, maxValue / 2, maxValue]) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(Color.primary.opacity(0.12))
            }
        }
        .frame(height: height)
    }
}

struct DualChart: View {
    let down: [Double]
    let up: [Double]
    var height: CGFloat = 70

    var body: some View {
        let peak = max(100_000, (down + up).max() ?? 0) * 1.15
        Chart {
            ForEach(Array(down.enumerated()), id: \.offset) { i, v in
                AreaMark(x: .value("t", i), y: .value("v", v), series: .value("s", "down"))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [Color.pink.opacity(0.4), Color.pink.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("t", i), y: .value("v", v), series: .value("s", "down"))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Color.pink)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            ForEach(Array(up.enumerated()), id: \.offset) { i, v in
                LineMark(x: .value("t", i), y: .value("v", v), series: .value("s", "up"))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(Color.orange)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .chartXScale(domain: 0...max(1, down.count - 1))
        .chartYScale(domain: 0...peak)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: [0, peak / 2, peak]) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(Color.primary.opacity(0.12))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Bars

struct CoreBars: View {
    let cores: [Double]
    let tint: Color
    private let barHeight: CGFloat = 44
    private let radius: CGFloat = 5

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(cores.enumerated()), id: \.offset) { _, v in
                let h = max(3, barHeight * min(100, max(0, v)) / 100)
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(tint.opacity(0.14))
                    RoundedRectangle(cornerRadius: min(radius, h / 2), style: .continuous)
                        .fill(LinearGradient(colors: [tint, tint.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                        .frame(height: h)
                }
                .frame(height: barHeight)
            }
        }
    }
}

struct Segment: Identifiable {
    let id = UUID()
    let name: String
    let color: Color
    let value: Double
}

struct SegmentBar: View {
    let segments: [Segment]
    let total: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Color.primary.opacity(0.08)
                HStack(spacing: 0) {
                    ForEach(segments) { s in
                        s.color.frame(width: total > 0 ? g.size.width * s.value / total : 0)
                    }
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: 10)
    }
}

struct LinearMeter: View {
    let fraction: Double
    let tint: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(10, g.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 10)
    }
}

struct LegendItem: View {
    let color: Color
    let name: String
    let value: String
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(name).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(value).font(.system(size: 11, weight: .medium)).monospacedDigit()
        }
    }
}
