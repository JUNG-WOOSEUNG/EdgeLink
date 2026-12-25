<p align="center">
  <img src="docs/images/icon.png" width="128" alt="EdgeLink app icon">
</p>

<h1 align="center">EdgeLink</h1>

<p align="center">
  <b>Your Mac keyboard and trackpad, now on your iPhone too.</b><br>
  Push the pointer past the screen edge and you're controlling your iPhone. Nothing to install on the iPhone.
</p>

<p align="center">
  <a href="README.md">한국어</a> · <b>English</b>
</p>

<p align="center">
  <a href="https://github.com/ai-creator-zom/EdgeLink/releases/latest"><img src="https://img.shields.io/github/v/release/ai-creator-zom/EdgeLink?label=download&color=0077B6" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-0077B6" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/iOS-13%2B-0077B6" alt="iOS 13 or later">
  <img src="https://img.shields.io/badge/Swift-6-F05138" alt="Swift 6">
  <img src="https://img.shields.io/badge/status-beta-FFC107" alt="Beta">
  <img src="https://img.shields.io/badge/license-MIT-lightgrey" alt="MIT">
</p>

<p align="center">
  <img src="docs/images/en/hero.png" width="820" alt="EdgeLink's Arrangement settings and the menu bar popover while controlling an iPhone">
</p>

---

## What EdgeLink does

No more taking your hands off the keyboard to pick up your iPhone just to answer a message or copy a verification code.

Put your iPhone next to your Mac and push the pointer past that edge of the screen. From then on, your Mac's keyboard and trackpad control the iPhone. Push back the other way and you're on your Mac again. It's like having your iPhone as one more display.

### What Universal Control can't do: iPhone

Apple's Universal Control lets you share a Mac keyboard and trackpad with other devices, but **only between Macs and iPads**. The iPhone, the device you reach for most at your desk, is left out.

EdgeLink fills that gap. **Share your Mac keyboard and trackpad with your iPhone.**

| | Universal Control | EdgeLink |
| --- | :---: | :---: |
| Mac ↔ iPad | Yes | Yes |
| **Mac ↔ iPhone** | **No** | **Yes** |
| Push past the screen edge to switch | Yes | Yes |
| App on the other device | Not needed | Not needed |
| Same Apple Account | Required | Not required |

- **Nothing to install on the iPhone.** Your Mac connects to the iPhone as a Bluetooth keyboard and mouse. To the iPhone it's just an ordinary wireless keyboard and mouse, so no app or profile is needed.
- **You still look at the iPhone's own screen.** This isn't mirroring. Only the controls come from your Mac.
- **Your input never leaves your desk.** Keystrokes go only to the iPhone over Bluetooth and are never stored.

## Install

