# Architecture

## Stack

| Layer | Technology |
|---|---|
| UI | SwiftUI (iPadOS 17+) |
| Metadata | SwiftData |
| Handwriting | PencilKit |
| PDF | PDFKit + UIGraphicsPDFRenderer |
| Rich text | UIKit `UITextView` (TextKit 1), `NSAttributedString` archive |
| Files | FileManager, UniformTypeIdentifiers |
| Images | PhotosUI + UIKit |
| Build | XcodeGen + GitHub Actions macOS runner |
| Dependencies | None beyond Apple frameworks (+ XcodeGen in CI only) |

No WebView, no HTML app shell, no backend, no analytics.

## Runtime composition

`CodenoteApp` creates one `ModelContainer` and one `AppModel`. `RootView` is a `NavigationSplitView`:

- Sidebar: library filters, folders, tags, trash, settings.
- Detail: a `NavigationStack` with Library → Editor/Settings destinations.

`AppModel` owns:

- the SwiftData main context and storage roots
- navigation state (`LibraryFilter`, `[AppRoute]`, sidebar visibility)
- appearance/writing preferences
- creation, duplication, trash, folder/tag operations
- PDF import
- export preparation
- backup/restore orchestration
- transient UI state (busy overlay, toast, alerts, share sheet)

Feature views query SwiftData with `@Query` and call `AppModel` for mutations. Long-running file/render work moves to utility queues or detached tasks; UI state returns to the main actor.

## Data model

```text
Folder (id, name, colorHex, createdAt, sortIndex)
Note   (id, title, kindRaw, createdAt, updatedAt, lastOpenedAt,
        isFavorite, isTrashed, trashedAt, folderID, tagNames,
        plainText, coverColorHex, pdfPageCount)
  └── pages: [Page]   cascade delete
Page   (id, order, templateRaw, createdAt)
```

- `id: UUID` is the stable identity used by backup/restore.
- Folder membership is a `folderID` UUID rather than a SwiftData relationship, keeping moves cheap and deletion safe.
- Tags are stored as `[String]` on the note; the sidebar derives the tag index. No orphan tag records.
- `plainText` is a search index; it never replaces the rich document.
- Page drawings are **not** in the database. `Page.id` maps to a PencilKit file.

Models are small and metadata-only, keeping SwiftData queries and autosave responsive.

## File layout

```text
Application Support/Codenote/
└── Notes/<noteID>/
    ├── document.richtext     archived NSAttributedString (text notes)
    ├── document.pdf          copied source PDF
    ├── preview.png           PDF library preview
    ├── pdf-text.json         PDF text box overlays
    └── pages/
        ├── page-<pageID>.drawing
        └── pdf-<index>.drawing
```

All writes use `Data.write(options: .atomic)` or an atomic file replacement pattern. The database only references file names implicitly by note/page UUID, so there are no dangling absolute paths.

Caches/Exports holds temporary share files; Caches/Restore holds extracted backup packages. Both are cleaned at launch / after use.

## Autosave and crash safety

| Content | Strategy |
|---|---|
| SwiftData metadata | Explicit saves at mutations, plus debounced title/file updates |
| Drawing | `PKCanvasViewDelegate` → 500 ms debounce → serial utility queue; synchronous flush on scene background, editor exit, export, and backup |
| Rich text | 650 ms debounce → background archive/write; synchronous flush on background/export/dismiss |
| PDF text boxes | JSON encoded and atomically written on each add/delete |
| PDF preview | Regenerated on PDF editor exit |
| Thumbnails | Cache invalidated after the drawing file has been persisted |

The drawing store also caches decoded drawings in memory (`NSCache` wrapper because `PKDrawing` is a value type), capped at 48 pages.

## Rich text

- `RichTextView` is a `UITextView` created with `usingTextLayoutManager: false` to use TextKit 1 for reliable attachments, tab stops, and printing/PDF behavior. The iOS SDK does not expose `NSTextTable` to Swift, so tables are tab-aligned editable text rather than table objects.
- `RichTextController` wraps text storage mutations: font traits, underline/strike, colour, highlight, styles, lists, links, images, tabbed tables, and checkbox toggling.
- The text view keeps a paper-coloured editor and light interface style so fixed ink and highlight colours remain legible in dark mode; surrounding chrome is dark.
- The document is archived with `NSKeyedArchiver` requiring secure coding. If an archive cannot be decoded, the editor recovers the indexed plain text rather than showing a blank document.
- `⌘B/I/U` and `⌘⇧H` are handled by a `UITextView` subclass.

