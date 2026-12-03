<p align="center">
  <img src="Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png" width="112" alt="Codenote app icon">
</p>

<h1 align="center">Codenote</h1>

<p align="center"><strong>A native iPad notebook for handwriting, rich text, and PDF markup.</strong><br>
Offline-first. Local-only. No account, no subscription, no mandatory internet.</p>

<p align="center">
  <a href="https://github.com/fadell-new/codenote/actions/workflows/build.yml"><img src="https://github.com/fadell-new/codenote/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://github.com/fadell-new/codenote/actions/workflows/tests.yml"><img src="https://github.com/fadell-new/codenote/actions/workflows/tests.yml/badge.svg" alt="Tests"></a>
</p>

---

Codenote is a native iPadOS app built with **SwiftUI, SwiftData, PencilKit, and PDFKit**. It is developed entirely on Windows and compiled on a GitHub-hosted macOS runner, then signed on the iPad with the user's own Apple ID through a sideloading tool.

> **This repository intentionally ships an unsigned `.ipa`.** An unsigned IPA cannot be installed directly on an iPad. See [Install on iPad](docs/INSTALL_IPAD.md).

## Status

| Area | Implemented | Compiled | Automated tests | Device tested |
|---|---|---|---|---|
| Library, folders, tags, search, favourites, trash | Yes | Yes | Partial (SwiftData) | No |
| Rich text notes (Thai/multilingual) | Yes | Yes | Yes (round-trip archive) | No |
| PencilKit notebooks, tools, shapes, pages | Yes | Yes | No | No |
| PDF import, ink, highlighter, text boxes, export | Yes | Yes | No | No |
| Backup / merge-restore (`.zip`) | Yes | Yes | Yes (ZIP + manifest) | No |
| GitHub Actions macOS build → IPA | Yes | Yes (run #6) | 20/20 unit tests passed | N/A |
| Free-Apple-ID installation flow | Documented | N/A | N/A | No |

**Verified build:** [Actions run #47120249666](https://github.com/fadell-new/codenote/actions/runs/47120249666) · **Verified tests:** [Actions run #47120262592](https://github.com/fadell-new/codenote/actions/runs/47120262592) (20/20) · **Release:** [v1.0.1](https://github.com/fadell-new/codenote/releases/latest).

### Download

The unsigned IPA is attached to [GitHub Releases](https://github.com/fadell-new/codenote/releases/latest). Download the latest `Codenote-*.ipa`, verify its SHA-256, then sign it yourself as described in [docs/INSTALL_IPAD.md](docs/INSTALL_IPAD.md).

| Verified build artifact | Value |
|---|---|
| CI IPA | `Codenote-1.0.1-6.ipa` |
| Size | 1,594,502 bytes |
| SHA-256 | `91dab88258a82dbdbb1394c46863bfb66f770a416b0ddbed176878482e76aa9c` |
| Bundle | `com.codenote.app` · 1.0.1 (6) · iPadOS 17.0+ · arm64 · iPad only |
| Bundle checks | `Assets.car`, app icon, `PrivacyInfo.xcprivacy`, PDF document type all present |

The release asset may have a different hash because it is rebuilt from the release tag; its own `.sha256` is attached to the release. An unsigned `.ipa` still requires your own Apple-ID signing before installation. Exact evidence and run history are in [docs/BUILD_VERIFICATION.md](docs/BUILD_VERIFICATION.md).

## What is inside

### Library
- Sidebar with All Notes, Recent, Favourites, folders, tags, and Recently Deleted.
- Grid and list layouts, sort by last edited / created / title, live search across titles, text, tags, and folder names.
- Note cards with notebook covers, text previews, and PDF page previews.
- Drag notes onto a folder. Context menus for favourite, duplicate, move, tag, export, restore, and delete.
- Automatic 30-day cleanup for Recently Deleted.

### Notebooks
- Unlimited pages with Blank, Ruled, Grid, Dotted, Cornell, and Music Sheet paper.
- Custom PencilKit tools: pen, pencil, highlighter, eraser, lasso.
- Real vector shape tool: line, arrow, rectangle, ellipse.
- Colour palette + custom colour, stroke width, undo/redo, clear page.
- Page rail with live thumbnails, page reordering, duplication, deletion, and paper changes.
- Autosave after every stroke (debounced), plus synchronous flush when the app backgrounds or exports.

### Rich text
- Native `UITextView` using TextKit 1 for reliable attachments and multilingual editing.
- Headings, bold, italic, underline, strikethrough, text colour, highlight, bullet/numbered lists, interactive checklists.
- Links, inline images from Photos or Files, and insertable tab-aligned text tables.
- Thai and other complex scripts use Apple's native text stack and keyboard input.
- Autosave into a crash-safe archived rich-text document; plain text is indexed in SwiftData for search.

### PDF workspace
- Import from Files or open a PDF in Codenote.
- Clean PDF rendering with an editable ink layer: pen, highlighter, eraser, lasso.
- Text boxes placed above the page, stored in a sidecar file, and included in exports.
- Page navigation, page thumbnail rail, and flattened PDF export preserving ink and text.
- PDF text is indexed for search on import.

### Export and backup
- Export any note as a PDF; export notebook/PDF pages as PNG.
- Native share sheet for saving to Files or sending elsewhere.
- One-file `.zip` backup of metadata, text, drawings, PDFs, and previews.
- Restore merges by UUID: existing notes are kept and duplicates are skipped, rather than overwriting your library.

## Build pipeline (Windows → GitHub → iPad)

```text
Windows editor (VS Code)
        │  git push
        ▼
GitHub Actions · macos-latest
        │  brew install xcodegen
        │  xcodegen generate
        │  xcodebuild (CODE_SIGNING_ALLOWED=NO)
        │  Payload/ → zip → unsigned .ipa
        ▼
Artifact: Codenote-x.y.z-<run>.ipa
        │  download on Windows
        ▼
Sideloadly / AltStore / iPASide
        │  signs with YOUR Apple ID on YOUR PC
        ▼
iPad · trust profile · Developer Mode if requested
```

No `.xcodeproj` is committed. [`project.yml`](project.yml) is the single source of truth and XcodeGen regenerates the project on the runner. All build settings are reproducible.

- Build workflow: [`.github/workflows/build.yml`](.github/workflows/build.yml)
- Tests workflow: [`.github/workflows/tests.yml`](.github/workflows/tests.yml)
- Release workflow: [`.github/workflows/release.yml`](.github/workflows/release.yml)
- Manual `workflow_dispatch` is enabled for builds and tests.
- Free-plan macOS minutes are limited. Routine builds run on `main` and manual dispatch; tests run on pull requests and manual dispatch.

## Quick start on Windows

Prerequisites: Windows 10/11, Git, and a GitHub account. No Mac is required.

1. Clone the public repository:
   ```powershell
   git clone https://github.com/fadell-new/codenote.git
   cd codenote
   ```
2. Authenticate GitHub CLI once if you want to push your own changes:
   ```powershell
   winget install GitHub.cli
   gh auth login
   ```
3. Download the latest unsigned IPA from [Releases](https://github.com/fadell-new/codenote/releases), or from the **Actions → Build Unsigned iPad IPA** artifact.
4. Verify the `.sha256`, then sign the IPA with your own Apple ID as described in [docs/INSTALL_IPAD.md](docs/INSTALL_IPAD.md).

Detailed instructions: [Windows setup](docs/SETUP_WINDOWS.md) · [iPad install](docs/INSTALL_IPAD.md).

## Signature and installation reality

Codenote does not include certificates, Apple ID credentials, provisioning profiles, or enterprise-signing tricks. The IPA is unsigned by design.

| Fact | Consequence |
|---|---|
| Unsigned IPA | Cannot be installed directly; a sideloading tool must sign it. |
| Free Apple ID | Signature expires after **7 days**; re-sign to continue. |
| Free Apple ID | **3 sideloaded apps per iPad** at once. |
| Free Apple ID | Roughly **10 App IDs per week**; avoid deleting/recreating App IDs needlessly. |
| No jailbreak | Required; Codenote never asks you to jailbreak. |
| No enterprise certificate | Not allowed or needed. |

These are Apple's limits, not settings in Codenote. See [Install on iPad](docs/INSTALL_IPAD.md) for the full procedure and the iPASide evaluation.

## Project structure

```text
Codenote/
├── App/                 App entry, app model, root navigation, commands
├── Core/
│   ├── Models/          SwiftData Note, Page, Folder + enums
│   ├── Storage/         Atomic file storage, PencilKit and rich-text stores
│   └── Services/        PDF, export, ZIP, backup
├── DesignSystem/        Colour tokens, typography, components, paper rendering
├── Features/
│   ├── Home/            Library, cards, search, context menus
│   ├── Sidebar/         Sidebar, folders, tag editing
│   ├── Editor/          Text editor, rich-text engine, tags
│   ├── Handwriting/     PencilKit canvas, tools, shape geometry, thumbnails
│   ├── Notebooks/       Notebook editor, page rail, page manager
│   ├── PDF/             PDF editor, toolbar, page rail
│   ├── Settings/        Preferences and data tools
│   └── ImportExport/    Share sheet and restore confirmation
├── Resources/           Asset catalog, privacy manifest
├── Tests/               XCTest unit tests
├── project.yml          XcodeGen spec (single source of truth)
├── VERSION              Marketing version
└── .github/workflows/   macOS build, tests, release
```

More detail: [Architecture](docs/ARCHITECTURE.md) · [Design system](docs/DESIGN.md) · [Feature report](docs/FEATURES.md) · [Known issues](docs/KNOWN_ISSUES.md).

## Data and privacy

- SwiftData stores note, page, folder, and tag metadata.
- Drawings are separate PencilKit files; rich text is a separate archived document; PDFs are stored as original files.
- Files are written atomically. Drawings autosave on a debounce and flush synchronously on background/export.
- No analytics, no tracking, no network calls, no account. The app works in airplane mode.
- Privacy manifest: [Resources/PrivacyInfo.xcprivacy](Resources/PrivacyInfo.xcprivacy).

## Verification language

This project distinguishes states honestly:

- **Implemented** — feature code and UI are wired.
- **Compiled** — the GitHub Actions macOS build succeeded.
- **Automated tested** — unit tests passed on a simulator.
- **Device tested** — exercised on a physical iPad.
- **Not tested** — not yet verified.

The source compiles and all 20 unit/integration tests pass on an iPad simulator. Physical-iPad testing has not happened yet. Do not treat PencilKit, PDF rendering, file pickers, Split View, or installation as device-verified until [docs/BUILD_VERIFICATION.md](docs/BUILD_VERIFICATION.md) says so.

## License and credits

MIT. See [LICENSE](LICENSE).

Build-pipeline pattern inspired by the MIT-licensed [hoangnd107/ios-swiftui-app-template](https://github.com/hoangnd107/ios-swiftui-app-template) (XcodeGen + unsigned IPA on GitHub Actions). Codenote is an independent application and does not include assets or code from Goodnotes, CollaNote, Apple Notes, Notability, or other note apps.

Apple, iPad, iPadOS, Apple Pencil, SwiftUI, SwiftData, PencilKit, and PDFKit are trademarks of Apple Inc. Codenote is not affiliated with Apple.
