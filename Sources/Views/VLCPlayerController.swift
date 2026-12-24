import Observation
#if !os(macOS)
// The audio session.
import AVFAudio
#endif
// VLCKitSPM only re-exports MobileVLCKit / TVVLCKit / VLCKit (@_exported), which the analyzer
// reads as an unused import; it is the module the package exposes, so keep it.
// swiftlint:disable:next unused_import
import VLCKitSPM

/// Drives a `VLCMediaPlayer` and exposes its state to SwiftUI.
@MainActor
@Observable
final class VLCPlayerController: NSObject, VLCMediaPlayerDelegate {
    /// Made on first use: SwiftUI builds a `@State` default each time the view is re-created and keeps only the
    /// first, so the throwaway controllers (one per re-render while zapping) don't make a VLC player each.
    @ObservationIgnored private(set) lazy var player: VLCMediaPlayer = {
        let player = VLCMediaPlayer()
        player.delegate = self
        #if !os(macOS)
        player.drawable = videoView
        #endif
        hasPlayer = true
        return player
    }()
    @ObservationIgnored private var hasPlayer = false
    #if !os(macOS)
    /// The one view VLC renders into for the whole playback. On iOS VLC can't switch to another view
    /// mid-stream (the picture vanishes, the sound goes on), so layout changes (iPhone Duo folding,
    /// moving to the other screen) move this view into the new surface instead.
    let videoView: UIView = {
        let view = UIView()
        view.backgroundColor = .black
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // Touches go to the SwiftUI controls above, not to VLC's views.
        view.isUserInteractionEnabled = false
        return view
    }()
    #endif

    private(set) var isPlaying = false
    private(set) var isBuffering = true
    private(set) var isSeekable = false
    private(set) var errorMessage: String?
    /// The stream has a picture (radios don't): Live TV's preview keeps the logo until then.
    private(set) var hasVideo = false
    /// Played to the end (the next episode then starts), not stopped by closing the player.
    private(set) var didEnd = false
    @ObservationIgnored private var isStopping = false
    @ObservationIgnored private var wasSeekable = false
    /// What plays, to open it again where it stopped when the server cuts the stream off (see `streamStopped()`).
    @ObservationIgnored private var current: OpenedStream?
    /// Last position and duration VLC gave, in milliseconds (VLC no longer has them once the stream has ended).
    @ObservationIgnored private var lastTime: Int32 = 0
    @ObservationIgnored private var lastLength: Int32 = 0
    /// Reopenings in a row, and where the last one resumed: reset once playback goes on 30 seconds past it.
    @ObservationIgnored private var reconnects = 0
    @ObservationIgnored private var reconnectedAt: Int32 = 0
    @ObservationIgnored private var reconnect = ReconnectPhase.none
    @ObservationIgnored private var reconnectTask: Task<Void, Never>?
    /// Live channels: the watchdog that reopens a frozen channel, and what it goes by.
    @ObservationIgnored private var liveWatchdog: Task<Void, Never>?
    @ObservationIgnored private var stall = LiveStallDetector()
    /// The channel played at some point: one that fails to open at all is an error straight away, not reopened.
    @ObservationIgnored private var hasPlayed = false
    /// Paused from the controls: a paused channel isn't frozen. A channel the server dropped while paused is opened
    /// again when the user resumes it, not before.
    @ObservationIgnored private var pausedByUser = false
    @ObservationIgnored private var reopensOnResume = false
    /// 0…1 progress; only meaningful when `isSeekable`.
    var position: Float = 0
    /// Where the user is dragging the playhead (0…1): applied once they stop moving (see `scrub(to:)`).
    private(set) var scrubPosition: Float?
    @ObservationIgnored private var scrubCommit: Task<Void, Never>?
    private(set) var elapsedText = "--:--"
    private(set) var remainingText = "--:--"
    /// The user's audio offset (Settings, or the player's menu), applied once the stream plays.
    var audioDelay = AudioDelay.milliseconds {
        didSet {
            AudioDelay.milliseconds = audioDelay
            applyAudioDelay()
        }
    }
    @ObservationIgnored private var delayApplied = false
    /// The stream's audio and subtitle tracks (VLC's indexes), read again whenever VLC finds a new one.
    private(set) var audioTracks: [PlayerTrack] = []
    private(set) var subtitleTracks: [PlayerTrack] = []
    private(set) var currentAudioTrack: Int?
    private(set) var currentSubtitleTrack: Int?
    /// Subtitles off in Settings: any track VLC still turns on (some streams' own) is turned off, until the user
    /// picks one from the menu.
    @ObservationIgnored private var subtitlesUserChosen = false
    /// The system's Now Playing, which the VLC engine has to feed itself.
    @ObservationIgnored let nowPlaying = SystemNowPlaying()

