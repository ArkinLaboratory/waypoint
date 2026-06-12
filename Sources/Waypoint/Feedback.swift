import AppKit

@MainActor
enum Feedback {
    static func resolvedSound(theme: Theme, doc: BoardDoc) -> SoundID {
        if doc.soundChoice != "skin", let id = SoundID(rawValue: doc.soundChoice) {
            return id
        }
        return theme.signatureSound
    }

    /// `stageIndex` makes the click rise in pitch as a stream advances:
    /// +2 semitones per column.
    static func click(theme: Theme, doc: BoardDoc, stageIndex: Int? = nil) {
        if doc.hapticsOn {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .drawCompleted)
        }
        if doc.soundOn {
            let semitones = Float(stageIndex ?? 0) * 2
            SoundEngine.shared.play(
                resolvedSound(theme: theme, doc: doc),
                volume: doc.soundVolume,
                semitones: semitones
            )
        }
    }

    static func tick(hapticsOn: Bool) {
        if hapticsOn {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
}
