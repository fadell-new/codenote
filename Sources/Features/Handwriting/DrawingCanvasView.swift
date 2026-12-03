import PencilKit
import SwiftUI
import UIKit

// MARK: - Tool state

struct DrawingInkColor: Identifiable, Hashable {
    let name: String
    let hex: String
    var id: String { hex }

    var uiColor: UIColor { UIColor(hexString: hex) }
}

final class DrawingTools: ObservableObject {
    static let palette: [DrawingInkColor] = [
        DrawingInkColor(name: "Ink", hex: "2A2823"),
        DrawingInkColor(name: "Graphite", hex: "5C574D"),
        DrawingInkColor(name: "Forest", hex: "3A5C4E"),
        DrawingInkColor(name: "Ocean", hex: "33505F"),
        DrawingInkColor(name: "Brick", hex: "8C4F3D"),
        DrawingInkColor(name: "Ochre", hex: "8A6B3A"),
        DrawingInkColor(name: "Plum", hex: "5B435F")
    ]

    @Published var tool: DrawingTool = .pen {
        didSet { UserDefaults.standard.set(tool.rawValue, forKey: "cn.drawTool") }
    }
    @Published var shape: ShapeKind = .line {
        didSet { UserDefaults.standard.set(shape.rawValue, forKey: "cn.shapeKind") }
    }
    @Published var width: Double = 3.2 {
        didSet { UserDefaults.standard.set(width, forKey: "cn.strokeWidth") }
    }
    @Published var color: UIColor = UIColor(hexString: "2A2823") {
        didSet { UserDefaults.standard.set(Self.hex(from: color), forKey: "cn.inkColor") }
    }

    init() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "cn.drawTool"), let stored = DrawingTool(rawValue: raw) {
            tool = stored
        }
        if let raw = defaults.string(forKey: "cn.shapeKind"), let stored = ShapeKind(rawValue: raw) {
            shape = stored
        }
        let storedWidth = defaults.double(forKey: "cn.strokeWidth")
        if storedWidth > 0 {
            width = min(max(storedWidth, 1), 18)
        }
        if let hex = defaults.string(forKey: "cn.inkColor") {
            color = UIColor(hexString: hex)
        }
    }

    var colorHex: String { Self.hex(from: color) }

    var effectiveWidth: CGFloat {
        switch tool {
        case .pen: return max(1.4, width * 0.85)
        case .pencil: return max(1, width)
        case .highlighter: return max(13, width * 4.2)
        case .eraser, .lasso, .shape: return max(1.4, width * 0.85)
        }
    }

    var highlighterColor: UIColor {
        color.withAlphaComponent(0.30)
    }

    static func hex(from color: UIColor) -> String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(
            format: "%02X%02X%02X",
            Int(round(red * 255)),
            Int(round(green * 255)),
            Int(round(blue * 255))
        )
    }
}

// MARK: - Canvas controller

final class DrawingCanvasController: ObservableObject {
    weak var canvasView: PKCanvasView?
    var requestPersist: (() -> Void)?
    var persistSynchronously: (() -> Void)?

    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    func attach(_ canvasView: PKCanvasView) {
        self.canvasView = canvasView
        refreshUndoState()
    }

    func refreshUndoState() {
        let undo = canvasView?.undoManager?.canUndo ?? false
        let redo = canvasView?.undoManager?.canRedo ?? false
        if canUndo != undo { canUndo = undo }
        if canRedo != redo { canRedo = redo }
    }

    func undo() {
        guard let canvasView, let manager = canvasView.undoManager, manager.canUndo else { return }
        manager.undo()
        DispatchQueue.main.async { [weak self] in
            self?.refreshUndoState()
            self?.requestPersist?()
        }
    }

    func redo() {
        guard let canvasView, let manager = canvasView.undoManager, manager.canRedo else { return }
        manager.redo()
        DispatchQueue.main.async { [weak self] in
            self?.refreshUndoState()
            self?.requestPersist?()
        }
    }

    func clear() {
        guard let canvasView else { return }
        let oldDrawing = canvasView.drawing
        canvasView.undoManager?.registerUndo(withTarget: canvasView) { target in
            target.drawing = oldDrawing
        }
        canvasView.undoManager?.setActionName("Clear Page")
        canvasView.drawing = PKDrawing()
        refreshUndoState()
        requestPersist?()
    }

