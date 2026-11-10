import Foundation
import IOKit
import Darwin

// MARK: - CPU

struct CPUReading {
    var total = 0.0, user = 0.0, system = 0.0
    var cores: [Double] = []
}

final class CPUSampler {
    private var previous: [[UInt32]] = []

    func sample() -> CPUReading {
        var numCPU: natural_t = 0
        var info: processor_info_array_t? = nil
        var infoCount: mach_msg_type_number_t = 0
        let r = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &numCPU, &info, &infoCount)
        guard r == KERN_SUCCESS, let info else { return CPUReading() }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }

        var current: [[UInt32]] = []
        for i in 0..<Int(numCPU) {
            let b = i * Int(CPU_STATE_MAX)
            current.append([
                UInt32(bitPattern: info[b + Int(CPU_STATE_USER)]),
                UInt32(bitPattern: info[b + Int(CPU_STATE_SYSTEM)]),
                UInt32(bitPattern: info[b + Int(CPU_STATE_IDLE)]),
                UInt32(bitPattern: info[b + Int(CPU_STATE_NICE)])
            ])
        }
        defer { previous = current }
        guard previous.count == current.count else { return CPUReading(cores: Array(repeating: 0, count: current.count)) }

        var reading = CPUReading()
        var sumUser = 0.0, sumSys = 0.0, sumAll = 0.0
        for i in 0..<current.count {
            let u = Double(current[i][0] &- previous[i][0])
            let s = Double(current[i][1] &- previous[i][1])
            let idle = Double(current[i][2] &- previous[i][2])
            let n = Double(current[i][3] &- previous[i][3])
            let all = u + s + idle + n
            reading.cores.append(all > 0 ? (u + s + n) / all * 100 : 0)
            sumUser += u + n; sumSys += s; sumAll += all
        }
        if sumAll > 0 {
            reading.user = sumUser / sumAll * 100
            reading.system = sumSys / sumAll * 100
            reading.total = reading.user + reading.system
        }
        return reading
    }
}

// MARK: - Memory / Swap

struct MemoryReading {
    var total: UInt64 = ProcessInfo.processInfo.physicalMemory
    var app: UInt64 = 0, wired: UInt64 = 0, compressed: UInt64 = 0, cached: UInt64 = 0, free: UInt64 = 0
    var pressure = 1 // 1 normal, 2 warning, 4 critical
    var used: UInt64 { app + wired + compressed }
}

struct SwapReading {
    var total: UInt64 = 0
    var used: UInt64 = 0
}

enum MemorySampler {
    static func sample() -> MemoryReading {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        var m = MemoryReading()
        guard r == KERN_SUCCESS else { return m }
        let page = UInt64(getpagesize())
        let internalPages = UInt64(stats.internal_page_count)
        let purgeable = UInt64(stats.purgeable_count)
        m.app = (internalPages > purgeable ? internalPages - purgeable : 0) * page
        m.wired = UInt64(stats.wire_count) * page
        m.compressed = UInt64(stats.compressor_page_count) * page
        m.cached = (UInt64(stats.external_page_count) + purgeable) * page
        m.free = UInt64(stats.free_count) * page

        var level: Int32 = 1
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
            m.pressure = Int(level)
        }
        return m
    }

    static func swap() -> SwapReading {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return SwapReading() }
        return SwapReading(total: usage.xsu_total, used: usage.xsu_used)
    }
}

// MARK: - GPU

struct GPUReading {
    var available = false
    var utilization = 0.0
    var name = "GPU"
}

enum GPUSampler {
    static func sample() -> GPUReading {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            return GPUReading()
        }
        defer { IOObjectRelease(iterator) }

        var result = GPUReading()
        var entry = IOIteratorNext(iterator)
        while entry != 0 {
            defer { IOObjectRelease(entry); entry = IOIteratorNext(iterator) }
            var props: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(entry, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let dict = props?.takeRetainedValue() as? [String: Any],
                  let perf = dict["PerformanceStatistics"] as? [String: Any] else { continue }

            let keys = ["Device Utilization %", "GPU Activity(%)", "GPU Core Utilization"]
            for key in keys {
                if let n = perf[key] as? NSNumber {
                    var v = n.doubleValue
                    if key == "GPU Core Utilization" { v /= 10_000_000 } // 0...1e9 scale
                    if !result.available || v > result.utilization { result.utilization = min(100, max(0, v)) }
                    result.available = true
                    break
                }
            }
            if let s = dict["model"] as? String {
                result.name = s
            } else if let d = dict["model"] as? Data, let s = String(data: d, encoding: .utf8) {
                result.name = s.trimmingCharacters(in: .controlCharacters)
            }
        }
        return result
    }
}

// MARK: - Disk

struct DiskReading {
    var total: UInt64 = 0
    var available: UInt64 = 0
    var used: UInt64 { total > available ? total - available : 0 }
}

enum DiskSampler {
    static func sample() -> DiskReading {
        let url = URL(fileURLWithPath: "/")
        guard let v = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
              let total = v.volumeTotalCapacity,
              let avail = v.volumeAvailableCapacityForImportantUsage else { return DiskReading() }
        return DiskReading(total: UInt64(total), available: UInt64(max(0, avail)))
    }
}

// MARK: - Network

final class NetworkSampler {
    private var previous: [String: (rx: UInt32, tx: UInt32)] = [:]
    private var lastTime: Date?

    /// Returns bytes/sec (down, up)
    func sample() -> (down: Double, up: Double) {
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return (0, 0) }
        defer { freeifaddrs(ifap) }

        var current: [String: (rx: UInt32, tx: UInt32)] = [:]
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let p = ptr {
            let ifa = p.pointee
            ptr = ifa.ifa_next
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  let data = ifa.ifa_data else { continue }
            let name = String(cString: ifa.ifa_name)
            guard name.hasPrefix("en") else { continue }
            let d = data.assumingMemoryBound(to: if_data.self).pointee
            current[name] = (d.ifi_ibytes, d.ifi_obytes)
        }

        let now = Date()
        defer { previous = current; lastTime = now }
        guard let last = lastTime else { return (0, 0) }
        let dt = max(now.timeIntervalSince(last), 0.001)
        var rx = 0.0, tx = 0.0
        for (name, c) in current {
            guard let p = previous[name] else { continue }
            rx += Double(c.rx &- p.rx)
            tx += Double(c.tx &- p.tx)
        }
        return (rx / dt, tx / dt)
    }
}