## PencilKit page model

- Each page is rendered at a fixed logical size of **768 × 1086** (A4 ratio), independent of display size.
- The SwiftUI page is scaled with `scaleEffect`; drawings therefore stay aligned across portrait, landscape, Split View, and Stage Manager.
- The canvas is transparent and non-scrolling; paper, Cornell lines, grids, dots, staves, and music marks are drawn by a shared geometry engine (`PaperGeometry`).
- The same geometry plus drawing image is rendered to PDF/PNG/thumbnails with Core Graphics (`PaperUIKitRenderer`), so export matches the editor.
- Programmatic shapes are created as real `PKStroke`s, giving native rendering and undo registration.
- PencilKit's own vector eraser and lasso are used rather than reimplemented.

## PDF model

- The imported PDF is copied byte-for-byte into the note directory.
- Display: PDFKit renders the source page to an image at 2× on a background task; a transparent PencilKit canvas overlays it.
- Ink: one drawing file per PDF page (`pdf-<index>.drawing`).
- Text: normalized coordinates + strings in `pdf-text.json`; rendered as SwiftUI text boxes while editing and drawn into exports.
- Export: `UIGraphicsPDFRenderer` creates a new PDF page-by-page, draws the original PDF page, then the ink image and text overlays. The source PDF is never mutated.

## Backup format

```text
Codenote-Backup-YYYY-MM-DD.zip
├── manifest.json              versioned schema (notes, folders, pages)
└── notes/<noteID>/...         raw per-note media files
```

- `ZipArchive` is a small, dependency-free implementation of the ZIP stored method with UTF-8 names, CRC-32 validation, and a 4 GB/20k-entry limit.
- Writer rejects absolute paths, `..`, backslashes, and colon paths. Reader validates entry names, local offsets, sizes, CRCs, and destination containment before writing.
- Restore extracts to a temporary directory first, verifies the manifest, then copies media for new notes and inserts metadata in a SwiftData transaction. Existing notes are kept; conflicts are skipped.
- Date strategy is ISO-8601; the schema is versioned (`schemaVersion: 1`).

## Build system

- `project.yml` (XcodeGen) is the source of truth. No generated `.xcodeproj` or `Info.plist` is committed.
- GitHub Actions uses `macos-latest`, installs XcodeGen via Homebrew, generates the project, builds Release for `generic/platform=iOS` with code signing disabled, packages `Payload/`, and uploads the unsigned IPA plus SHA-256 and build log.
- The `.ipa` is signed later on the user's device/PC by the user's chosen Apple-ID-based sideloader. No signing material lives in the repository.
- Tests run only on pull requests/manual dispatch to conserve free macOS minutes.
- Versioning: `VERSION` + GitHub run number; tag releases are validated against `VERSION`.

## Security posture

- No network code; no account system.
- No credentials in source, CI, or logs.
- No enterprise certificates, jailbreak paths, or security bypasses.
- Restore input is treated as untrusted: path traversal and checksums are validated.
- The only privacy-relevant API category declared is UserDefaults (app preferences), with no tracking and no collected data.

## Testing strategy

Unit and simulator-level integration tests target pure/service layers and SwiftData behavior:

- ZIP round-trip with binary and Unicode content
- unsafe path rejection
- CRC vector
- atomic storage write/read/delete
- file enumeration
- paper geometry
- model ordering/cascade
- backup manifest coding
- secure rich-text round-trip with Thai, an image attachment, and a tabbed table
- PencilKit drawing persistence/rendering and empty-cache behavior
- PDF page rendering, text annotation, flattened export, and preview generation
- notebook cover+page PDF export
- long text-note PDF pagination

What unit tests cannot cover — PencilKit latency, Apple Pencil eraser/lasso, PDFKit rendering fidelity, file pickers, free-account signing — is explicitly listed as **not device tested** until exercised on an iPad.