    func addStrokes(_ strokes: [PKStroke]) {
        guard let canvasView, !strokes.isEmpty else { return }
        let oldDrawing = canvasView.drawing
        canvasView.undoManager?.registerUndo(withTarget: canvasView) { target in
            target.drawing = oldDrawing
        }
        canvasView.undoManager?.setActionName("Shape")
        var drawing = canvasView.drawing
        drawing.strokes.append(contentsOf: strokes)
        canvasView.drawing = drawing
        refreshUndoState()
        requestPersist?()
    }

    func persistNow() {
        requestPersist?()
    }

    func flushSynchronously() {
        persistSynchronously?()
    }
}

// MARK: - Shape geometry

enum ShapeGeometry {
    static func polylines(kind: ShapeKind, from start: CGPoint, to end: CGPoint) -> [[CGPoint]] {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let distance = max(0.001, sqrt(dx * dx + dy * dy))
        guard distance > 2 else { return [] }

        switch kind {
        case .line:
            return [[start, end]]

        case .arrow:
            let angle = atan2(dy, dx)
            let headLength = min(max(12, distance * 0.16), 42)
            let spread = CGFloat.pi / 8
            let one = CGPoint(
                x: end.x - headLength * cos(angle - spread),
                y: end.y - headLength * sin(angle - spread)
            )
            let two = CGPoint(
                x: end.x - headLength * cos(angle + spread),
                y: end.y - headLength * sin(angle + spread)
            )
            return [[start, end], [end, one], [end, two]]

        case .rectangle:
            let rect = CGRect(
                x: min(start.x, end.x),
                y: min(start.y, end.y),
                width: abs(dx),
                height: abs(dy)
            )
            return [[
                CGPoint(x: rect.minX, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.minY),
                CGPoint(x: rect.maxX, y: rect.maxY),
                CGPoint(x: rect.minX, y: rect.maxY),
                CGPoint(x: rect.minX, y: rect.minY)
            ]]

        case .ellipse:
            let rect = CGRect(
                x: min(start.x, end.x),
                y: min(start.y, end.y),
                width: abs(dx),
                height: abs(dy)
            )
            guard rect.width > 2, rect.height > 2 else { return [] }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let steps = 72
            var points: [CGPoint] = []
            for index in 0...steps {
                let angle = CGFloat(index) / CGFloat(steps) * .pi * 2
                points.append(
                    CGPoint(
                        x: center.x + cos(angle) * rect.width / 2,
                        y: center.y + sin(angle) * rect.height / 2
                    )
                )
            }
            return [points]
        }
    }

    static func strokes(kind: ShapeKind, from start: CGPoint, to end: CGPoint, color: UIColor, width: CGFloat) -> [PKStroke] {
        polylines(kind: kind, from: start, to: end).compactMap { points in
            guard points.count >= 2 else { return nil }
            let creation = Date()
            let strokePoints = points.enumerated().map { index, point in
                PKStrokePoint(
                    location: point,
                    timeOffset: TimeInterval(index) * 0.008,
                    size: CGSize(width: max(1, width), height: max(1, width)),
                    opacity: 1,
                    force: 1,
                    azimuth: 0,
                    altitude: .pi / 2
                )
            }
            let path = PKStrokePath(controlPoints: strokePoints, creationDate: creation)
            return PKStroke(ink: PKInk(.pen, color: color), path: path)
        }
    }
}

struct ShapeDrawingOverlay: View {
    let kind: ShapeKind
    let color: UIColor
    let width: CGFloat
    let onCommit: ([PKStroke]) -> Void

    @State private var start: CGPoint?
    @State private var current: CGPoint?

