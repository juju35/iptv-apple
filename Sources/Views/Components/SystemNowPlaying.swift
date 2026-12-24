import MediaPlayer
import SwiftUI

/// What the VLC engine plays, told to the system: title, second line, artwork and progress in Now Playing (the
/// iPhone's Apple TV remote and lock screen, Control Center, the Mac's menu bar), and the commands sent from there.
/// AVKit does it by itself for the system player; VLC doesn't.
@MainActor
final class SystemNowPlaying {
    /// What the system's controls ask for.
    struct Commands {
        let setPlaying: @MainActor @Sendable (Bool) -> Void
        let toggle: @MainActor @Sendable () -> Void
        let skip: @MainActor @Sendable (Double) -> Void
        let seek: @MainActor @Sendable (Double) -> Void
    }

    private struct Playback {
        var isPlaying = false
        var elapsed: Double?
        var duration: Double?
        var date = Date()
    }

    /// The player shown in Now Playing. Zapping starts the next player before the last one ends, which must then
    /// leave the new one's information alone.
    private static weak var current: SystemNowPlaying?
    private static let skipInterval: Double = 10

    /// When playback was last paused or resumed, from anywhere and from the system's controls.
    var lastToggle = Date.distantPast
    var lastRemoteToggle = Date.distantPast

    private var isActive = false
    private var isLive = false
    private var title = ""
    private var subtitle: String?
    private var artwork: MPMediaItemArtwork?
    private var artworkURLs: [URL] = []
    private var artworkTask: Task<Void, Never>?
    private var playback = Playback()
    private var targets: [(command: MPRemoteCommand, target: Any)] = []

    func begin(_ request: PlaybackRequest, commands: Commands) {
        end()
        isActive = true
        Self.current = self
        isLive = request.channel != nil
        title = request.title
        if subtitle == nil { subtitle = request.subtitle }
        playback = Playback()
        register(commands)
        if artworkURLs.isEmpty {
            loadArtwork([request.artworkURL, request.fallbackArtworkURL].compactMap { $0 })
        }
        publish()
    }

    /// The second line (episode, or programme on now) and the artwork, the first of `artworkURLs` that loads.
    func describe(subtitle: String?, artworkURLs: [URL]) {
        if artworkURLs != self.artworkURLs { loadArtwork(artworkURLs) }
        guard subtitle != self.subtitle else { return }
        self.subtitle = subtitle
        publish()
    }

    /// Called on every tick: the system runs the clock itself, so it is only told of what it can't work out (pause,
    /// resume, seek, duration). `sample` is nil while the stream has no position: the last one stands.
    func update(isPlaying: Bool, sample: (position: Double, duration: Double)?) {
        guard isActive else { return }
        let now = Date()
        var next = Playback(isPlaying: isPlaying, elapsed: playback.elapsed, duration: playback.duration, date: now)
        if let elapsed = playback.elapsed, playback.isPlaying {
            next.elapsed = elapsed + now.timeIntervalSince(playback.date)
        }
        let expected = next.elapsed
        if !isLive, let sample, sample.duration > 0 {
            next.elapsed = sample.position
            next.duration = sample.duration
        }
        let hasJumped = abs((next.elapsed ?? 0) - (expected ?? 0)) > 2
        let hasNewDuration = abs((next.duration ?? 0) - (playback.duration ?? 0)) > 1
        guard isPlaying != playback.isPlaying || hasJumped || hasNewDuration else { return }
        playback = next
        publish()
    }

    func end() {
        guard isActive else { return }
        isActive = false
        artworkTask?.cancel()
        for entry in targets { entry.command.removeTarget(entry.target) }
        targets = []
        guard Self.current === self else { return }
        Self.current = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        #if os(macOS)
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        #endif
    }

    // MARK: - Information

