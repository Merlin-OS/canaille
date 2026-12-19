import Foundation
import IOKit
import IOKit.hid

/// Détecte une tape sur le Mac grâce à l'accéléromètre des portables Apple Silicon.
/// Aucune autorisation, aucun micro. Sans capteur, `start()` renvoie `false`.
@MainActor
final class TapSensor {
    /// Force (en g) à partir de laquelle une secousse compte comme une tape.
    var threshold = 0.06
    var onTap: ((Double) -> Void)?

    private var device: IOHIDDevice?
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private var detector = TapDetector()

    private static func services(_ name: String, usage: Int) -> [io_service_t] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(name), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [io_service_t] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            func int(_ key: String) -> Int? {
                IORegistryEntryCreateCFProperty(service, key as CFString, nil, 0)?.takeRetainedValue() as? Int
            }
            if int("PrimaryUsagePage") == 0xff00, int("PrimaryUsage") == usage { found.append(service) } else { IOObjectRelease(service) }
        }
        return found
    }

    func start() -> Bool {
        guard let service = Self.services("AppleSPUHIDDevice", usage: 3).first else { return false }
        defer { IOObjectRelease(service) }
        for driver in Self.services("AppleSPUHIDDriver", usage: 3) {
            for key in ["SensorPropertyReportingState", "SensorPropertyPowerState"] {
                IORegistryEntrySetCFProperty(driver, key as CFString, 1 as CFNumber)
            }
            IORegistryEntrySetCFProperty(driver, "ReportInterval" as CFString, 5000 as CFNumber)
            IOObjectRelease(driver)
        }
        guard let device = IOHIDDeviceCreate(nil, service), IOHIDDeviceOpen(device, 0) == kIOReturnSuccess else { return false }
        self.device = device
        IOHIDDeviceRegisterInputReportCallback(device, buffer, 64, { context, _, _, _, _, report, length in
            guard let context, length >= 18 else { return }
            func axis(_ offset: Int) -> Double {
                var raw: Int32 = 0
                withUnsafeMutableBytes(of: &raw) { $0.copyMemory(from: UnsafeRawBufferPointer(start: report + offset, count: 4)) }
                return Double(Int32(littleEndian: raw)) / 65536
            }
            let sample = (axis(6), axis(10), axis(14))
            let sensor = Unmanaged<TapSensor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { sensor.receive(sample) }
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        return true
    }

    private func receive(_ sample: (Double, Double, Double)) {
        if let force = detector.feed(sample, now: ProcessInfo.processInfo.systemUptime, threshold: threshold) { onTap?(force) }
    }
}

/// Garde les chocs brefs, ignore la gravité et les mouvements lents.
struct TapDetector {
    private var slow: (Double, Double, Double)?
    private var readyAt = 0.0

    mutating func feed(_ s: (Double, Double, Double), now: Double, threshold: Double) -> Double? {
        guard let m = slow else { slow = s; readyAt = now + 1; return nil }
        let d = (s.0 - m.0, s.1 - m.1, s.2 - m.2)
        slow = (m.0 + d.0 * 0.25, m.1 + d.1 * 0.25, m.2 + d.2 * 0.25)
        let force = (d.0 * d.0 + d.1 * d.1 + d.2 * d.2).squareRoot()
        guard force > threshold, now >= readyAt else { return nil }
        readyAt = now + 0.7
        return force
    }
}
