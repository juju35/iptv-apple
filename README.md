<p align="center"><img src="docs/icon.png" width="128" alt="Zaptiva icon"></p>

# Zaptiva

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/julienstep9)

Streaming-style IPTV client for **iOS, macOS and Apple TV (tvOS)**, built with SwiftUI and AVKit.

Supports two provider protocols:

- **Xtream Codes** — username / password (`player_api.php`)
- **Stalker / Ministra portals** — MAC-address authentication (handshake + `create_link`)

Multiple providers can be configured; switch the active one in Settings.

## Features

- Dark, cinematic home screen: hero banner + horizontal carousels (Live TV, Movies, Series, per-category rows)
- Browse tabs with grid, category filter and search
- Detail view: poster, plot, rating, seasons/episodes for series, short EPG for live channels (Xtream)
- Full-screen playback via AVPlayer (HLS live streams, VOD mp4/mkv), AirPlay enabled
- Audio languages and subtitles: preferred audio and subtitle languages in Settings, picked when a stream starts (both engines); the player's audio & subtitles menu switches track while watching and the choice becomes the next videos' language (system player menu, VLC controls, iPhone Duo controls, Select held on Apple TV with VLC)
- Provider form with connection test and automatic MAC formatting/validation
- Providers synced across devices via iCloud Key-Value Store (UserDefaults fallback; active provider stays per-device)
- Now Playing on both engines: title, programme or episode, artwork and progress on the iPhone's Apple TV remote, in Control Center and on the lock screen, with play/pause, ±10 s and seeking
- iPhone Duo fold-aware player (iOS 27.1+), on both the system and VLC engines: half-fold the device during playback and the layout follows the fold's reserved division region — laptop/tabletop (horizontal fold): video above, playback controls (play/pause, ±10 s, scrubber, LIVE badge) below; book (vertical fold): video and controls side by side
- Demo from the welcome screen (Try the demo): made-up catalog, Apple's sample stream, nothing saved
- Providers and settings synced through iCloud; no account, no analytics, no tracking ([privacy policy](PRIVACY.md))
- Localized in English, French, Spanish and German (String Catalog: `Sources/Resources/Localizable.xcstrings`)

## Screenshots

| Home | Movies | Series | Live TV |
| --- | --- | --- | --- |
| ![Home](screenshots/iphone-01-home.png) | ![Movies](screenshots/iphone-02-movies.png) | ![Series](screenshots/iphone-03-detail.png) | ![Live TV](screenshots/iphone-04-live.png) |

**iPhone Duo**: cover screen, inner screen open flat, player half folded as a book and on a table (laptop mode)

| Cover screen | Open flat | Half folded, book | Half folded, laptop |
| --- | --- | --- | --- |
| ![Cover screen](screenshots/duo-01-cover.png) | ![Open flat](screenshots/duo-02-open.png) | ![Book](screenshots/duo-03-player-book.png) | ![Laptop](screenshots/duo-04-player-tabletop.png) |

**Apple TV**: native tvOS design (focus lift on posters, full-screen details, a Search tab, Continue Watching on the
Top Shelf when the app's icon is focused)

| Home | Series | Live TV | Search |
| --- | --- | --- | --- |
| ![Home](screenshots/tv-01-home.png) | ![Series](screenshots/tv-03-detail.png) | ![Live TV](screenshots/tv-04-live.png) | ![Search](screenshots/tv-05-search.png) |

**iPad**

![iPad](screenshots/ipad-01-home.png)

Taken by `scripts/screenshots.sh` from the app's demo mode (made-up channels, films and series, no network) on fresh
simulators, the iPhone Duo folded with [duoctl](https://github.com/skarol/duoctl); the Screenshots workflow takes them
again when the app changes. Full-size App Store copies are in [`appstore/screenshots`](appstore/screenshots).

## Project structure

```
project.yml            # XcodeGen spec — 3 targets: IPTV (iOS), IPTV-macOS, IPTV-tvOS
design/                # Icon renderer (render_icons.py)
scripts/               # Dead-code check, screenshots
Sources/
  App/                 # App entry point, theme
  Models/              # Provider, MediaItem, Episode, EPG, errors
  Clients/             # IPTVClient protocol, XtreamClient, StalkerClient
  Store/               # AppStore (providers + content loading)
  Views/               # Home, Browse, Detail, Player, Settings, components
  Demo/                # Screenshot demo mode (-demo YES -demoScreen …)
```

All three targets share the same `Sources/` tree; platform differences are handled with `#if os(...)` shims.

## Build

Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
xcodegen generate
open IPTV.xcodeproj
```

Pick the scheme for your platform: `IPTV` (iOS), `IPTV-macOS`, or `IPTV-tvOS`.

## Release

Bump `MARKETING_VERSION` in `project.yml`, add its `## x.y.z` section to [CHANGELOG.md](CHANGELOG.md) and push to
`main`: the Release workflow tags `vx.y.z`, publishes a GitHub release with an iOS simulator build and an ad-hoc
signed macOS app, and — with an App Store Connect API key in the `APP_STORE_CONNECT_KEY`, `APP_STORE_CONNECT_KEY_ID`
and `APP_STORE_CONNECT_ISSUER_ID` secrets and the `APPLE_TEAM_ID` variable — uploads the iOS, tvOS and macOS builds
to TestFlight. The build number is the commit count.

## Adding a provider

- **Xtream**: server URL like `http://host:8080`, plus username and password.
- **Stalker**: portal URL like `http://host/stalker_portal` (or ending in `/c`), plus the MAC address registered with the provider (`00:1A:79:…`). The client sends the MAG-style User-Agent and `mac` cookie expected by Ministra portals.

> `NSAllowsArbitraryLoads` is enabled because most IPTV portals are plain HTTP.

## App Store

- Privacy policy: [PRIVACY.md](PRIVACY.md); review notes (demo, ATS): [`appstore/review-notes.md`](appstore/review-notes.md)
- Zaptiva doesn't provide any content: users bring their own provider's subscription.

## License

MIT — © juju35

## Support

If you find this project useful, you can support its development:

<a href="https://buymeacoffee.com/julienstep9"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me a Coffee" height="50"></a>
