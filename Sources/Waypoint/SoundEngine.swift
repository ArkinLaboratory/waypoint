import AVFoundation

enum SoundID: String, CaseIterable, Codable, Identifiable {
    case stoneClack, thock, gravelCrunch, typewriter
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stoneClack:   return "Stone clack"
        case .thock:        return "Thock"
        case .gravelCrunch: return "Crunch"
        case .typewriter:   return "Snap"
        }
    }
}

/// Procedurally synthesized click sounds played through a pooled AVAudioEngine —
/// reliable retriggering (unlike shared NSSound instances) and organic per-click
/// variation. Each pool slot has a varispeed unit so clicks can rise in pitch as
/// a stream advances through the columns.
@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private let engine = AVAudioEngine()
    private var chains: [(player: AVAudioPlayerNode, speed: AVAudioUnitVarispeed)] = []
    private var nextChain = 0
    private let sampleRate: Double = 44100
    private let format: AVAudioFormat

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        for _ in 0..<5 {
            let p = AVAudioPlayerNode()
            let v = AVAudioUnitVarispeed()
            engine.attach(p)
            engine.attach(v)
            engine.connect(p, to: v, format: format)
            engine.connect(v, to: engine.mainMixerNode, format: format)
            chains.append((p, v))
        }
        engine.prepare()
        try? engine.start()
    }

    /// `semitones` shifts the whole click up/down (used to make pitch rise
    /// across columns: stage 0 = base, each later stage higher).
    func play(_ id: SoundID, volume: Double, semitones: Float = 0) {
        if !engine.isRunning {
            try? engine.start()
            guard engine.isRunning else { return }
        }
        let samples = Synth.render(id, sampleRate: Float(sampleRate))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
        buf.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            buf.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        engine.mainMixerNode.outputVolume = Float(volume)
        let chain = chains[nextChain]
        nextChain = (nextChain + 1) % chains.count
        chain.speed.rate = powf(2, min(max(semitones, -12), 14) / 12)
        chain.player.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !chain.player.isPlaying { chain.player.play() }
    }
}

/// Tiny additive/noise synthesizer. Every render is slightly pitch/decay/level
/// varied so no two clicks are identical.
enum Synth {
    static func render(_ id: SoundID, sampleRate sr: Float) -> [Float] {
        let pitch = Float.random(in: 0.93...1.07)   // partial frequency scale
        let decay = Float.random(in: 0.85...1.15)   // decay-time scale
        let level = Float.random(in: 0.85...1.0)    // overall level

        var out: [Float]
        switch id {
        case .stoneClack:   out = stoneClack(sr: sr, pitch: pitch, decay: decay)
        case .thock:        out = thock(sr: sr, pitch: pitch, decay: decay)
        case .gravelCrunch: out = gravelCrunch(sr: sr, pitch: pitch, decay: decay)
        case .typewriter:   out = typewriter(sr: sr, pitch: pitch, decay: decay)
        }

        // soft clip, master level, declick fade at the tail
        for i in out.indices { out[i] = tanhf(out[i] * 1.2) * 0.85 * level }
        let fade = min(Int(sr * 0.004), out.count)
        for k in 0..<fade {
            out[out.count - fade + k] *= Float(fade - k) / Float(fade)
        }
        return out
    }

    // MARK: building blocks

    private static func buffer(_ seconds: Float, sr: Float) -> [Float] {
        [Float](repeating: 0, count: Int(sr * seconds))
    }

    /// Exponentially decaying sine partial — the "ring" of a struck object.
    private static func addMode(_ buf: inout [Float], sr: Float, freq: Float, amp: Float, tau: Float, from start: Float = 0) {
        let phase = Float.random(in: 0...(2 * .pi))
        let s0 = Int(start * sr)
        for i in s0..<buf.count {
            let t = Float(i - s0) / sr
            buf[i] += amp * expf(-t / tau) * sinf(2 * .pi * freq * t + phase)
        }
    }

    /// Short decaying noise burst — the attack "chiff" of an impact.
    /// brightness 0 = dark/woody, 1 = hissy/bright.
    private static func addNoise(_ buf: inout [Float], sr: Float, from start: Float, dur: Float, amp: Float, brightness: Float) {
        let s0 = Int(start * sr)
        let n = max(1, Int(dur * sr))
        var lp: Float = 0
        var prev: Float = 0
        for k in 0..<n where s0 + k < buf.count {
            let env = expf(-Float(k) / (Float(n) * 0.35))
            let x = Float.random(in: -1...1)
            lp = lp * 0.55 + x * 0.45                      // dark component
            let hp = x - prev; prev = x                    // bright component
            buf[s0 + k] += amp * env * (lp * (1 - brightness) + hp * brightness)
        }
    }

