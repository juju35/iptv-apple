#if !os(macOS)
import AVFAudio
import SwiftUI

/// Makes up for what VLC leaves of the audio output's latency (HomePod, AirPods, AirPlay). VLC plays the sound
/// earlier by the latency the system announces, but caps it at one second, and reads it only when it opens its
/// output and when the route changes: the rest, and a latency announced late, would be sound behind the picture.
@MainActor
final class AudioLatencyCorrection {
    /// Added to the user's own offset: negative plays the sound earlier.
    private(set) var milliseconds = 0
    var onChange: (() -> Void)?

    /// The latency VLC works with, in seconds; nil until its output is open.
    private var usedByVLC: Double?
    private var checks: Task<Void, Never>?
    private var routeObserver: (any NSObjectProtocol)?

    /// The most VLC's audio output takes into account.
    private static let vlcLimit = 1.0
    /// Seconds between two readings once the output is open: AirPlay can settle late.
    private static let checkDelays: [Double] = [2, 3, 5, 10]
    /// Smaller differences can't be noticed, and changing the offset interrupts the sound.
    private static let threshold = 30

    /// A stream is being opened: VLC will open its output and read the latency again.
    func streamOpened() {
        checks?.cancel()
        usedByVLC = nil
        milliseconds = 0
    }

    /// VLC found an audio track, hence opens its output. Called again for every track.
    func audioStarted() {
        guard usedByVLC == nil else { return }
        latencyReadByVLC()
        guard routeObserver == nil else { return }
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, usedByVLC != nil else { return }
                latencyReadByVLC()
            }
        }
    }

    func end() {
        checks?.cancel()
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
        routeObserver = nil
        usedByVLC = nil
    }

    private func latencyReadByVLC() {
        usedByVLC = min(AVAudioSession.sharedInstance().outputLatency, Self.vlcLimit)
        update()
        checks?.cancel()
        checks = Task { [weak self] in
            for delay in Self.checkDelays {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.update()
            }
        }
    }

    private func update() {
        guard let usedByVLC else { return }
        let session = AVAudioSession.sharedInstance()
        let latency = session.outputLatency
        let missing = Int(((latency - usedByVLC) * 1000).rounded())
        let correction = abs(missing) < Self.threshold ? 0 : -missing
        AudioLatencyReport.save(output: session.currentRoute.outputs.first?.portName ?? "",
                                latency: Int((latency * 1000).rounded()), correction: correction)
        guard abs(correction - milliseconds) >= Self.threshold || (correction == 0 && milliseconds != 0) else { return }
        milliseconds = correction
        debugLog("[Audio] output latency \(Int(latency * 1000)) ms, offset \(correction) ms on top of VLC's")
        onChange?()
    }
}

/// What the audio output announced during the last playback with VLC, for Settings.
enum AudioLatencyReport {
    static let outputKey = "audioLatencyOutput"
    static let latencyKey = "audioLatencyMilliseconds"
    static let correctionKey = "audioLatencyCorrection"

    static func save(output: String, latency: Int, correction: Int) {
        let defaults = UserDefaults.standard
        defaults.set(output, forKey: outputKey)
        defaults.set(latency, forKey: latencyKey)
        defaults.set(correction, forKey: correctionKey)
    }
}

/// Settings: the latency announced by the audio output, and what the app corrects by itself on top of VLC.
struct AudioLatencyRows: View {
    @AppStorage(AudioLatencyReport.outputKey) private var output = ""
    @AppStorage(AudioLatencyReport.latencyKey) private var latency = -1
    @AppStorage(AudioLatencyReport.correctionKey) private var correction = 0

    var body: some View {
        if latency >= 0 {
            LabeledContent("Announced latency", value: output.isEmpty ? "\(latency) ms" : "\(output) · \(latency) ms")
            LabeledContent("Automatic correction", value: AudioDelay.label(correction))
        }
    }
}
#endif
