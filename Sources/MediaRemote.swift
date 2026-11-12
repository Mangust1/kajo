import AppKit
import Combine
import MediaPlayer

// MARK: - System media controls for the headless Spotify player
//
// The headless player (Soloist / spotifyd) is not a macOS "Now Playing" app, so nothing the system sends
// reaches it: headphones taken off (AirPods ear detection, a headset's pause button), the keyboard's
// media keys, Control Center. Kajo already drives that player, so Kajo registers as the Now Playing app
// and forwards the commands. Only in "spotifyd" mode: the Spotify and Music desktop apps register themselves.
extension NowPlayingModel {
    func startRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        // Explicit play/pause, not a toggle: "headphones off" must never start playback.
        c.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { if self?.isPlaying == true { self?.playPause() } }
            return .success
        }
        c.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { if self?.isPlaying == false { self?.playPause() } }
            return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.playPause() }
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in DispatchQueue.main.async { self?.next() }; return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in DispatchQueue.main.async { self?.previous() }; return .success }

        // macOS routes commands to the app whose playbackState was most recently .playing.
        remoteSub = Publishers.CombineLatest4($hasTrack, $isPlaying, $title, $artist)
            .combineLatest($album, $durationSec)
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] a, album, duration in
                let info = MPNowPlayingInfoCenter.default()
                guard a.0 else { info.nowPlayingInfo = nil; info.playbackState = .stopped; return }
                info.nowPlayingInfo = [
                    MPMediaItemPropertyTitle: a.2,
                    MPMediaItemPropertyArtist: a.3,
                    MPMediaItemPropertyAlbumTitle: album,
                    MPMediaItemPropertyPlaybackDuration: duration,
                    MPNowPlayingInfoPropertyElapsedPlaybackTime: self?.positionSec ?? 0,
                    MPNowPlayingInfoPropertyPlaybackRate: a.1 ? 1.0 : 0.0,
                ]
                info.playbackState = a.1 ? .playing : .paused
            }
    }
}
