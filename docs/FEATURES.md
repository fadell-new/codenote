# Feature Implementation Report

Status vocabulary: **Implemented** (code/UI wired), **Compiled** (macOS CI build passed), **Automated tested** (unit test passed), **Device tested** (run on a physical iPad), **Not tested**.

**Current evidence:** v1.0.1 compiles on the GitHub macOS runner (Xcode 26.6, iOS SDK 26.5), packages into an unsigned IPA ready for the user's own Apple-ID signing, and passes 20/20 unit/integration tests on an iPad simulator. The durable release is [v1.0.1](https://github.com/fadell-new/codenote/releases/tag/v1.0.1). No physical iPad has run the app yet. Final links and hashes are in [BUILD_VERIFICATION.md](BUILD_VERIFICATION.md).

## A. Home / Library

| Feature | Status | Notes |
|---|---|---|
| Recent notes | Implemented | Notes edited in the last 30 days, sorted by edit date. |
| All notes | Implemented | Grid and list layouts. |
| Favourites | Implemented | Star toggle in card/editor; filter in sidebar. |
| Folders | Implemented | Create, rename, recolour, delete, move notes; drag a note onto a folder. Deleting a folder keeps its notes. |
| Tags | Implemented | Add/remove in a note; rename/remove globally; sidebar filter; search. |
| Search | Implemented | Titles, plain text, tags, and folder names; PDF text indexed on import. Debounced autosave keeps the index current. |
| Create new note | Implemented | Sidebar button, library header, contextual menu, `⌘N`, quick note `⌘⇧Q`. |
| Create notebook | Implemented | Sheet with cover colour, paper template, and folder context. |
| Sort notes | Implemented | Last edited, created, title. |
| Grid / list view | Implemented | Persisted in user defaults. |
| Recently Deleted | Implemented | Soft delete; restore or permanently delete; 30-day automatic purge. |
| iPad sidebar | Implemented | Collapsible `NavigationSplitView`; native Split View/Stage Manager layouts. |
| Note cards | Implemented | Notebook cover, text preview, PDF preview, favourite/trash badges. |

## B. Notebook system

| Feature | Status | Notes |
|---|---|---|
| Create unlimited notebooks | Implemented | No app-imposed page limit. |
| Rename | Implemented | Inline title field. |
| Cover colour | Implemented | Eight curated colours. |
| Add/delete/duplicate pages | Implemented | Page manager and page rail. A notebook always keeps at least one page. |
| Move/reorder pages | Implemented | Reorder mode in the page manager. |
| Paper templates | Implemented | Blank, Ruled, Grid, Dotted, Cornell, Music Sheet. |
| Page thumbnails | Implemented | Rendered from actual drawing data; invalidated on save. |

## C. Rich text notes

| Feature | Status | Notes |
|---|---|---|
| Heading / subheading / body | Implemented | Serif display face, SF body. |
| Bold / italic / underline / strikethrough | Implemented | Toolbar and hardware shortcuts (`⌘B`, `⌘I`, `⌘U`, `⌘⇧H`). |
| Text colour / highlight | Implemented | Curated palettes plus custom colours. |
| Bulleted / numbered lists | Implemented | Prefix-based, preserves inline styling. |
| Checklists | Implemented | Tap a `☐`/`☑` glyph to toggle; toolbar insert toggle. |
| Tables | Implemented (text grid) | Insert a 3-column tab-aligned editable table. This is not a native table object because the iOS SDK does not expose `NSTextTable` to Swift. |
| Links | Implemented | Selected text becomes a link, or URL inserts at the cursor. |
| Images | Implemented | Inline via Photos or Files; automatically downscaled and sized to fit. |
| Thai and multilingual text | Implemented | Apple's native text input/rendering stack; no custom shaping. |
| Autosave | Implemented | 650 ms debounce, synchronous flush on background/export/dismiss. |
| Export | Implemented | Clean paginated PDF; text notes do not export as PNG. |
| Images: crop/resize after insertion | Not implemented | Inserted images are bounded; no interactive crop handles in v1. |

## D. Handwriting and drawing

| Feature | Status | Notes |
|---|---|---|
| PencilKit canvas | Implemented | Transparent canvas over rendered paper. |
| Apple Pencil / finger | Implemented | Draw policy follows the “Apple Pencil Only” setting. |
| Pen | Implemented | Custom colour and width. |
| Pencil | Implemented | Pencil ink type. |
| Highlighter | Implemented | Marker ink with translucent colour. |
| Eraser | Implemented | PencilKit vector eraser. |
| Lasso | Implemented | PencilKit lasso selection with system cut/copy/move controls. |
| Shape tools | Implemented | Line, arrow, rectangle and ellipse are rendered as real PencilKit strokes. |
| Shape recognition (freehand → shape) | Not implemented | Codenote provides explicit shape tools instead of heuristic recognition. |
| Colour picker | Implemented | Curated inks plus system colour picker. |
| Stroke width | Implemented | 1–18 slider with live preview. |
| Undo / redo | Implemented | PencilKit undo manager; tool buttons. Programmatic shapes and clears register undo. |
| Clear page | Implemented | With confirmation; undoable. |
| Handwriting selection | Implemented | Via lasso (PencilKit system selection). |
| Zoom writing | Not implemented | Page is fit-to-screen with fixed logical coordinates; no magnified writing canvas. |
| Haptics | Implemented | Light selection feedback on key actions. |