1. Download `EdgeLink.dmg` from [Releases](https://github.com/ai-creator-zom/EdgeLink/releases/latest).
2. Open the DMG and drag EdgeLink to the Applications folder.
3. Open EdgeLink from Applications to start setup. The four steps below take about three minutes.

<p align="center">
  <img src="docs/images/en/diagram-onboarding.png" width="780" alt="Four setup steps: 1 Mac permissions, 2 Connect iPhone, 3 Arrangement, 4 Practice">
</p>

| Step | What you do |
| --- | --- |
| 1. Mac permissions | Allow Bluetooth, Accessibility and Input Monitoring. They're needed to send your keystrokes to the iPhone. |
| 2. Connect iPhone | Pair with your Mac in Settings › Bluetooth on the iPhone, then turn on AssistiveTouch. AssistiveTouch is an accessibility feature that shows a pointer on the iPhone screen. |
| 3. Arrangement | Choose which side of your Mac (left, right, top or bottom) the iPhone is on. |
| 4. Practice | Switch over and back for real to get the feel of it. |

This beta isn't notarized by Apple yet, so macOS may block it the first time you open it. If that happens, click "Open Anyway" near the bottom of System Settings › Privacy & Security.

The app follows your macOS language: Korean on a Korean system, English everywhere else.

**Requirements**: a Mac with macOS 13 Ventura or later, and an iPhone with iOS 13 or later (iPad needs iPadOS 13.4 or later).

## How to use it

### Switching over and back

Push the pointer past the screen edge on the side where your iPhone sits, and you're controlling the iPhone. To come back, push past the opposite edge of the iPhone screen or press the shortcut.

<p align="center">
  <img src="docs/images/en/diagram-switching.png" width="660" alt="Switch between controlling the Mac and the iPhone by pushing past the edge or pressing ⌃⌥⌘Space. Safeguards bring you back to the Mac automatically">
</p>

- When you start pushing against the edge, a blue glass pill peeks out to show where you'll go. You can set how hard you need to push in Settings.
- Multiple displays work too. Any outer edge that doesn't touch another display can be used.
- Screen corners are left alone so they don't clash with Hot Corners, and you won't switch while dragging a file or window.
- When you come back to the Mac, the pointer appears at the height where the iPhone pointer was. If it's off, calibrate once in Settings › Arrangement › "Calibrate Return Position".
- In the situations in the box on the right, **you're brought back to the Mac right away, without pressing anything.** See "Safe to use" below.

### Input

| On the Mac | On the iPhone |
| --- | --- |
| Keyboard | Types as-is. Switch input languages with Caps Lock |
| Click · drag · right-click | As-is |
| Two-finger scroll | Vertical and horizontal scrolling. The Home Screen moves one page at a time |
| Volume and playback keys | iPhone volume and playback (when turned on in Settings) |
| `⌃⌥⌘V` Type Clipboard | Types text you copied on the Mac into the iPhone (letters, numbers and symbols) |

### Shortcuts

| Action | Default shortcut |
| --- | --- |
| Switch Mac ↔ iPhone | `⌃⌥⌘Space` |
| Type the clipboard on the iPhone | `⌃⌥⌘V` |
| Turn edge switching on/off | `⌃⌥⌘E` |

You can change every shortcut in Settings › Input. If one clashes with a macOS shortcut, you're told before it's saved.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screens/en/popover-connected-mac.png" alt="Menu bar popover: connected, controlling Mac"></td>
    <td width="50%"><img src="docs/screens/en/onboarding-6.png" alt="Setup: choosing the edge your iPhone is on"></td>
  </tr>
  <tr>
    <td align="center"><sub>Menu bar popover: connection status and the device you're controlling</sub></td>
    <td align="center"><sub>Setup: choose the side your iPhone is on</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screens/en/settings-input.png" alt="Settings Input tab"></td>
    <td><img src="docs/screens/en/settings-general.png" alt="Settings General tab"></td>
  </tr>
  <tr>
    <td align="center"><sub>Settings › Input: shortcuts and input options</sub></td>
    <td align="center"><sub>Settings › General: open at login, switching sensitivity, permissions</sub></td>
  </tr>
</table>

Dark mode and screens for each situation, such as a failed connection or a permission turned off, are all in [docs/screens/en](docs/screens/en/README.md).

## Safe to use

EdgeLink handles your keystrokes, so making sure input never goes somewhere unexpected comes first.

### Safeguards: these bring you straight back to the Mac

| Situation | Why |
| --- | --- |
| A password field opens on the Mac | So your password never goes to the iPhone |
| You lock the screen (`⌃⌘Q`), or the screen saver or a user switch kicks in | So input doesn't carry on while you're away |
| Bluetooth disconnects or stops responding | So input never ends up going nowhere |
| Accessibility or Input Monitoring is turned off | Without them, Mac input can't be held back |
| A display is connected or disconnected, or the Mac sleeps | Because the screen arrangement changes |

All pressed keys are released on the way back, so no key is left stuck down on the Mac.

### Privacy

| Item | What EdgeLink does |
| --- | --- |
| Keystrokes · clipboard contents | Never stored. Sent to the iPhone over Bluetooth only while you're controlling it. |
| Connection log | Only connection steps and errors, with the end of device addresses masked (`A4:83:5C:**:**:**`). |
| Who can connect | Only the iPhone you chose connects automatically. If an unknown device tries to connect, you're asked first. |
| Internet | Used only to check for new versions. You can turn this off in Settings › About. |

### Automatic updates

When the app starts, and once a day while it's running, EdgeLink checks this repository for a new version. If there is one, you'll see an update window and a notice at the top of the popover. Click "Update" and it installs in this order:

<p align="center">
  <img src="docs/images/en/diagram-update.png" width="450" alt="Automatic update: check for a new version → update window → download DMG → verify it's signed with the same certificate → swap in and relaunch">
</p>

The download is installed **only if it's signed with the same certificate as the current app**, so a tampered file never gets installed. If swapping fails, the previous app is restored.

## FAQ

<details>
<summary>How is this different from Universal Control?</summary>

Universal Control only works between Macs and iPads. EdgeLink turns your Mac into a Bluetooth keyboard and mouse, so it can control an iPhone too (see the comparison table above). It can't drag files between devices the way Universal Control can, though.
</details>

<details>
<summary>Can Type Clipboard send non-Latin text?</summary>

Not yet. It types one key at a time like a keyboard, so it can only send letters, numbers and symbols. If the text contains characters it can't type, you'll see which ones will be left out before sending. Typing directly on the keyboard works in any input language.
</details>

<details>
<summary>Can I use it on a work Mac?</summary>

Not if company policy (MDM, device control) blocks the permissions or Bluetooth keyboards. When the app detects this, it prepares a note you can send to your administrator.
</details>

## Known issues

- After turning the iPhone's Bluetooth off and on, reconnecting can take a long time or fail. The menu bar freeze this used to cause is fixed; the reconnection itself is still being looked into.
- Trackpad swipes and pinches aren't sent to the iPhone. Open the iPhone's Home Screen or Control Center by clicking the gray AssistiveTouch button on screen.

---

## How it works

> From here on, the content is for developers.

### Architecture

Input flows from top to bottom in the diagram. The EdgeLink app intercepts Mac input and, only while you're controlling the iPhone, turns it into Bluetooth keyboard and mouse signals (HID reports) for the iPhone.

<p align="center">
  <img src="docs/images/en/diagram-architecture.png" width="520" alt="Architecture: keyboard and trackpad → event tap → InputRouter → HID report conversion → edgelink-hid helper → IOBluetooth → iPhone">
</p>

| Component | What it does |
| --- | --- |
| Event tap (CGEventTap) | Receives the Mac's key, mouse and scroll input. While controlling the iPhone, it swallows input so it doesn't reach the Mac. |
| InputRouter · SwitchEngine | Decides whether you've pushed past the edge far enough, and works out where to put the Mac pointer on the way back. |
| HID report conversion | Turns Mac key codes into USB HID usage codes, and trackpad movement and scrolling into mouse reports. |
| edgelink-hid | A separate process that only handles the Bluetooth connection and report writes. It's split out so the app UI and the return to Mac keep working even when the macOS Bluetooth library stalls for seconds. |

### The path of a single input

A key press travels in the numbered order shown. The app and helper exchange short messages over a pipe, and the helper writes each report to the iPhone immediately instead of batching.

<p align="center">
  <img src="docs/images/en/diagram-input-path.png" width="780" alt="Input path: 1 key event → 2 app sends a report message to the helper → 3 helper writes to the iPhone on the interrupt channel → 4 iPhone replies with keyboard LED state → 5 helper sends state and heartbeat to the app">
</p>

- Measured on real devices, the Mac-side write takes 0.03 ms on average and 0.09 ms at most.
- The app watches the helper through a heartbeat every second. If it stops, the app first returns control to the Mac, then relaunches only the helper and reconnects.

### Bluetooth connection sequence

The Mac announces itself to the iPhone as a "keyboard + mouse" device, and the connection is done once two channels are open.

<p align="center">
  <img src="docs/images/en/diagram-bluetooth.png" width="640" alt="Bluetooth connection: register HID service in SDP → baseband connection → control channel 0x11 → interrupt channel 0x13 → recognized as an HID device">
</p>

If the connection drops, EdgeLink tries again after a delay. If the iPhone doesn't respond (for example, it isn't nearby), it calls just once and stops, then waits for you to reconnect or for the iPhone to connect first (only the device you chose).

