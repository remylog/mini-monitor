import Foundation
import SwiftUI

@MainActor
final class SystemMonitor: ObservableObject {
    static let points = 60

    @Published var cpu = CPUReading()
    @Published var memory = MemoryReading()
    @Published var swap = SwapReading()
    @Published var gpu = GPUReading()
    @Published var disk = DiskReading()
    @Published var netDown = 0.0
    @Published var netUp = 0.0
    @Published var apps: [AppUsage] = []

    @Published var cpuHistory = [Double](repeating: 0, count: points)
    @Published var memHistory = [Double](repeating: 0, count: points)
    @Published var swapHistory = [Double](repeating: 0, count: points)
    @Published var gpuHistory = [Double](repeating: 0, count: points)
    @Published var downHistory = [Double](repeating: 0, count: points)
    @Published var upHistory = [Double](repeating: 0, count: points)

    private let cpuSampler = CPUSampler()
    private let netSampler = NetworkSampler()
    private var timer: Timer?
    private var diskTick = 0
    private var appTimer: Timer?

    init() {
        tick()
        refreshApps()
        appTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshApps() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func push(_ array: inout [Double], _ v: Double) {
        array.append(v)
        if array.count > Self.points { array.removeFirst(array.count - Self.points) }
    }

    private func refreshApps() {
        Task.detached(priority: .utility) {
            let result = ProcessSampler.sample()
            await MainActor.run { self.apps = result }
        }
    }

    func tick() {
        do {
            cpu = cpuSampler.sample()
            memory = MemorySampler.sample()
            swap = MemorySampler.swap()
            gpu = GPUSampler.sample()
            let net = netSampler.sample()
            netDown = net.down; netUp = net.up

            if diskTick % 10 == 0 { disk = DiskSampler.sample() }
            diskTick += 1

            push(&cpuHistory, cpu.total)
            push(&memHistory, memory.total > 0 ? Double(memory.used) / Double(memory.total) * 100 : 0)
            push(&swapHistory, Double(swap.used))
            push(&gpuHistory, gpu.utilization)
            push(&downHistory, netDown)
            push(&upHistory, netUp)
        }
    }
}

// MARK: - Formatting

enum Fmt {
    static func bytes(_ v: UInt64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .memory
        f.allowedUnits = [.useMB, .useGB, .useTB]
        f.zeroPadsFractionDigits = false
        f.allowsNonnumericFormatting = false
        return f.string(fromByteCount: Int64(v))
    }

    static func rate(_ v: Double) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .decimal
        f.allowedUnits = [.useKB, .useMB, .useGB]
        f.allowsNonnumericFormatting = false
        return f.string(fromByteCount: Int64(v)) + "/s"
    }

    static func percent(_ v: Double) -> String { String(format: "%.0f%%", v) }
}