    // MARK: the four voices

    /// Two pebbles striking: sharp chiff + woody-mineral ring + tiny rebound tick.
    private static func stoneClack(sr: Float, pitch p: Float, decay d: Float) -> [Float] {
        var b = buffer(0.10, sr: sr)
        addNoise(&b, sr: sr, from: 0, dur: 0.004, amp: 0.9, brightness: 0.9)
        addMode(&b, sr: sr, freq: 1250 * p, amp: 0.85, tau: 0.014 * d)
        addMode(&b, sr: sr, freq: 2150 * p, amp: 0.50, tau: 0.010 * d)
        addMode(&b, sr: sr, freq: 3400 * p, amp: 0.30, tau: 0.007 * d)
        addMode(&b, sr: sr, freq: 420 * p, amp: 0.45, tau: 0.020 * d)
        // faint rebound 18 ms later
        addNoise(&b, sr: sr, from: 0.018, dur: 0.002, amp: 0.25, brightness: 0.9)
        addMode(&b, sr: sr, freq: 1500 * p, amp: 0.22, tau: 0.008 * d, from: 0.018)
        return b
    }

    /// Mechanical-keyboard bottom-out: low padded thump with a crisp top.
    private static func thock(sr: Float, pitch p: Float, decay d: Float) -> [Float] {
        var b = buffer(0.13, sr: sr)
        addNoise(&b, sr: sr, from: 0, dur: 0.003, amp: 0.5, brightness: 0.9)
        addMode(&b, sr: sr, freq: 165 * p, amp: 1.0, tau: 0.040 * d)
        addMode(&b, sr: sr, freq: 95 * p, amp: 0.55, tau: 0.055 * d)
        addMode(&b, sr: sr, freq: 560 * p, amp: 0.35, tau: 0.016 * d)
        addMode(&b, sr: sr, freq: 1200 * p, amp: 0.18, tau: 0.008 * d)
        return b
    }

    /// Footstep on gravel: pure granular noise — a dense front-loaded shower of
    /// micro-impacts with a couple of bigger cracks. No tonal ring at all.
    private static func gravelCrunch(sr: Float, pitch p: Float, decay d: Float) -> [Float] {
        var b = buffer(0.14, sr: sr)
        // dense grain shower
        let grains = Int.random(in: 55...75)
        for _ in 0..<grains {
            let r = Float.random(in: 0...1)
            let t0 = 0.11 * d * r * r                         // front-loaded
            let amp = (1.0 - r * 0.8) * Float.random(in: 0.30...0.75)
            addNoise(&b, sr: sr, from: t0,
                     dur: Float.random(in: 0.002...0.006),
                     amp: amp,
                     brightness: Float.random(in: 0.55...0.95) * min(p, 1.1))
        }
        // two-three bigger "cracks" as stones shift
        for _ in 0..<Int.random(in: 2...3) {
            let t0 = Float.random(in: 0.005...0.05)
            addNoise(&b, sr: sr, from: t0, dur: 0.004, amp: 1.0, brightness: 0.95)
        }
        // low rumble bed = heavily darkened noise, not a sine
        addNoise(&b, sr: sr, from: 0, dur: 0.10 * d, amp: 0.55, brightness: 0.0)
        return b
    }

    /// Typewriter snap: dominated by an instant broadband strike, with only a
    /// whisper of metallic ring and a low carriage thud — crack, not bell.
    private static func typewriter(sr: Float, pitch p: Float, decay d: Float) -> [Float] {
        var b = buffer(0.09, sr: sr)
        // the strike: hard, bright, broadband
        addNoise(&b, sr: sr, from: 0, dur: 0.003, amp: 1.4, brightness: 0.95)
        addNoise(&b, sr: sr, from: 0, dur: 0.008, amp: 0.5, brightness: 0.6)
        // mechanism settle: a softer secondary tick
        addNoise(&b, sr: sr, from: 0.012, dur: 0.003, amp: 0.45, brightness: 0.8)
        // whisper of metal — very short, heavily damped
        addMode(&b, sr: sr, freq: 3300 * p, amp: 0.16, tau: 0.006 * d)
        addMode(&b, sr: sr, freq: 5100 * p, amp: 0.09, tau: 0.005 * d)
        // low carriage thud (very fast decay so it reads as a knock, not a tone)
        addMode(&b, sr: sr, freq: 190 * p, amp: 0.55, tau: 0.010 * d)
        return b
    }
}
