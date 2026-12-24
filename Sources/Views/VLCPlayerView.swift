import SwiftUI
// VLCKitSPM only re-exports MobileVLCKit / TVVLCKit / VLCKit (@_exported), which the analyzer
// reads as an unused import; it is the module the package exposes, so keep it.
// swiftlint:disable:next unused_import
import VLCKitSPM

// MARK: - Video surface

/// Platform view VLC renders into.
#if os(macOS)
/// VLC adds its own video view inside the drawable; keep it matched to our bounds when the sheet
/// or window resizes, otherwise the picture stays at its initial size.
private final class VLCDrawableView: NSView {
    override func layout() {
        super.layout()
        for subview in subviews {
            subview.frame = bounds
        }
    }
}

struct VLCVideoSurface: NSViewRepresentable {
    let controller: VLCPlayerController

    func makeNSView(context: Context) -> NSView {
        let view = VLCDrawableView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
        controller.player.drawable = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
#else
/// Hosts the controller's persistent `videoView`; the newest surface takes it.
struct VLCVideoSurface: UIViewRepresentable {
    let controller: VLCPlayerController

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .black
        container.isUserInteractionEnabled = false
        attach(to: container)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        // Only take the video back when no other surface has it (both exist during a transition).
        if controller.videoView.superview == nil { attach(to: container) }
    }

    private func attach(to container: UIView) {
        let videoView = controller.videoView
        videoView.frame = container.bounds
        container.addSubview(videoView)
    }
}
#endif

// MARK: - View

/// VLC-backed player with minimal transport controls, used for containers AVFoundation can't play.
struct VLCPlayerView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var guide: EPGStore
    @Environment(\.dismiss) private var dismissPresentation
    @Environment(\.closePlayer) private var closePlayer
    let request: PlaybackRequest

    @State private var controller = VLCPlayerController()
    @State private var controlsVisible = true
    @Environment(\.channelSwitcher) private var channelSwitcher
    @State private var hideControlsTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            playerLayout

            UpNextButton(sample: { controller.progressSample }, ended: controller.didEnd)