    private func publish() {
        guard isActive, Self.current === self else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: isLive,
            MPNowPlayingInfoPropertyPlaybackRate: playback.isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
        ]
        info[MPMediaItemPropertyArtist] = subtitle
        info[MPMediaItemPropertyArtwork] = artwork
        info[MPMediaItemPropertyPlaybackDuration] = playback.duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = playback.elapsed
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        #if os(macOS)
        center.playbackState = playback.isPlaying ? .playing : .paused
        #endif
        let commands = MPRemoteCommandCenter.shared()
        let isSeekable = playback.duration != nil
        commands.skipForwardCommand.isEnabled = isSeekable
        commands.skipBackwardCommand.isEnabled = isSeekable
        commands.changePlaybackPositionCommand.isEnabled = isSeekable
    }

    /// The previous artwork stays until the new one has loaded.
    private func loadArtwork(_ urls: [URL]) {
        artworkURLs = urls
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            for url in urls {
                guard let image = await ImageLoader.shared.image(for: url, maxPixelSize: 600) else { continue }
                guard !Task.isCancelled, let self else { return }
                artwork = Self.artwork(from: CGImageBox(image))
                publish()
                return
            }
        }
    }

    /// Outside the main actor: the system asks for the picture on a queue of its own.
    nonisolated private static func artwork(from box: CGImageBox) -> MPMediaItemArtwork {
        let size = CGSize(width: box.image.width, height: box.image.height)
        return MPMediaItemArtwork(boundsSize: size) { @Sendable _ in
            #if os(macOS)
            return NSImage(cgImage: box.image, size: size)
            #else
            return UIImage(cgImage: box.image)
            #endif
        }
    }

    // MARK: - Commands

    private func register(_ commands: Commands) {
        let center = MPRemoteCommandCenter.shared()
        let interval = Self.skipInterval
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: interval)]
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: interval)]
        add(center.playCommand) { _ in commands.setPlaying(true) }
        add(center.pauseCommand) { _ in commands.setPlaying(false) }
        add(center.togglePlayPauseCommand) { _ in commands.toggle() }
        add(center.skipForwardCommand) { _ in commands.skip(interval) }
        add(center.skipBackwardCommand) { _ in commands.skip(-interval) }
        add(center.changePlaybackPositionCommand) { position in
            if let position { commands.seek(position) }
        }
    }

    /// `action` gets the position asked for, with the command that has one.
    private func add(_ command: MPRemoteCommand, action: @escaping @MainActor @Sendable (Double?) -> Void) {
        let target = command.addTarget { @Sendable event in
            let position = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime
            Task { @MainActor in action(position) }
            return .success
        }
        targets.append((command, target))
    }
}

// MARK: - VLC

extension VLCPlayerController {
    func beginNowPlaying(_ request: PlaybackRequest) {
        nowPlaying.begin(request, commands: .init(
            setPlaying: { [weak self] in self?.remoteToggle(playing: $0) },
            toggle: { [weak self] in self?.remoteToggle(playing: nil) },
            skip: { [weak self] in self?.jump(seconds: Int32($0)) },
            seek: { [weak self] in self?.seek(toSeconds: $0) }
        ))
    }

    func updateNowPlaying() {
        nowPlaying.update(isPlaying: isPlaying, sample: progressSample)
    }

    /// Play, pause or toggle (nil) from the system's controls. A press of the Siri Remote's Play/Pause may reach
    /// the app both as a press and as a command: only the first of the two counts.
    private func remoteToggle(playing: Bool?) {
        guard Date.now.timeIntervalSince(nowPlaying.lastToggle) > Self.samePressInterval,
              playing != player.isPlaying else { return }
        togglePlayPause()
        nowPlaying.lastRemoteToggle = .now
    }

    #if os(tvOS)
    /// A command from the system's controls has just paused or resumed (see `remoteToggle(playing:)`).
    var wasJustToggledRemotely: Bool {
        Date.now.timeIntervalSince(nowPlaying.lastRemoteToggle) <= Self.samePressInterval
    }
    #endif

    private static let samePressInterval = 0.4

    private func seek(toSeconds seconds: Double) {
        guard let duration = progressSample?.duration, duration > 0 else { return }
        seek(to: Float(min(max(seconds / duration, 0), 1)))
    }
}
