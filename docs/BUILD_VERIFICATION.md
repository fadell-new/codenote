# Build and Verification Report

This file records actual evidence from the repository's GitHub Actions runs.

## Current status

| Check | Status | Evidence |
|---|---|---|
| Source complete | Yes | 74 tracked files; 38 Swift source/test files |
| Local Windows syntax parse | Passed | Swift 6.4.3 `swiftc -frontend -parse` over every Swift file |
| GitHub Actions macOS build | **Passed** | [Run #47120249666](https://github.com/fadell-new/codenote/actions/runs/47120249666), commit `faaf7cd` |
| XcodeGen project generation | Passed | XcodeGen installed and generated on the macOS runner |
| Unit tests on iPad Simulator | **Passed** | [Run #47120262592](https://github.com/fadell-new/codenote/actions/runs/47120262592) — 20/20, 0 failures |
| IPA artifact produced | **Passed** | CI `Codenote-1.0.1-6.ipa`; release `Codenote-1.0.1.ipa` |
| GitHub Release workflow | **Passed** | [Release v1.0.1](https://github.com/fadell-new/codenote/releases/tag/v1.0.1), [run #47124720515](https://github.com/fadell-new/codenote/actions/runs/47124720515) |
| Bundle resource packaging | **Passed** | `Assets.car`, app icons, `PrivacyInfo.xcprivacy`, PDF document type verified inside the IPA |
| Physical iPad install | **Not tested** | Requires the user's iPad and Apple-ID signing |
| Device-tested PencilKit/PDF behaviour | **Not tested** | Requires a physical iPad and Apple Pencil |

## Environment

- Development OS: Windows (`win32`)
- Git: 2.55.0
- GitHub CLI: 2.106.0, authenticated as `fadell-new`
- Node: 24.20.0 (icon generation and verification scripts only)
- Local syntax toolchain: Swift 6.4.3 Windows
- No local Xcode/iOS SDK
- CI runner: `macos-latest`
- CI Xcode: **26.6**, iOS SDK **26.5**
- Deployment target: **iPadOS 17.0**
- Device family: iPad only (`UIDeviceFamily = [2]`)
- Bundle ID: `com.codenote.app`

## First build failure and fixes

Run #47109788982 (commit `d17956a`) failed after 46 seconds:

1. **`NSTextTable` / `NSTextTableBlock` unavailable in the iOS 26.5 SDK Swift overlay.**
   - The feature report originally assumed UIKit exposed these classes. The compiler disproved it.
   - Replaced the table insertion with a tab-aligned editable text table using `NSTextTab` and a header background. Documentation was corrected to describe this honestly.
2. **`StorageManager.exportsDirectory` used `cacheRoot()` as an instance member.**
   - Qualified it as `StorageManager.cacheRoot()`.

Run #47110186268 (commit `8ed7d89`) compiled and packaged successfully, and tests passed. However, inspection of the IPA showed only the binary, Info.plist, and PkgInfo.

3. **Resource phase missing.** XcodeGen receives resources through `sources`, not a separate `resources` key. Added `Resources` to `sources`. Run #47111673868 then contained:
   - `Assets.car`
   - `AppIcon76x76@2x~ipad.png`
   - `PrivacyInfo.xcprivacy`
   - the correct launch colour and document type metadata
4. **Swift concurrency warning** in rich-text loading. Replaced the cross-actor `NSAttributedString` transfer with an immutable `@unchecked Sendable` snapshot box. The final build's only warning is Apple's harmless AppIntents metadata note (the app does not use AppIntents).

## Verified artifacts

### Durable release (v1.0.1)

| Field | Value |
|---|---|
| Release | [Codenote v1.0.1](https://github.com/fadell-new/codenote/releases/tag/v1.0.1) |
| Release build | [Run #47124720515](https://github.com/fadell-new/codenote/actions/runs/47124720515) |
| Build verification | [Run #47120249666](https://github.com/fadell-new/codenote/actions/runs/47120249666) |
| Tests | [Run #47120262592](https://github.com/fadell-new/codenote/actions/runs/47120262592) — 20/20 |
| Artifact | `Codenote-1.0.1.ipa` |
| Size | 1,594,505 bytes |
| SHA-256 | `eca94a4d751d5e97e40d90755c418c011147f7079108f8421a4bb95766c316a6` |
| Local hash check | Matches the release `.sha256` file |
| Bundle ID | `com.codenote.app` |
| Display name | Codenote |
| Version | 1.0.1 (build 2) |
| Minimum OS | 17.0 |
| Bundle checks | `Assets.car`, app icon, `PrivacyInfo.xcprivacy` present |

### CI artifact from the verified build

| Field | Value |
|---|---|
| CI artifact | `Codenote-1.0.1-6.ipa` |
| Size | 1,594,502 bytes |
| SHA-256 | `91dab88258a82dbdbb1394c46863bfb66f770a416b0ddbed176878482e76aa9c` |
| Version | 1.0.1 (build 6) |

### Previous release (v1.0.0)

| Field | Value |
|---|---|
| Release | [Codenote v1.0.0](https://github.com/fadell-new/codenote/releases/tag/v1.0.0) |
| Artifact | `Codenote-1.0.0.ipa` |
| SHA-256 | `cefbe02c5b09cb4831b4bf2f33b5e13f6ef61e3246860ccf8910182194c264c7` |
| Version | 1.0.0 (build 1) |
| Architectures | arm64 (`Mach-O 64-bit`, executable) |
| Device family | iPad |
| Scene manifest | Single window |
| App icon | `AppIcon` present in asset catalog and flattened icon present |
| Privacy manifest | Present |
| Code signing | Intentionally absent |

The app bundle structure was inspected locally by extracting the IPA:

```text
Payload/Codenote.app/
├── Assets.car
├── AppIcon76x76@2x~ipad.png
├── Codenote                  (arm64 Mach-O executable)
├── Info.plist
├── PkgInfo
└── PrivacyInfo.xcprivacy
```

## Automated tests

Simulator: first available iPad runtime on the runner (the workflow selects it dynamically).

Final test run: **20 tests, 0 failures, 0 unexpected**.

| Suite | Tests |
|---|---|
| `DataModelTests` | 4 |
| `PaperGeometryTests` | 3 |
| `RichTextArchiveTests` | 2 |
| `ServiceIntegrationTests` | 4 |
| `StorageManagerTests` | 3 |
| `ZipArchiveTests` | 4 |

The tests cover:

- Secure rich-text archive round-trip with Thai text, a tabbed table, and an image attachment
- SwiftData page ordering and cascade deletion
- Backup manifest Codable
- Atomic file storage and directory enumeration
- Paper template geometry
- ZIP writer/reader round-trip with Unicode names, CRC-32, empty archive, and unsafe-path rejection
- PencilKit drawing save/load/render and empty-cache cleanup
- PDF rendering, text annotations, flattened export, and preview generation
- Notebook cover + page PDF export
- Long text-note PDF pagination

## What is *not* proven

- The app has not been installed or launched on a physical iPad.
- Apple Pencil latency, pressure, lasso, vector eraser, and shape rendering are unverified on hardware.
- PDFKit rendering/export, Photos/Files pickers, share sheet, Split View, and free-Apple-ID signing are unverified on hardware.
- The unsigned IPA cannot be installed directly. See `docs/INSTALL_IPAD.md`.
- CI artifacts expire after 14 days; use the durable [v1.0.1 release](https://github.com/fadell-new/codenote/releases/tag/v1.0.1) instead.

## Reproduce

```powershell
# Local syntax check (Windows)
$files = Get-ChildItem -Recurse -File -Filter *.swift Sources,Tests | Select-Object -ExpandProperty FullName
swiftc -frontend -parse $files

# Cloud build
git push origin main
gh run watch

# Tests
gh workflow run tests.yml --ref main
gh run watch
```

## Honesty policy

A feature is only called **device tested** after it has been exercised on a physical iPad. A green CI build proves compilation and unit tests, not touch behaviour or installation.