    var body: some View {
        ZStack {
            Color.clear
                .contentShape(Rectangle())

            if let start, let current {
                Canvas { context, _ in
                    let polylines = ShapeGeometry.polylines(kind: kind, from: start, to: current)
                    for points in polylines {
                        guard let first = points.first else { continue }
                        var path = Path()
                        path.move(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                        context.stroke(
                            path,
                            with: .color(Color(uiColor: color).opacity(0.72)),
                            style: StrokeStyle(
                                lineWidth: max(1, width),
                                lineCap: .round,
                                lineJoin: .round,
                                dash: [7, 5]
                            )
                        )
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    if start == nil {
                        start = value.startLocation
                    }
                    current = value.location
                }
                .onEnded { value in
                    defer {
                        start = nil
                        current = nil
                    }
                    guard let start else { return }
                    let end = value.location
                    let strokes = ShapeGeometry.strokes(
                        kind: kind,
                        from: start,
                        to: end,
                        color: color,
                        width: max(1, width)
                    )
                    if !strokes.isEmpty {
                        onCommit(strokes)
                    }
                }
        )
    }
}

// MARK: - Canvas

struct DrawingCanvasView: UIViewRepresentable {
    let noteID: UUID
    let drawingKey: String
    let pageSize: CGSize
    @ObservedObject var tools: DrawingTools
    @ObservedObject var controller: DrawingCanvasController
    let drawings: DrawingStore
    let pencilOnly: Bool
    let isDrawingEnabled: Bool
    let onChange: () -> Void

    func makeUIView(context: Context) -> PKCanvasView {
        let canvasView = PKCanvasView()
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        canvasView.isScrollEnabled = false
        canvasView.alwaysBounceVertical = false
        canvasView.alwaysBounceHorizontal = false
        canvasView.minimumZoomScale = 1
        canvasView.maximumZoomScale = 1
        canvasView.bouncesZoom = false
        canvasView.drawingPolicy = pencilOnly ? .pencilOnly : .anyInput
        canvasView.delegate = context.coordinator
        canvasView.contentInset = .zero

        context.coordinator.parent = self
        context.coordinator.controller = controller
        context.coordinator.load(noteID: noteID, key: drawingKey, into: canvasView)
        context.coordinator.apply(tools: tools, pencilOnly: pencilOnly, enabled: isDrawingEnabled, to: canvasView)

        let coordinator = context.coordinator
        controller.requestPersist = { [weak coordinator] in
            coordinator?.persistImmediately()
        }
        controller.persistSynchronously = { [weak coordinator] in
            coordinator?.persistSynchronously()
        }
        controller.attach(canvasView)

        return canvasView
    }

    func updateUIView(_ canvasView: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.controller = controller
        let coordinator = context.coordinator
        controller.requestPersist = { [weak coordinator] in
            coordinator?.persistImmediately()
        }
        controller.persistSynchronously = { [weak coordinator] in
            coordinator?.persistSynchronously()
        }

        if context.coordinator.noteID != noteID || context.coordinator.currentKey != drawingKey {
            context.coordinator.persistSynchronously()
            context.coordinator.load(noteID: noteID, key: drawingKey, into: canvasView)
        }

        context.coordinator.apply(
            tools: tools,
            pencilOnly: pencilOnly,
            enabled: isDrawingEnabled,
            to: canvasView
        )
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    static func dismantleUIView(_ uiView: PKCanvasView, coordinator: Coordinator) {
        coordinator.persistSynchronously()
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: DrawingCanvasView
        weak var controller: DrawingCanvasController?
        weak var canvas: PKCanvasView?
        private(set) var noteID = UUID()
        private(set) var currentKey = ""

        private var isLoading = false
        private var pendingSave: DispatchWorkItem?
        private var lastToolSignature = ""

        init(parent: DrawingCanvasView) {
            self.parent = parent
        }

        func load(noteID: UUID, key: String, into canvasView: PKCanvasView) {
            isLoading = true
            pendingSave?.cancel()
            self.noteID = noteID
            self.currentKey = key
            self.canvas = canvasView
            canvasView.drawing = parent.drawings.load(noteID: noteID, key: key) ?? PKDrawing()
            isLoading = false
            controller?.refreshUndoState()
        }

        func apply(tools: DrawingTools, pencilOnly: Bool, enabled: Bool, to canvasView: PKCanvasView) {
            let signature = "\(tools.tool.rawValue)-\(tools.colorHex)-\(tools.width)"
            if signature != lastToolSignature {
                lastToolSignature = signature
                canvasView.tool = tool(for: tools)
            }
            canvasView.drawingPolicy = pencilOnly ? .pencilOnly : .anyInput
            canvasView.isUserInteractionEnabled = enabled
        }

        private func tool(for tools: DrawingTools) -> PKTool {
            switch tools.tool {
            case .pen:
                return PKInkingTool(.pen, color: tools.color, width: tools.effectiveWidth)
            case .pencil:
                return PKInkingTool(.pencil, color: tools.color, width: tools.effectiveWidth)
            case .highlighter:
                return PKInkingTool(.marker, color: tools.highlighterColor, width: tools.effectiveWidth)
            case .eraser:
                return PKEraserTool(.vector)
            case .lasso:
                return PKLassoTool()
            case .shape:
                return PKInkingTool(.pen, color: tools.color, width: tools.effectiveWidth)
            }
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !isLoading else { return }
            controller?.refreshUndoState()
            scheduleSave()
        }

        private func scheduleSave() {
            pendingSave?.cancel()
            let item = DispatchWorkItem { [weak self] in
                self?.persistCurrent()
            }
            pendingSave = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
        }

        private func persistCurrent() {
            guard !currentKey.isEmpty, let canvasView = canvas else { return }
            let drawing = canvasView.drawing
            parent.drawings.save(drawing, noteID: noteID, key: currentKey) { [weak self] in
                self?.parent.onChange()
            }
        }

        func persistImmediately() {
            pendingSave?.cancel()
            guard !currentKey.isEmpty, let canvasView = canvas else { return }
            let drawing = canvasView.drawing
            parent.drawings.save(drawing, noteID: noteID, key: currentKey) { [weak self] in
                self?.parent.onChange()
            }
        }

        func persistSynchronously() {
            pendingSave?.cancel()
            guard !currentKey.isEmpty, let canvasView = canvas else { return }
            parent.drawings.saveNow(canvasView.drawing, noteID: noteID, key: currentKey)
            // Notify after the current SwiftUI update cycle so page switches and
            // teardown do not mutate state during layout.
            let callback = parent.onChange
            DispatchQueue.main.async(execute: callback)
        }
    }
}

// MARK: - Page thumbnails

enum PageThumbnailCache {
    static let images = NSCache<NSString, UIImage>()

    static func key(noteID: UUID, pageID: UUID) -> NSString {
        "\(noteID.uuidString)-\(pageID.uuidString)" as NSString
    }

    static func invalidate(noteID: UUID, pageID: UUID) {
        images.removeObject(forKey: key(noteID: noteID, pageID: pageID))
    }
}

struct NotebookPageThumbnail: View {
    @EnvironmentObject private var app: AppModel
    let noteID: UUID
    let page: Page
    var version: Int
    var size: CGSize = CGSize(width: 92, height: 130)

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            PaperBackground(template: page.template)
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
                    .controlSize(.mini)
                    .tint(CNColor.paperSecondary)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .task(id: version) {
            await load()
        }
    }

    private func load() async {
        let cached = PageThumbnailCache.images.object(forKey: PageThumbnailCache.key(noteID: noteID, pageID: page.id))
        if let cached {
            image = cached
            return
        }

        let drawings = app.drawings
        let template = page.template
        let pageID = page.id
        // Render one canonical thumbnail size. The rail and page manager
        // display the same cached image at different frames.
        let target = CGSize(width: 92, height: 130)
        let noteID = self.noteID

        let rendered = await Task.detached(priority: .utility) {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: target, format: format)
            let image = renderer.image { context in
                PaperUIKitRenderer.draw(template: template, in: context.cgContext, size: target)
                if let drawing = drawings.renderImage(
                    noteID: noteID,
                    key: "page-\(pageID.uuidString)",
                    pageSize: CNMetrics.pageLogicalSize,
                    scale: 0.36
                ) {
                    drawing.draw(in: CGRect(origin: .zero, size: target))
                }
            }
            PageThumbnailCache.images.setObject(
                image,
                forKey: PageThumbnailCache.key(noteID: noteID, pageID: pageID)
            )
            return image
        }.value

        image = rendered
    }
}