    /// `muted`: a silent preview (Live TV's channel panel), which leaves the audio session alone.
    func start(_ request: PlaybackRequest, muted: Bool = false) {
        if !muted { beginNowPlaying(request) }
        startTask?.cancel()
        startTask = Task {
            #if !os(macOS)
            if !muted {
                // A movie-playback session makes VLC's audio output read the route's latency (AirPods,
                // Bluetooth speakers, AirPlay) and play the sound that much earlier, so it stays on the
                // picture: set before VLC opens its output. Off the main thread (flagged as a hang risk).
                await Task.detached(priority: .userInitiated) {
                    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                    try? AVAudioSession.sharedInstance().setActive(true)
                }.value
            }
            #endif
            let url = await EncryptedDNS.playableByVLC(request.url)
            guard !Task.isCancelled else { return }
            play(url, request: request, muted: muted)
        }
    }

    @ObservationIgnored private var startTask: Task<Void, Never>?

    private func play(_ url: URL, request: PlaybackRequest, muted: Bool) {
        let media = VLCMedia(url: url)
        if muted { media.addOption(":no-audio") }
        // A bigger buffer rides out the hiccups of IPTV servers instead of freezing on them.
        media.addOption(":network-caching=3000")
        media.addOption(":live-caching=3000")
        media.addOption(":http-reconnect")
        if let userAgent = request.headers["User-Agent"] {
            media.addOption(":http-user-agent=\(userAgent)")
        }
        // The languages chosen in Settings, if the stream has them (VLC matches its tracks' language tags).
        if let audio = TrackPreferences.audioLanguage {
            media.addOption(":audio-language=\(TrackPreferences.codes(for: audio).joined(separator: ","))")
        }
        // "none": VLC then picks no subtitle track by itself, not even one the stream flags as default.
        let subtitles = TrackPreferences.vlcSubtitleLanguage
        let subtitleCodes = subtitles.map(TrackPreferences.codes(for:)) ?? ["none"]
        media.addOption(":sub-language=\(subtitleCodes.joined(separator: ","))")
        subtitlesUserChosen = subtitles != nil
        if request.startPosition > 0 {
            media.addOption(":start-time=\(Int(request.startPosition))")
        }
        current = OpenedStream(url: url, request: request, muted: muted)
        stall.streamOpened()
        pausedByUser = false
        reopensOnResume = false
        if request.channel != nil { watchLiveStream() }
        player.media = media
        delayApplied = false
        // The host only: Xtream stream URLs carry the account's username and password.
        debugLog("[VLC] playing a stream from \(url.host ?? "?")")
        player.play()
    }

    /// Lets go of the stream. The VLC player is kept until it has stopped (`VLCPlayerRetirement`): released while
    /// still stopping, it crashed (quick channel changes in Live TV's preview and while zapping).
    func stop() {
        guard !isStopping else { return }
        isStopping = true
        nowPlaying.end()
        startTask?.cancel()
        scrubCommit?.cancel()
        reconnectTask?.cancel()
        liveWatchdog?.cancel()
        guard hasPlayer else { return }
        VLCPlayerRetirement.retire(player)
    }

