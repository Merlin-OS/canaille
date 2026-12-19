import AppKit

/// Cris de raton de synthèse : aucun fichier son à embarquer.
@MainActor
enum Chatter {
    private static let sounds: [NSSound] = [0.88, 1.0, 1.13].compactMap { NSSound(data: wav(pitch: $0)) }

    static func play() {
        guard let s = sounds.randomElement() else { return }
        s.stop()
        s.volume = 0.5
        s.play()
    }

    nonisolated static func wav(pitch: Double) -> Data {
        // Une rafale de petits cris aigus qui montent puis descendent.
        let rate = 22_050.0, chirp = 0.062, chirps = 6
        let count = Int(rate * chirp * Double(chirps))
        var samples = Data(capacity: count * 2)
        var phase = 0.0
        for i in 0..<count {
            let time = Double(i) / rate
            let index = (time / chirp).rounded(.down)
            let t = time / chirp - index
            phase += (720 + 520 * sin(.pi * t) - 35 * index) * pitch / rate
            let angle = 2 * .pi * phase
            let voice = sin(angle) + 0.5 * sin(2 * angle) + 0.25 * sin(3 * angle)
            let envelope = pow(sin(.pi * t), 0.8) * (1 - 0.1 * index)
            let v = tanh(voice) * envelope * 0.6
            withUnsafeBytes(of: Int16(v * 32_000).littleEndian) { samples.append(contentsOf: $0) }
        }
        var d = Data("RIFF".utf8)
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        u32(UInt32(36 + samples.count)); d += Data("WAVEfmt ".utf8)
        u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate) * 2); u16(2); u16(16)
        d += Data("data".utf8); u32(UInt32(samples.count)); d += samples
        return d
    }
}
