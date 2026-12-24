// VLCKitSPM only re-exports MobileVLCKit / TVVLCKit / VLCKit, which the analyzer reads as an unused import.
// swiftlint:disable:next unused_import
import VLCKitSPM

// MARK: - Tracks

extension VLCPlayerController {
    /// What the player's audio and subtitles menu shows and switches.
    var trackChoice: TrackChoice {
        TrackChoice(audio: audioTracks, subtitles: subtitleTracks,
                    currentAudio: currentAudioTrack, currentSubtitle: currentSubtitleTrack,
                    selectAudio: { [weak self] in self?.selectAudioTrack($0) },
                    selectSubtitle: { [weak self] in self?.selectSubtitleTrack($0) })
    }
}

// MARK: - Audio offset

extension VLCPlayerController {
    /// VLC takes the offset per stream, in microseconds, and only once the stream has started.
    func applyAudioDelay() {
        guard player.isPlaying else { return }
        #if os(macOS)
        let offset = audioDelay
        #else
        let offset = audioDelay + latencyCorrection.milliseconds
        #endif
        player.currentAudioPlaybackDelay = offset * 1000
        delayApplied = true
    }

    func prepareLatencyCorrection() {
        #if !os(macOS)
        latencyCorrection.streamOpened()
        latencyCorrection.onChange = { [weak self] in
            // Paused, it is applied once playback resumes.
            self?.delayApplied = false
            self?.applyAudioDelay()
        }
        #endif
    }

    func startLatencyCorrection() {
        #if !os(macOS)
        if !audioTracks.isEmpty { latencyCorrection.audioStarted() }
        #endif
    }
}