## E. PDF workspace

| Feature | Status | Notes |
|---|---|---|
| Import PDF | Implemented | Files importer, open-in handler, copy into app storage. |
| Read PDF | Implemented | High-resolution PDFKit page rendering; page navigation. |
| Annotate/draw | Implemented | Transparent PencilKit layer per page. |
| Highlight | Implemented | Marker ink overlay. |
| Add text | Implemented | Text boxes in a sidecar JSON, displayed above the page and flattened into exports. |
| Page navigation | Implemented | Previous/next and thumbnail rail. |
| Page thumbnails | Implemented | PDFKit thumbnails. |
| Export annotated PDF | Implemented | Original PDF page + ink + text boxes flattened into a new PDF. |
| Text annotation editing | Partial | Text boxes can be added and deleted; they cannot be moved or edited in place. |
| Native PDF annotation objects | Not used | Text/ink live in app files; the source PDF is left untouched. Export produces the flattened PDF. |

## F. Image and file support

| Feature | Status | Notes |
|---|---|---|
| Import images | Implemented | PhotosPicker and Files image importer inside rich text. |
| Insert images into notes | Implemented | Inline text attachments. |
| Move images | Partial | Images flow with text; no freeform canvas image objects. |
| Resize / crop images | Not implemented | Images are downscaled and bounded; no crop UI. |
| Import PDF | Implemented | Document picker and open-in. |
| Export notes | Implemented | PDF, PNG, ZIP backup, native share sheet. |
| Share notes | Implemented | Share exported files through the system share sheet. |

## G. Productivity tools

| Feature | Status | Notes |
|---|---|---|
| To-do checklist | Implemented | Rich-text checklist with tappable boxes. |
| Sticky notes | Not implemented | Not present in v1. |
| Shapes / lines / arrows | Implemented | Notebook shape tool. |
| Text boxes | Implemented | PDF text annotations. Rich text body also accepts text. |
| Tables | Implemented (text grid) | Tab-aligned, fully editable text table. |
| Page templates | Implemented | Six templates. |
| Favourites | Implemented | |
| Tags | Implemented | |
| Search | Implemented | |
| Duplicate notes | Implemented | Deep copy of metadata and media. |
| Quick Note | Implemented | Command-N / Command-Shift-Q creates and opens a note. |
| Keyboard shortcuts | Implemented | New note, notebook, PDF import, search, sidebar, settings, text formatting. |

## H. Search system

| Feature | Status | Notes |
|---|---|---|
| Note titles | Implemented | |
| Note text | Implemented | Rich-text plain text index; PDF extracted text index (first 250k characters). |
| Notebook names | Implemented | Notebook title is the note title. |
| Folder names | Implemented | Search haystack includes folder name. |
| Tags | Implemented | |
| Fast search | Implemented | In-memory filtering over SwiftData metadata; grid/list are lazy. |
| Handwriting OCR search | Not implemented | No Vision OCR pipeline in v1. |

## Data, persistence, and operations

| Feature | Status | Notes |
|---|---|---|
| SwiftData metadata | Implemented | Note, Page, Folder models. |
| Drawing file storage | Implemented | One PencilKit file per page. |
| Rich text file storage | Implemented | Secure archived attributed string. |
| PDF and image storage | Implemented | Original PDF copied into a per-note directory. |
| Autosave | Implemented | Debounced writes + synchronous flush boundaries. |
| Crash-safe writes | Implemented | Atomic `.write(options: .atomic)`. |
| Backup | Implemented | Store-only ZIP with manifest + all per-note media. |
| Restore | Implemented | Verified merge: existing IDs kept, new notes imported. |
| Export / import via Files | Implemented | Share sheet / document pickers. |
| No backend | Implemented | All local. |
| No account/subscription | Implemented | |

## UI / UX, performance, quality

- Design tokens, light/dark chrome, warm paper, serif display face, SF Symbols only.
- Smooth native navigation, context menus, drag/drop, keyboard shortcuts.
- Lazy grids/lists, off-main file and PDF rendering, debounced saves, current-page-only PDF rendering cache.
- Accessibility labels on icon-only controls; Dynamic Type is partially used. Full accessibility audit is pending.
- Split View, Slide Over and Stage Manager use native adaptive layout. Physical multitasking test pending.

## Testing state

| Test area | Status |
|---|---|
| ZIP writer/reader round trip, Unicode, CRC, unsafe paths | 4 tests passed |
| Storage atomic write/read/delete and enumeration | 3 tests passed |
| Paper geometry | 3 tests passed |
| SwiftData ordering, cascade delete, search strings | 4 tests passed |
| Backup manifest Codable | Included above |
| Rich-text archive with Thai + attachment + tabbed table | 2 tests passed |
| PencilKit persistence/rendering + PDF render/annotate/flatten + notebook/text export | 4 tests passed |
| Swift compilation / XcodeGen / IPA packaging | Passed on macOS run #6 (v1.0.1) |
| iPad Simulator test suite | 20/20 passed |
| Real iOS Simulator UI | Not tested |
| PencilKit on Apple Pencil | Not device tested |
| PDF import/export on device | Not device tested |
| Free-Apple-ID install | Not device tested |