    /// Current position and duration in seconds, for saving watch progress.
    var progressSample: (position: Double, duration: Double)? {
        guard player.isSeekable, let length = player.media?.length else { return nil }
        return (Double(player.time.intValue) / 1000, Double(length.intValue) / 1000)
    }

    func togglePlayPause() {
        nowPlaying.lastToggle = .now
        stall.progressed()
        if reopensOnResume, let current {
            play(current.url, request: current.request, muted: current.muted)
            return
        }
        pausedByUser = player.isPlaying
        if player.isPlaying { player.pause() } else { player.play() }
    }

    func seek(to fraction: Float) {
        guard player.isSeekable else { return }
        player.position = fraction
    }

    /// The playhead shown: where the user drags it, else where playback is.
    var displayedPosition: Float { scrubPosition ?? position }

    /// The time the user drags to ("12:34"), nil when not dragging.
    var scrubTimeText: String? {
        guard let scrubPosition, let length = player.media?.length.intValue, length > 0 else { return nil }
        return VLCTime(int: Int32(Float(length) * scrubPosition)).stringValue
    }

    /// Moves the playhead without seeking; the stream follows once it rests for a moment (or `commitScrub()`).
    func scrub(to fraction: Float) {
        guard player.isSeekable else { return }
        scrubPosition = min(max(fraction, 0), 1)
        scrubCommit?.cancel()
        scrubCommit = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.7))
            guard !Task.isCancelled else { return }
            self?.commitScrub()
        }
    }

    #if os(tvOS)
    /// Moves the playhead by `seconds` from where it is shown (Apple TV's remote).
    func scrub(bySeconds seconds: Double) {
        guard let length = player.media?.length.intValue, length > 0 else { return }
        scrub(to: displayedPosition + Float(seconds * 1000 / Double(length)))
    }
    #endif

    /// Seeks to where the playhead was dragged.
    func commitScrub() {
        scrubCommit?.cancel()
        guard let target = scrubPosition else { return }
        seek(to: target)
        position = target
        scrubPosition = nil
    }

    func jump(seconds: Int32) {
        guard player.isSeekable else { return }
        if seconds >= 0 { player.jumpForward(seconds) } else { player.jumpBackward(-seconds) }
    }

    // MARK: - Tracks

    func selectAudioTrack(_ index: Int) {
        player.currentAudioTrackIndex = Int32(index)
        currentAudioTrack = index
        TrackPreferences.remember(audioTag: language(ofTrack: index))
    }

    /// nil turns the subtitles off.
    func selectSubtitleTrack(_ index: Int?) {
        subtitlesUserChosen = true
        player.currentVideoSubTitleIndex = Int32(index ?? -1)
        currentSubtitleTrack = index
        TrackPreferences.remember(subtitlesOn: index != nil, tag: index.flatMap(language(ofTrack:)))
    }

    /// The language tag VLC read for a track (its index is the elementary stream's id).
    private func language(ofTrack index: Int) -> String? {
        let tracks = player.media?.tracksInformation as? [[String: Any]] ?? []
        let track = tracks.first { ($0[VLCMediaTracksInformationId] as? NSNumber)?.intValue == index }
        return track?[VLCMediaTracksInformationLanguage] as? String
    }

    /// VLC lists a "Disable" entry (index -1) with the tracks: the menu has its own "Off".
    private func syncTracks() {
        audioTracks = Self.tracks(names: player.audioTrackNames, indexes: player.audioTrackIndexes)
        subtitleTracks = Self.tracks(names: player.videoSubTitlesNames, indexes: player.videoSubTitlesIndexes)
        enforceSubtitlesOff()
        let audio = Int(player.currentAudioTrackIndex)
        currentAudioTrack = audio >= 0 ? audio : nil
        let subtitle = Int(player.currentVideoSubTitleIndex)
        currentSubtitleTrack = subtitle >= 0 ? subtitle : nil
    }

    private func enforceSubtitlesOff() {
        guard !subtitlesUserChosen, player.currentVideoSubTitleIndex >= 0 else { return }
        player.currentVideoSubTitleIndex = -1
        currentSubtitleTrack = nil
    }

    private static func tracks(names: [Any], indexes: [Any]) -> [PlayerTrack] {
        zip(indexes, names).compactMap { index, name in
            guard let index = (index as? NSNumber)?.intValue, index >= 0 else { return nil }
            let label = (name as? String).flatMap { $0.isEmpty ? nil : $0 }
            return PlayerTrack(id: index, name: label ?? String(localized: "Track \(index)"))
        }
    }

    // MARK: - VLCMediaPlayerDelegate (VLCKit posts these on the main thread)

    nonisolated func mediaPlayerStateChanged(_ aNotification: Notification) {
        MainActor.assumeIsolated { syncState() }
    }

    nonisolated func mediaPlayerTimeChanged(_ aNotification: Notification) {
        MainActor.assumeIsolated { syncTime() }
    }

    /// VLC takes the offset per stream, in microseconds, and only once the stream has started.
    private func applyAudioDelay() {
        guard player.isPlaying else { return }
        player.currentAudioPlaybackDelay = audioDelay * 1000
        delayApplied = true
    }

    private func syncState() {
        if !delayApplied { applyAudioDelay() }
        let state = player.state
        isPlaying = player.isPlaying
        isSeekable = player.isSeekable
        updateNowPlaying()
        switch state {
        case .opening, .buffering:
            isBuffering = true
            if reconnect == .awaitingOpen { reconnect = .none }
        case .playing, .paused, .esAdded:
            isBuffering = false
            if reconnect == .awaitingOpen { reconnect = .none }
            syncTracks()
        case .error:
            streamFailed()
        case .ended, .stopped:
            guard !isStopping, !didEnd, reconnect == .none else { break }
            isBuffering = false
            streamEnded()
        @unknown default:
            break
        }
    }

    /// Where a reopening is: waiting before opening the stream again, then until VLC opens it (the old stream's
    /// stop events, which come in between, are not the new one ending).
    private enum ReconnectPhase { case none, waiting, awaitingOpen }

    private struct OpenedStream {
        let url: URL
        let request: PlaybackRequest
        let muted: Bool
    }

    /// The stream stopped by itself. IPTV servers often close the connection partway through a file (connection
    /// limit, timeout): VLC then reports the end of the stream, which only means the episode ended (and the next
    /// one starts) if it stopped at its end. Otherwise it is opened again where it stopped, a few times in a row.
    private func streamStopped() {
        let remaining = lastLength > 0 ? lastLength - lastTime : nil
        if let remaining, remaining <= Self.endTolerance {
            didEnd = true
            return
        }
        guard reconnects < Self.maxReconnects, let current else {
            // No duration to tell: after reopening it several times, it is taken as its end.
            if remaining == nil {
                didEnd = true
            } else {
                errorMessage = String(localized: "The stream was interrupted.")
            }
            return
        }
        reconnects += 1
        reconnectedAt = lastTime
        reconnect = .waiting
        isBuffering = true
        var request = current.request
        request.startPosition = Double(max(lastTime - 2000, 0)) / 1000
        let attempt = reconnects
        debugLog("[VLC] stream stopped at \(lastTime / 1000)s of \(lastLength / 1000)s, reopening (\(attempt))")
        reconnectTask = Task { [weak self] in
            guard let self else { return }
            player.stop()
            try? await Task.sleep(for: .seconds(attempt))
            guard !Task.isCancelled, !isStopping else { return }
            reconnect = .awaitingOpen
            play(current.url, request: request, muted: current.muted)
        }
    }

    /// Within this much of its duration, a stream that stops has played to its end (milliseconds).
    private static let endTolerance: Int32 = 60_000
    private static let maxReconnects = 3

    private func syncTime() {
        isBuffering = false
        stall.progressed()
        hasPlayed = true
        enforceSubtitlesOff()
        if !hasVideo, player.hasVideoOut { hasVideo = true }
        if player.isSeekable {
            wasSeekable = true
            lastTime = player.time.intValue
            if let length = player.media?.length.intValue, length > 0 { lastLength = length }
            if reconnects > 0, lastTime - reconnectedAt > 30_000 { reconnects = 0 }
            position = player.position
            elapsedText = player.time.stringValue
            remainingText = player.remainingTime?.stringValue ?? "--:--"
        } else {
            elapsedText = String(localized: "LIVE")
            remainingText = ""
        }
        updateNowPlaying()
    }
}

