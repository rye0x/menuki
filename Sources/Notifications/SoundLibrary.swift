import AppKit

/// Longest sound Menuki accepts from the user: a notification, not a song.
let MAX_CUSTOM_SOUND_SECONDS: TimeInterval = 10
let CUSTOM_SOUND_EXTENSIONS = ["wav", "aiff", "aif", "caf", "mp3", "m4a"]

enum SoundImportError: LocalizedError, Equatable {
    case notAudio
    case tooLong(seconds: Int)

    var errorDescription: String? {
        switch self {
        case .notAudio: return "That file isn't a sound Menuki can play. Try a WAV, AIFF, MP3 or M4A file."
        case .tooLong(let seconds):
            return "That sound is \(seconds) seconds long. Pick one of \(Int(MAX_CUSTOM_SOUND_SECONDS)) seconds or less."
        }
    }
}

/// Every notification sound: Menuki's own, the Mac's, and the ones the user adds.
/// Added sounds are copied into Menuki's folder in Application Support, one file per sound, named after it,
/// so they keep working if the original file moves.
final class SoundLibrary: ObservableObject {
    static let shared = SoundLibrary(folder: SoundLibrary.defaultFolder)

    static var defaultFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Menuki/Sounds", isDirectory: true)
    }

    let folder: URL
    /// The user's sounds, by name, sorted.
    @Published private(set) var customSounds: [String] = []
    private var playing: NSSound?

    init(folder: URL) {
        self.folder = folder
        reload()
    }

    /// Everything offered in the sound menus: None, Menuki's, the Mac's, then the user's.
    var choices: [String] { SOUND_CHOICES + customSounds }

    func contains(_ name: String) -> Bool {
        SOUND_CHOICES.contains(name) || customSounds.contains(name)
    }

    func reload() {
        customSounds = customFiles().map { $0.deletingPathExtension().lastPathComponent }.sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
    }

    /// Copies a sound file into Menuki's folder and returns the name it's listed under: the file's name,
    /// with a number added when a sound by that name already exists.
    @discardableResult
    func add(from source: URL) throws -> String {
        guard CUSTOM_SOUND_EXTENSIONS.contains(source.pathExtension.lowercased()),
              let sound = NSSound(contentsOf: source, byReference: true) else { throw SoundImportError.notAudio }
        guard sound.duration <= MAX_CUSTOM_SOUND_SECONDS else {
            throw SoundImportError.tooLong(seconds: Int(sound.duration.rounded(.up)))
        }
        let base = source.deletingPathExtension().lastPathComponent.trimmingCharacters(in: .whitespaces)
        let name = uniqueName(base.isEmpty ? "Sound" : base)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(name)
            .appendingPathExtension(source.pathExtension.lowercased()))
        reload()
        return name
    }

    /// Plays a sound by name, stopping the one still playing. "None" and unknown names play nothing.
    func play(_ name: String) {
        guard name != SILENT_SOUND else { return }
        let sound = url(for: name).flatMap { NSSound(contentsOf: $0, byReference: true) }
            ?? (SYSTEM_SOUNDS.contains(name) ? NSSound(named: NSSound.Name(name)) : nil)
        playing?.stop()
        playing = sound
        sound?.play()
    }

    /// Where a Menuki or user sound's file is. Nil for the Mac's own sounds, which play by name.
    func url(for name: String) -> URL? {
        if MENUKI_SOUNDS.contains(name) {
            return Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
        }
        return customFiles().first { $0.deletingPathExtension().lastPathComponent == name }
    }

    private func customFiles() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { CUSTOM_SOUND_EXTENSIONS.contains($0.pathExtension.lowercased()) }
    }

    private func uniqueName(_ base: String) -> String {
        var name = base, number = 2
        while contains(name) || name == SILENT_SOUND {
            name = "\(base) \(number)"
            number += 1
        }
        return name
    }
}
