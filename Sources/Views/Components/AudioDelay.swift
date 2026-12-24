import SwiftUI

/// The audio offset applied by the VLC player, in milliseconds: positive plays the sound later, negative
/// earlier. Kept per device, as it depends on the device's audio output.
enum AudioDelay {
    static let key = "audioDelayMilliseconds"
    static let range = -1000...1000
    static let step = 50

    static var milliseconds: Int {
        get { UserDefaults.standard.integer(forKey: key) }
        set { UserDefaults.standard.set(min(max(newValue, range.lowerBound), range.upperBound), forKey: key) }
    }

    static func label(_ value: Int) -> String {
        value == 0 ? String(localized: "No offset") : "\(value > 0 ? "+" : "")\(value) ms"
    }
}

#if !os(tvOS)
/// The player's audio sync menu: the current offset, nudges of 50 ms either way and a reset.
struct AudioDelayMenu: View {
    @Binding var delay: Int
    /// The menu opens: the player keeps its controls up meanwhile.
    var onOpen: () -> Void = {}

    var body: some View {
        Menu {
            Section("Audio sync") {
                Button("Sound earlier (−50 ms)", systemImage: "minus") { nudge(-AudioDelay.step) }
                Button("Sound later (+50 ms)", systemImage: "plus") { nudge(AudioDelay.step) }
                if delay != 0 {
                    Button("No offset", systemImage: "arrow.counterclockwise") { delay = 0 }
                }
            }
            Text(AudioDelay.label(delay))
        } label: {
            Image(systemName: delay == 0 ? "waveform" : "waveform.badge.exclamationmark")
                .font(.title2)
        }
        .menuIndicator(.hidden)
        .fixedSize()
        .simultaneousGesture(TapGesture().onEnded { onOpen() })
        .accessibilityLabel("Audio sync")
    }

    private func nudge(_ step: Int) {
        delay = min(max(delay + step, AudioDelay.range.lowerBound), AudioDelay.range.upperBound)
    }
}
#endif

/// Settings: the audio offset used by the VLC player, adjustable by 50 ms steps on every platform.
struct AudioSyncSection: View {
    @AppStorage(AudioDelay.key) private var delay = 0

    var body: some View {
        Section {
            #if os(tvOS)
            // No stepper on Apple TV: pick the offset from the list.
            Picker("Audio sync", selection: $delay) {
                ForEach(Array(stride(from: AudioDelay.range.lowerBound, through: AudioDelay.range.upperBound,
                                     by: AudioDelay.step)), id: \.self) { value in
                    Text(AudioDelay.label(value)).tag(value)
                }
            }
            #else
            Stepper(value: $delay, in: AudioDelay.range, step: AudioDelay.step) {
                LabeledContent("Audio sync", value: AudioDelay.label(delay))
            }
            #endif
            if delay != 0 {
                Button("No offset") { delay = 0 }
            }
            #if !os(macOS)
            AudioLatencyRows()
            #endif
        } header: {
            Text("Playback")
        } footer: {
            Text("If the sound is ahead of the picture, play it later; if it lags behind, play it earlier.")
        }
    }
}