extension VLCPlayerController {
    /// What the player's audio and subtitles menu shows and switches.
    var trackChoice: TrackChoice {
        TrackChoice(audio: audioTracks, subtitles: subtitleTracks,
                    currentAudio: currentAudioTrack, currentSubtitle: currentSubtitleTrack,
                    selectAudio: { [weak self] in self?.selectAudioTrack($0) },
                    selectSubtitle: { [weak self] in self?.selectSubtitleTrack($0) })
    }
}

// MARK: - Interruptions

extension VLCPlayerController {
    /// VLC couldn't open or go on with the stream: a live channel that played is opened again.
    private func streamFailed() {
        guard reconnect != .waiting else { return }
        reconnect = .none
        if isLive, hasPlayed, !isStopping {
            liveInterrupted("failed")
            return
        }
        isBuffering = false
        errorMessage = String(localized: "VLC could not open this stream.")
    }

    /// The stream ended by itself: a movie or episode goes on where it stopped, a live channel that played is
    /// opened again.
    private func streamEnded() {
        if wasSeekable {
            streamStopped()
        } else if isLive, hasPlayed {
            liveInterrupted("ended")
        }
    }

    /// A live channel that played ended or failed: opened again, or once resumed if the user had paused it (servers
    /// drop paused connections).
    private func liveInterrupted(_ reason: String) {
        guard !pausedByUser else {
            reopensOnResume = true
            isBuffering = false
            return
        }
        liveStalled(reason)
    }

