import AVFoundation
import Observation

/// Owns the AVPlayer and reports loading failures so they are visible to the user.
@MainActor
@Observable
final class PlayerController {
    private(set) var player: AVPlayer?
    private(set) var errorMessage: String?
    private(set) var isReady = false
    /// Played to the end (the next episode then starts).
    private(set) var didEnd = false

    /// Current position and duration in seconds, for saving watch progress.
    var progressSample: (position: Double, duration: Double)? {
        guard let player, let item = player.currentItem else { return nil }
        return (player.currentTime().seconds, item.duration.seconds)
    }

    let tracks = AVTrackSelector()
    private var pendingSeek: Double = 0
    private var statusObservation: NSKeyValueObservation?
    private var playerStatusObservation: NSKeyValueObservation?
    private var failureObserver: (any NSObjectProtocol)?
    private var endObserver: (any NSObjectProtocol)?
    /// Times playback went on after the item ended early (see `playedToEnd()`).
    private var resumes = 0

    /// `subtitle`: the episode, or the programme on now for a live channel (AVKit's second title line).
    func start(_ request: PlaybackRequest, subtitle: String? = nil) {
        #if !os(macOS)
        // Activating the session synchronously on the main thread is flagged as a hang risk; do it off-main.
        Task.detached(priority: .userInitiated) {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        #endif

        pendingSeek = request.startPosition
        var options: [String: Any] = [:]
        if let userAgent = request.headers["User-Agent"] {
            options[AVURLAssetHTTPUserAgentKey] = userAgent
        }
        let asset = AVURLAsset(url: request.url, options: options)
        let item = AVPlayerItem(asset: asset)
        #if !os(macOS)
        item.setNowPlayingMetadata(title: request.title, subtitle: subtitle,
                                   artworkURLs: [request.artworkURL, request.fallbackArtworkURL].compactMap { $0 })
        #endif

        // Observe before attaching to the player: attaching is what starts loading.
        statusObservation = item.observe(\.status, options: [.new, .initial]) { [weak self] item, _ in
            let status = item.status
            let error = item.error
            Task { @MainActor [weak self] in
                switch status {
                case .readyToPlay:
                    self?.didBecomeReady(item)
                case .failed:
                    self?.errorMessage = Self.describe(error, url: request.url)
                default:
                    break
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.playedToEnd() }
        }
        failureObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification,
            object: item,
            queue: .main
        ) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            Task { @MainActor [weak self] in
                self?.errorMessage = Self.describe(error, url: request.url)
            }
        }

        let player = AVPlayer(playerItem: item)
        player.allowsExternalPlayback = true
        playerStatusObservation = player.observe(\.status, options: [.new]) { [weak self] player, _ in
            guard player.status == .failed else { return }
            let error = player.error
            Task { @MainActor [weak self] in
                self?.errorMessage = Self.describe(error, url: request.url)
            }
        }
        self.player = player
        debugLog("[Player] playing a stream from \(request.url.host ?? "?")") // Xtream URLs carry the password.
        player.play()
    }

    /// The item reports its end. A server that closes the connection partway through a file can end it early: the
    /// next episode only starts within a minute of the duration; otherwise playback goes on from where it stopped,
    /// a few times in a row (an unknown duration counts as the end).
    private func playedToEnd() {
        guard let player, let item = player.currentItem else { return }
        let position = player.currentTime().seconds
        let duration = item.duration.seconds
        guard duration.isFinite, duration > 0, duration - position > 60 else {
            didEnd = true
            return
        }
        guard resumes < 3 else {
            errorMessage = String(localized: "The stream was interrupted.")
            return
        }
        resumes += 1
        debugLog("[Player] item ended at \(Int(position))s of \(Int(duration))s, resuming (\(resumes))")
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600)) { [weak self] _ in
            Task { @MainActor [weak self] in self?.player?.play() }
        }
    }

    /// Once: resumes where the viewer stopped and picks the audio and subtitle languages chosen in Settings.
    private func didBecomeReady(_ item: AVPlayerItem) {
        guard !isReady else { return }
        isReady = true
        resumeIfNeeded()
        tracks.load(from: item)
    }

    /// Jumps to the saved position once the item can seek.
    private func resumeIfNeeded() {
        guard pendingSeek > 0, let player else { return }
        let time = CMTime(seconds: pendingSeek, preferredTimescale: 600)
        pendingSeek = 0
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .positiveInfinity)
    }

    func stop() {
        player?.pause()
        statusObservation = nil
        playerStatusObservation = nil
        if let failureObserver { NotificationCenter.default.removeObserver(failureObserver) }
        failureObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        tracks.reset()
        player = nil
    }

    /// Containers AVFoundation cannot demux; they need a third-party engine (VLCKit, KSPlayer…).
    private static let unsupportedContainers: Set<String> = ["mkv", "avi", "wmv", "flv", "ts", "mpg", "mpeg", "webm", "ogm", "divx"]

    private static func describe(_ error: Error?, url: URL) -> String {
        guard let error else { return String(localized: "Unknown playback error.") }
        let nsError = error as NSError
        let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError
        var parts = [error.localizedDescription, "\((underlying ?? nsError).domain) \((underlying ?? nsError).code)"]

        // Look for a known-unsupported container in the path or in query values (Stalker uses `stream=123.mkv`).
        var candidates = [url.pathExtension.lowercased()]
        if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            candidates += items.compactMap { $0.value?.components(separatedBy: ".").last?.lowercased() }
        }
        if let container = candidates.first(where: { unsupportedContainers.contains($0) }) {
            parts.append(String(localized: """
                The system player can't play .\(container) files; only MP4/MOV and HLS streams are supported.
                """))
        } else if nsError.domain == AVFoundationErrorDomain,
                  nsError.code == AVError.Code.fileFormatNotRecognized.rawValue {
            parts.append(String(localized: "This container isn't supported by the system player."))
        }
        return parts.joined(separator: " · ")
    }
}
