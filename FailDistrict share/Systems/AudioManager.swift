import AVFoundation
import Foundation

final class AudioManager: SFXPlayable {
    private var bgMusicPlayer: AVAudioPlayer?
    private var sfxPlayers: [String: AVAudioPlayer] = [:]

    var isMusicEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isMusicEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isMusicEnabled") }
    }

    var isSFXEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isSFXEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isSFXEnabled") }
    }

    func preloadSFX() {
        let names = ["sfx_jump", "sfx_land", "sfx_fall", "sfx_manhole",
                     "sfx_hydrant", "sfx_monitor_crash", "sfx_player_death"]
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "mp3"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            sfxPlayers[name] = player
        }
    }

    func playSFX(_ name: String) {
        guard isSFXEnabled else { return }
        let key = name.hasSuffix(".mp3") ? String(name.dropLast(4)) : name
        guard let player = sfxPlayers[key] else { return }
        if player.isPlaying { player.currentTime = 0 }
        player.play()
    }

    func setupBackgroundMusic() {
        setupMusic(resource: "background")
    }

    func setupMenuMusic() {
        setupMusic(resource: "menu")
    }

    func stopBackgroundMusic() {
        bgMusicPlayer?.stop()
    }

    func pauseBackgroundMusic() {
        bgMusicPlayer?.pause()
    }

    func resumeBackgroundMusic() {
        guard isMusicEnabled else { return }
        bgMusicPlayer?.play()
    }

    func setMusicVolume(_ volume: Float, fadeDuration: TimeInterval = 0) {
        if fadeDuration > 0 {
            bgMusicPlayer?.setVolume(volume, fadeDuration: fadeDuration)
        } else {
            bgMusicPlayer?.volume = volume
        }
    }

    private func setupMusic(resource: String) {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = isMusicEnabled ? 0.5 : 0.0
        player.prepareToPlay()
        player.play()
        bgMusicPlayer = player
    }
}