### HID reports

| Report ID | Device | Contents |
| --- | --- | --- |
| 1 | Keyboard | 1 modifier byte + 1 reserved byte + 6 keys, 1 LED output byte |
| 2 | Mouse | 8 buttons + X · Y · wheel · horizontal scroll (each −127 to 127) |
| 3 | Consumer Control | One 16-bit usage code (volume, playback, etc.) |

## Building from source

Command Line Tools (Swift 5.10 or later) are enough; Xcode isn't required.

```sh
./scripts/build-app.sh          # debug app → build/EdgeLink.app (helper included, signed with the same certificate)
./scripts/test.sh               # unit tests
./scripts/make-dmg.sh --build   # release build and drag-to-install DMG → build/EdgeLink.dmg
./scripts/release.sh 0.4.0 -F notes.md   # bump version → test → DMG → tag → GitHub release
./scripts/render-diagrams.sh    # docs/diagrams sources → README images (Korean and English)
```

```
Sources/
├── EdgeLink/          menu bar app (SwiftUI): UI, InputRouter, updates
├── EdgeLinkCore/      shared by app and helper: Bluetooth HID, reports, switching, layout, localization
├── edgelink-hid/      Bluetooth helper executable
└── bthid/             command-line tool for connection testing
Resources/en.lproj/    English strings (keys are the Korean source text)
Tests/EdgeLinkCoreTests/   unit tests (Swift Testing)
docs/                  design, dev log, screenshots, diagram sources
```

Localization: UI text is written in Korean in the code and wrapped in `L("…")`. On a non-Korean system the English text comes from `Resources/en.lproj/Localizable.strings`. `L10nCoverageTests` fails if any Korean string isn't wrapped or is missing its English translation.

Developer options: `EDGELINK_SNAPSHOT=<folder>` (save every screen as PNG), `EDGELINK_SHOW_DIALOG=<name>` (open a dialog as a real window), `EDGELINK_UPDATE_FEED=<url>` (change the update feed), `EDGELINK_LANG=en|ko` (force the UI language).

The design is in [docs/DESIGN.md](docs/DESIGN.md) and the dev log in [docs/DEVLOG.md](docs/DEVLOG.md) (both in Korean). Please file bugs and ideas in [Issues](https://github.com/ai-creator-zom/EdgeLink/issues), in English or Korean.

## Support

EdgeLink is built by one person and released for free. If it's useful to you, you can cheer it on with a coffee. Every feature stays available either way.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy_Me_a_Coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=000)](https://buymeacoffee.com/ai.creator.zom)
[![Kakao Pay](https://img.shields.io/badge/Kakao_Pay-FFEB00?style=for-the-badge&logo=kakao&logoColor=000)](https://qr.kakaopay.com/Ej8eYI4W9)

Buy Me a Coffee accepts international cards. Kakao Pay is for users in Korea and opens on a phone. In the app, the same pages are in Settings › About › Support.

## License

MIT License. See [LICENSE](LICENSE) for details.

<sub>iPhone, iPad, Mac, macOS and AssistiveTouch are trademarks of Apple Inc. EdgeLink is an independent project and is not affiliated with Apple.</sub>
