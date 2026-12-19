import AppKit

/// Cris de raton de synthèse, tirés au hasard : jamais deux fois exactement le même.
@MainActor
enum Chatter {
    enum Cry: CaseIterable { case trill, squeal, growl, yelp, laugh, whistle, grumble }

    /// Un bout de cri : la voix glisse de `from` à `to` (en Hz).
    struct Note { var length, from, to: Double; var vibrato = 0.0, rasp = 0.0, gap = 0.0 }

    private static var playing: NSSound?
    private static var last: Cry?

    static func play(_ cry: Cry? = nil) {
        let choice = cry ?? Cry.allCases.filter { $0 != last }.randomElement()!
        last = choice
        playing?.stop()
        playing = NSSound(data: wav(notes(for: choice)))
        playing?.volume = 0.5
        playing?.play()
    }

    nonisolated static func notes(for cry: Cry) -> [Note] {
        let p = Double.random(in: 0.8...1.3)
        func r(_ range: ClosedRange<Double>) -> Double { .random(in: range) }
        switch cry {
        case .trill:
            return (0..<Int.random(in: 4...9)).map { _ in Note(length: r(0.04...0.08), from: r(650...900) * p, to: r(1000...1400) * p) }
        case .squeal:
            return [Note(length: r(0.35...0.7), from: 700 * p, to: r(1500...2100) * p, vibrato: r(0.03...0.1), rasp: 0.15)]
        case .growl:
            return [Note(length: r(0.4...0.8), from: r(110...160) * p, to: r(80...120) * p, vibrato: 0.2, rasp: 0.7)]
        case .yelp:
            return [Note(length: 0.06, from: 600 * p, to: 1700 * p, rasp: 0.1),
                    Note(length: r(0.15...0.3), from: 1700 * p, to: r(400...600) * p, rasp: 0.25)]
        case .laugh:
            let n = Int.random(in: 4...7)
            return (0..<n).map { i in
                let f = (950 - Double(i) * 70) * p
                return Note(length: 0.075, from: f * 1.25, to: f * 0.8, rasp: 0.2, gap: r(0.04...0.07))
            }
        case .whistle:
            return [Note(length: r(0.12...0.2), from: 1100 * p, to: 1800 * p, gap: 0.04),
                    Note(length: r(0.2...0.35), from: 1500 * p, to: 900 * p, vibrato: 0.04)]
        case .grumble:
            return (0..<Int.random(in: 3...5)).map { _ in
                Note(length: r(0.08...0.16), from: r(180...320) * p, to: r(130...260) * p, rasp: 0.5, gap: r(0.02...0.06))
            }
        }
    }

    nonisolated static func wav(_ notes: [Note]) -> Data {
        let rate = 22_050.0
        var samples = Data()
        func append(_ v: Double) {
            withUnsafeBytes(of: Int16(max(-1, min(1, v)) * 32_000).littleEndian) { samples.append(contentsOf: $0) }
        }
        for note in notes {
            let count = Int(note.length * rate)
            var phase = 0.0
            for i in 0..<count {
                let t = Double(i) / Double(count), time = Double(i) / rate
                let pitch = note.from + (note.to - note.from) * t
                phase += pitch * (1 + note.vibrato * sin(2 * .pi * 28 * time)) / rate
                let a = 2 * .pi * phase
                let clean = sin(a) + 0.5 * sin(2 * a) + 0.3 * sin(3 * a) + 0.15 * sin(5 * a)
                let voice = clean * (1 - note.rasp * 0.5) + .random(in: -1...1) * note.rasp * (0.5 + 0.5 * sin(a))
                append(tanh(voice) * pow(sin(.pi * t), 0.6) * 0.6)
            }
            for _ in 0..<Int(note.gap * rate) { append(0) }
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