            if let message = controller.errorMessage {
                errorOverlay(message)
            } else if controller.isBuffering {
                ProgressView().tint(.white)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear {
            controller.start(request)
            scheduleHide()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                saveProgress()
            }
        }
        .task {
            // The programme on now changes while the channel plays.
            while !Task.isCancelled {
                await describeNowPlaying()
                try? await Task.sleep(for: .seconds(10))
            }
        }
        .onDisappear {
            hideControlsTask?.cancel()
            saveProgress()
            controller.stop()
        }
        .onChange(of: controller.isPlaying) { _, playing in
            if playing { scheduleHide() } else { controlsVisible = true }
        }
        .onChange(of: controller.audioDelay) { scheduleHide() }
        .onChange(of: controller.currentAudioTrack) { scheduleHide() }
        .onChange(of: controller.currentSubtitleTrack) { scheduleHide() }
    }

    /// Closes the player: the macOS window overlay's action, else the sheet / full-screen cover.
    private func dismiss() {
        if let closePlayer { closePlayer() } else { dismissPresentation() }
    }

    private func saveProgress() {
        guard let context = request.progress, let sample = controller.progressSample else { return }
        store.recordProgress(context, position: sample.position, duration: sample.duration)
    }

    /// The episode, or the live channel's programme with its poster, for the system's Now Playing.
    private func describeNowPlaying() async {
        let programme = request.channel.flatMap { guide.current(for: $0)?.title }
        var artwork = [request.artworkURL, request.fallbackArtworkURL].compactMap { $0 }
        if let programme, let poster = await TitleExtrasLoader.load(programme: programme)?.posterURL {
            artwork.insert(poster, at: 0)
        }
        guard !Task.isCancelled else { return }
        controller.nowPlaying.describe(subtitle: programme ?? request.subtitle, artworkURLs: artwork)
    }

    // MARK: Layouts

    /// iPhone Duo half-folded: video and controls on either side of the fold (iOS 27.1+).
    @ViewBuilder
    private var playerLayout: some View {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            FoldAwarePlayerLayout {
                VLCVideoSurface(controller: controller)
            } controls: {
                FoldControlsPanel(
                    title: request.title,
                    artworkURL: request.artworkURL,
                    request: request,
                    isPlaying: controller.isPlaying,
                    isSeekable: controller.isSeekable,
                    position: Binding(
                        get: { Double(controller.displayedPosition) },
                        set: { controller.scrub(to: Float($0)) }
                    ),
                    elapsed: controller.scrubTimeText ?? controller.elapsedText,
                    remaining: controller.remainingText,
                    onScrubbingChanged: { editing in if !editing { controller.commitScrub() } },
                    onPlayPause: { controller.togglePlayPause() },
                    onSkip: { controller.jump(seconds: Int32($0)) },
                    onClose: { dismiss() },
                    trackChoice: controller.trackChoice
                )
            } flat: {
                flatPlayer
            }
        } else {
            flatPlayer
        }
        #else
        flatPlayer
        #endif
    }

    /// Full-screen video with overlaid controls that hide while playing.
    private var flatPlayer: some View {
        ZStack {
            VLCVideoSurface(controller: controller)
                #if !os(tvOS)
                // On the video itself, always laid out at its full size and only faded in and out: it
                // never resizes as the status bar and the controls come and go.
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: 0.35),
                                           .init(color: .black.opacity(0.65), location: 0.6),
                                           .init(color: .black.opacity(0.85), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .opacity(controlsVisible && controller.errorMessage == nil ? 1 : 0)
                        .animation(.easeInOut(duration: 0.25), value: controlsVisible)
                        .allowsHitTesting(false)
                }
                #endif
                .ignoresSafeArea()

            #if !os(tvOS)
            // A SwiftUI layer takes the taps: a UIKit / AppKit view under a SwiftUI gesture keeps them.
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { toggleControls() }
            #endif

            #if os(tvOS)
            // The system player's transport, driven from the remote.
            if controller.errorMessage == nil {
                TVTransportOverlay(controller: controller, request: request, switcher: channelSwitcher,
                                   onClose: dismiss)
            }
            #else
            if controlsVisible && controller.errorMessage == nil {
                controls
            }
            #endif
        }
        #if os(iOS)
        .statusBarHidden(!controlsVisible)
        .persistentSystemOverlays(controlsVisible ? .automatic : .hidden)
        #endif
    }

    // MARK: Controls

    private var controls: some View {
        VStack {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title)
                }
                .buttonStyle(.plain)
                Spacer()
                if channelSwitcher != nil {
                    ChannelSwitchBar()
                }
                Spacer()
                #if os(macOS)
                FullScreenButton()
                #endif
            }
            .padding()

            Spacer()

            VStack(spacing: 12) {
                NowPlayingInfo(request: request)

                HStack(spacing: 28) {
                    if controller.isSeekable {
                        Button { controller.jump(seconds: -10) } label: {
                            Image(systemName: "gobackward.10").font(.title2)
                        }
                    }
                    Button { controller.togglePlayPause() } label: {
                        Image(systemName: controller.isPlaying ? "pause.fill" : "play.fill")
                            .font(.largeTitle)
                    }
                    if controller.isSeekable {
                        Button { controller.jump(seconds: 10) } label: {
                            Image(systemName: "goforward.10").font(.title2)
                        }
                    }
                    #if !os(tvOS)
                    // An open menu keeps the controls (and itself) up for a while; a choice re-arms the usual delay.
                    AudioDelayMenu(delay: $controller.audioDelay) { scheduleHide(after: 15) }
                    TrackMenu(choice: controller.trackChoice) { scheduleHide(after: 15) }
                    #endif
                }
                .buttonStyle(.plain)

                HStack {
                    if controller.isSeekable {
                        Text(controller.scrubTimeText ?? controller.elapsedText).font(.caption.monospacedDigit())
                    } else {
                        Label("LIVE", systemImage: "circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.accent)
                    }
                    #if !os(tvOS)
                    if controller.isSeekable {
                        // Dragging moves the playhead; the stream follows once the finger rests or lifts.
                        Slider(
                            value: Binding(
                                get: { controller.displayedPosition },
                                set: { controller.scrub(to: $0) }
                            ),
                            in: 0...1,
                            onEditingChanged: { editing in
                                if editing { hideControlsTask?.cancel() } else { controller.commitScrub() }
                            }
                        )
                        .tint(Theme.accent)
                    } else {
                        Spacer()
                    }
                    #else
                    Spacer()
                    #endif
                    Text(controller.remainingText).font(.caption.monospacedDigit())
                }
            }
            .padding()
        }
        .foregroundStyle(.white)
        .transition(.opacity)
    }

    private func errorOverlay(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Playback failed").font(.headline)
            Text(message).font(.subheadline).multilineTextAlignment(.center)
            Text(request.url.absoluteString)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(4)
            Button("Close") { dismiss() }
        }
        .padding(24)
        .frame(maxWidth: 600)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .foregroundStyle(.white)
    }

    private func toggleControls() {
        withAnimation { controlsVisible.toggle() }
        if controlsVisible { scheduleHide() }
    }

    /// Hides the controls a few seconds after they appear while playing.
    /// `seconds`: longer while a menu is open, which a menu closed without a choice doesn't tell.
    private func scheduleHide(after seconds: Double = 4) {
        hideControlsTask?.cancel()
        hideControlsTask = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, controller.isPlaying else { return }
            withAnimation { controlsVisible = false }
        }
    }
}
