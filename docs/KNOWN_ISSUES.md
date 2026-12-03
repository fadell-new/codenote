# Known Issues and Deliberate Limitations

## Build and delivery

- **The IPA is unsigned.** It cannot be installed directly. Sign it with your own Apple ID via Sideloadly/AltStore/iPASide. This is intentional and documented.
- **Free Apple ID signatures expire after 7 days.** Re-sign before expiry. Deletion removes local app data; make a backup first.
- **Three sideloaded apps per iPad** on a free Apple ID, and roughly 10 App IDs per week.
- **No physical iPad test has been performed yet.** The status report distinguishes compile/test/device states. Do not read “implemented” as “device verified”.
- **Actions minutes depend on repository visibility.** The public repository has unmetered standard GitHub-hosted runners; a private copy would consume the free minutes with a 10× macOS multiplier. Tests are triggered manually or on pull requests to avoid unnecessary runs.
- App Store distribution is not prepared: no App Store signing, screenshots, metadata, or review assets.

## Handwriting

- **Zoom writing is not implemented.** The page uses a fixed logical coordinate system scaled to fit; there is no magnified writing canvas.
- **Freehand shape recognition is not implemented.** The shape tool draws exact lines, arrows, rectangles, and ellipses instead.
- **No custom eraser width UI.** The eraser uses PencilKit's vector eraser behavior.
- **No highlighter straight-edge/ruler mode.**
- Writing is stored at a 768 × 1086 logical page size. Export renders at 2×; very large zoom printing is not offered.
- Handwriting is not OCR-indexed. Search covers typed text, tags, titles, folder names, and imported PDF text.

## Rich text

- **Tables are tab-aligned editable text, not table objects.** The iOS SDK does not expose `NSTextTable` to Swift. Columns align with tab stops, but long cell content can disturb the visual grid. A future version could implement an attachment-based table editor.
- **Image crop/resize** after insertion is not available.
- **No sticky notes.**
- Formatting commands applied to selected text may not create separate fine-grained undo steps; typing undo/redo works through the text view's undo manager.
- Rich text is stored as an archived `NSAttributedString`. It is not interoperable rich-text markup; export to PDF is the sharing path.
- Text extraction for search stores the plain string in SwiftData; very large notes increase database size.
- Inline images are resized to at most 1600 px on import. Image attachments are not editable objects on the canvas.

## PDF

- **Text boxes are overlays in a sidecar file, not native PDF annotation objects.** They are visible in Codenote and flattened into exported PDFs, but the original PDF file is not modified.
- Text boxes cannot be edited/moved after placement; delete and re-add is the current workflow.
- **Page-rail thumbnails show the source PDF, not live ink.** The library preview is regenerated on leaving the PDF editor.
- Very large PDFs can still cost time to render. Only the current page is kept as a full-resolution image; page images are re-rendered when revisiting.
- Flattened export draws original PDF pages through PDFKit and overlays ink/text. Complex PDF features (forms, interactive widgets, existing annotations) are not guaranteed to survive identically after flattening.
- Text annotation font/colour choices are fixed for consistency.
- PDF text is indexed up to 250,000 characters per document.

## Data and backup

- Backup is a custom ZIP with **stored (uncompressed) entries**, a 4 GB total limit, and a 20,000-entry limit.
- Backup captures app metadata and media. It is not an open interchange format.
- **Restore is a merge**, not a destructive replace. Existing UUIDs are kept; conflicting notes are skipped and reported. There is no “replace everything” mode.
- If a restore hits a unique-ID or disk error, the SwiftData transaction is rolled back and copied note directories are removed. Very unusual partial-write states are reported through an alert.
- Folder renames are not checked for duplicates.
- Codenote is a single-window app. It adapts to Split View and Stage Manager, but does not create multiple simultaneous document windows.

## UI / platform

- Light and dark chrome are implemented; paper stays warm cream intentionally so stored ink and highlight colours remain faithful.
- iPadOS 17.0 minimum. Not tested on every iPadOS 17.x–26.x release.
- No custom app icon dark/tinted variants for newer appearance modes; the base icon is supplied at all required iPad sizes.
- English UI only. Thai and other languages can be typed and rendered, but the interface is not localized.
- Accessibility labels exist on icon-only controls, but a full VoiceOver/Dynamic Type audit has not been completed.
- Stage Manager and Split View use native layouts, but no physical multitasking test has been run.

## Security

- No Apple ID credentials, certificates, provisioning profiles, or enterprise signing are included.
- Backups contain note content in a plain ZIP. They are not encrypted. Store them in a trusted location.
- Restored archives are path-validated and CRC-checked, but backups should only come from a source you trust.

## Planned next steps

1. Install the signed v1.0.0 build on a physical iPad and launch it.
2. Exercise PencilKit ink, eraser, lasso, shapes, and page switching with Apple Pencil.
3. Exercise PDF import, annotation, text boxes, page rail, and export.
4. Verify file pickers, share sheet, Split View, Stage Manager, and dark mode.
5. Fix any layout, tabbed-table, or PDF rendering issues found on-device.
6. Add device-verified screenshots and update the status tables.
7. Consider: zoom writing, sticky notes, image cropping, handwriting OCR, native PDF annotations.