    private var isLive: Bool { current?.request.channel != nil && !wasSeekable }

    /// Live channels: checks every second that the picture moves on. Frozen for a moment, the spinner shows;
    /// frozen for `liveStallTimeout` (VLC still says it plays, or keeps buffering), the channel is opened again.
    private func watchLiveStream() {
        liveWatchdog?.cancel()
        liveWatchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                let stats = player.media?.statistics
                let decoded = Int64(stats?.displayedPictures ?? 0) + Int64(stats?.decodedAudio ?? 0)
                let verdict = stall.tick(decoded: decoded, hasPlayed: hasPlayed)
                guard !isStopping, !pausedByUser, !reopensOnResume, reconnect == .none, errorMessage == nil
                else { continue }
                switch verdict {
                case .frozen: liveStalled("froze")
                case .slow: isBuffering = true
                case .moving: if isBuffering, player.isPlaying { isBuffering = false }
                case .waiting: break
                }
            }
        }
    }

    /// A live channel froze, ended or failed: opened again from now, a few times in a row before giving up.
    private func liveStalled(_ reason: String) {
        guard let current, !isStopping, reconnect == .none else { return }
        guard let attempt = stall.nextReopening() else {
            isBuffering = false
            errorMessage = String(localized: "The stream was interrupted.")
            return
        }
        reconnect = .waiting
        isBuffering = true
        debugLog("[VLC] live stream \(reason), reopening (\(attempt))")
        reconnectTask = Task { [weak self] in
            guard let self else { return }
            player.stop()
            try? await Task.sleep(for: .seconds(min(attempt, 3)))
            guard !Task.isCancelled, !isStopping else { return }
            reconnect = .awaitingOpen
            play(current.url, request: current.request, muted: current.muted)
        }
    }
}
