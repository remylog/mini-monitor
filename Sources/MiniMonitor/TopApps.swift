import Foundation
import AppKit
import SwiftUI

struct AppUsage: Identifiable {
    var id: String { name }
    let name: String
    let path: String?   // .app bundle path (for icon)
    var cpu: Double      // %
    var memory: UInt64   // bytes
}

enum ProcessSampler {
    /// Runs `ps`, groups processes by app bundle (helpers are merged into their app).
    static func sample() -> [AppUsage] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-axo", "pcpu=,rss=,comm="]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return [] }

        var groups: [String: AppUsage] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, let cpu = Double(parts[0]), let rssKB = UInt64(parts[1]) else { continue }
            let path = String(parts[2])
            let (name, bundle) = appName(from: path)
            if var g = groups[name] {
                g.cpu += cpu; g.memory += rssKB * 1024
                groups[name] = g
            } else {
                groups[name] = AppUsage(name: name, path: bundle, cpu: cpu, memory: rssKB * 1024)
            }
        }
        return Array(groups.values)
    }

    private static func appName(from path: String) -> (String, String?) {
        // Outermost .app bundle in the path
        let comps = path.split(separator: "/", omittingEmptySubsequences: true)
        if let idx = comps.firstIndex(where: { $0.hasSuffix(".app") }) {
            let name = String(comps[idx].dropLast(4))
            let bundle = "/" + comps[0...idx].joined(separator: "/")
            return (name, bundle)
        }
        return (String(comps.last ?? "?"), nil)
    }
}

enum IconCache {
    nonisolated(unsafe) private static var cache: [String: NSImage] = [:]
    static func icon(for path: String?) -> NSImage? {
        guard let path else { return nil }
        if let i = cache[path] { return i }
        let i = NSWorkspace.shared.icon(forFile: path)
        cache[path] = i
        return i
    }
}

struct TopAppRow: View {
    let app: AppUsage
    let valueText: String
    let fraction: Double
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let img = IconCache.icon(for: app.path) {
                    Image(nsImage: img).resizable()
                } else {
                    Image(systemName: "terminal.fill").resizable().scaledToFit()
                        .padding(4).foregroundStyle(.secondary)
                }
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(app.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(valueText).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.08))
                        Capsule().fill(tint.gradient)
                            .frame(width: max(4, g.size.width * min(1, max(0, fraction))))
                    }
                }
                .frame(height: 5)
            }
        }
    }
}

struct TopAppsCard: View {
    let apps: [AppUsage]

    var body: some View {
        let byMem = Array(apps.sorted { $0.memory > $1.memory }.prefix(5))
        let maxMem = Double(max(byMem.first?.memory ?? 1, 1))

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(LinearGradient(colors: [Color.indigo, Color.indigo.opacity(0.65)], startPoint: .top, endPoint: .bottom)))
                Text("メモリ使用量の大きいアプリ Top 5").font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            section("使用中のメモリ", rows: byMem.map { ($0, Fmt.bytes($0.memory), Double($0.memory) / maxMem) }, tint: .green)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor).opacity(0.62)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
    }

    private func section(_ title: String, rows: [(AppUsage, String, Double)], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            ForEach(rows, id: \.0.id) { app, text, frac in
                TopAppRow(app: app, valueText: text, fraction: frac, tint: tint)
            }
        }
    }
}
