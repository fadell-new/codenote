# Design System and Product Direction

## Intent

Codenote should feel like a calm, professional notebook — closer to a well-made paper product and a native Apple app than to a dashboard. The app avoids decorative chrome and puts the page in the centre.

Design references studied: the directness of Apple Notes, Goodnotes' page/paper craft, CollaNote's tool immediacy, and Notability's document focus. No layouts, icons, assets, or visual identity were copied.

## Principles

1. **Paper is the hero.** Surrounding chrome recedes; the page has a soft shadow, real paper templates, and generous margins.
2. **Quiet chrome.** Warm neutral surfaces, one forest accent, hairline borders, and restrained shadows.
3. **Native behaviour.** System navigation, context menus, share sheet, Files, keyboard shortcuts, drag/drop, and split-view adaptation.
4. **Legible by default.** Fixed paper stays light so ink and highlights do not invert unpredictably in dark mode; the environment around it adapts.
5. **No fake features.** Buttons are wired to real behaviour. Unsupported gestures are documented rather than simulated.

## Colour

All tokens are dynamic except paper.

| Token | Light | Dark | Use |
|---|---|---|---|
| Canvas | `#F4F0E7` | `#111210` | App background |
| Sidebar | `#ECE7DC` | `#171815` | Library sidebar |
| Surface | `#FFFFFF` | `#1C1D19` | Cards, toolbars, sheets |
| Sunken | `#F0EBE1` | `#191A16` | Segmented tracks |
| Ink | `#201F1B` | `#F2EFE6` | Primary text |
| Secondary | `#6F6B61` | `#A8A498` | Supporting text |
| Border | `#DDD6C8` | `#302F29` | Hairlines |
| Accent | `#3A5C4E` | `#8AAE9A` | Actions, selection |
| Accent soft | `#E5ECE5` | `#24322A` | Selected tool/chips |
| Gold | `#A1773A` | `#D2AE76` | Favourite star |
| Danger | `#A4483B` | `#D4897C` | Destructive actions |
| Paper | `#FBF8F0` | same | Writing surface |
| Paper ink | `#27251F` | same | Stored text/ink contrast |
| Paper line | `#DAD3C4` | same | Ruled/grid marks |
| Paper margin | `#D6B5A1` | same | Margin rule |

Cover colours are eight muted book-cloth tones: Forest `#33544A`, Ink `#2C2E2B`, Clay `#8C4F3D`, Ocean `#33505F`, Plum `#5B435F`, Ochre `#8A6B3A`, Slate `#4A5055`, Sand `#CBB998`. Text on covers uses computed luminance for contrast.

## Typography

- **Display / titles:** system serif (New York) — library titles, note titles, covers, editor headings.
- **UI / body:** system sans (SF Pro) — controls, meta, body text, settings.
- **Numerals:** monospaced digits for page counts and timestamps to prevent shifting.

Sizes are deliberately compact: 31 pt library title, 18–20 pt editor title, 13–14 pt controls, 10–11 pt metadata. This reads as software, not a poster.

## Layout

- Sidebar 230–310 pt; content max width 1180 pt; writing page max width 880 pt.
- Reading page: 44 pt horizontal padding, 38 pt top padding.
- Adaptive grids use 168–222 pt cards.
- Floating toolbars are 46–48 pt tall with 13 pt corner radius and a single hairline border.
- Page rails (notebook/PDF) are 144 pt panels of thumbnails.

## Surfaces and depth

- Warm canvas, off-white/elevated dark surfaces, 1 pt borders.
- Page shadow: 20 pt blur, 10 pt y-offset, 17% black.
- Cards: 18 pt blur, 7% black in light mode, 30% in dark.
- No glassmorphism layers, no glow, no rainbow gradients. The only gradients are subtle cover shading and icon art.

## Iconography

- SF Symbols only for interface controls.
- App icon: a cream paper sheet with ruled lines and a clay bookmark on forest green, drawn as SVG and rasterized at every required iPad size.
- Brand mark: forest rounded square with a serif `C` used sparingly in the sidebar/settings.

## Motion

- 120–200 ms ease-out for selection, sheet, and sidebar changes.
- Press feedback: opacity/scale only.
- No continuous or decorative animations.
- Native navigation transitions; no custom heavy transitions.

## Key interactions

- Tap a card to open the editor; long-press for context actions.
- Drag a note onto a folder.
- Pencil draws; finger behaviour follows the “Apple Pencil Only” setting.
- Toolbars float above content, horizontally scroll on narrow split widths.
- Pages are navigated with a centred page pill, arrow buttons, and a thumbnail rail.
- PDF text mode changes the canvas into a tap-to-place mode with a visible hint.
- Keyboard shortcuts: `⌘N`, `⌘⇧N`, `⌘⇧Q`, `⌘⇧I`, `⌘F`, `⌘\`, `⌘,`, and rich-text formatting shortcuts.

## Accessibility

- Icon-only controls have labels/help text.
- Text uses semantic colours with strong contrast on paper.
- Controls meet comfortable 34 pt hit targets; primary actions are larger.
- Native Dynamic Type is used where practical, but the design system uses explicit sizes for layout consistency; a full audit remains on the device-testing list.

## What was deliberately avoided

- No emoji icons.
- No dashboard of metric cards.
- No more than one accent colour per screen.
- No fake Apple Pencil affordances: the PencilKit canvas is real, the eraser and lasso are native tools, and shapes become real strokes.
- No claim of “device tested” without a physical iPad.
