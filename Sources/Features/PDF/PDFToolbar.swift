import SwiftUI
import UIKit

enum PDFTool: String, CaseIterable, Identifiable, Hashable {
    case pen
    case highlighter
    case eraser
    case lasso
    case text

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pen: return "Pen"
        case .highlighter: return "Highlighter"
        case .eraser: return "Eraser"
        case .lasso: return "Lasso"
        case .text: return "Text"
        }
    }

    var symbol: String {
        switch self {
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .eraser: return "eraser"
        case .lasso: return "lasso"
        case .text: return "textformat"
        }
    }

    var drawingTool: DrawingTool {
        switch self {
        case .pen: return .pen
        case .highlighter: return .highlighter
        case .eraser: return .eraser
        case .lasso: return .lasso
        case .text: return .pen
        }
    }
}

struct PDFToolbar: View {
    @ObservedObject var tools: DrawingTools
    @ObservedObject var controller: DrawingCanvasController
    @Binding var tool: PDFTool
    let onClearInk: () -> Void
    let onExportPage: () -> Void

    @State private var showColors = false
    @State private var showWidth = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar
            ScrollView(.horizontal, showsIndicators: false) {
                bar
            }
        }
    }

    private var bar: some View {
        HStack(spacing: 2) {
            Button {
                controller.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(!controller.canUndo)
            .opacity(controller.canUndo ? 1 : 0.3)
            .help("Undo")
            .accessibilityLabel("Undo")

            Button {
                controller.redo()
            } label: {
                Image(systemName: "arrow.uturn.forward")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .disabled(!controller.canRedo)
            .opacity(controller.canRedo ? 1 : 0.3)
            .help("Redo")
            .accessibilityLabel("Redo")

            divider

            ForEach(PDFTool.allCases) { option in
                Button {
                    CNHaptics.selection()
                    tool = option
                    if option != .text {
                        tools.tool = option.drawingTool
                    }
                } label: {
                    Image(systemName: option.symbol)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(tool == option ? CNColor.accent : CNColor.secondaryText)
                        .frame(width: 34, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(tool == option ? CNColor.accentSoft : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
            }

            divider

            Button {
                showColors = true
            } label: {
                ZStack {
                    Circle()
                        .fill(Color(uiColor: tools.color))
                        .frame(width: 20, height: 20)
                    Circle()
                        .stroke(Color.black.opacity(0.12), lineWidth: 0.7)
                        .frame(width: 20, height: 20)
                }
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Ink Colour")
            .accessibilityLabel("Ink Colour")
            .popover(isPresented: $showColors, arrowEdge: .bottom) {
                colorPopover
            }

            Button {
                showWidth = true
            } label: {
                VStack(spacing: 2.5) {
                    Capsule().frame(width: 16, height: 1)
                    Capsule().frame(width: 16, height: 2)
                    Capsule().frame(width: 16, height: 3.5)
                }
                .foregroundStyle(CNColor.secondaryText)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Stroke Width")
            .accessibilityLabel("Stroke Width")
            .popover(isPresented: $showWidth, arrowEdge: .bottom) {
                widthPopover
            }

            divider

            Menu {
                Button {
                    onExportPage()
                } label: {
                    Label("Export Page as Image…", systemImage: "photo")
                }
                Divider()
                Button(role: .destructive) {
                    onClearInk()
                } label: {
                    Label("Clear Ink", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(CNColor.secondaryText)
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .menuOrder(.fixed)
            .help("More")
            .accessibilityLabel("More")
        }
        .padding(.horizontal, 6)
        .frame(height: 46)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(CNColor.toolbarSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(CNColor.border, lineWidth: 1)
                )
                .cnCardShadow(strength: 0.85)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(CNColor.border)
            .frame(width: 1, height: 18)
            .padding(.horizontal, 3)
    }

    private var colorBinding: Binding<Color> {
        Binding(
            get: { Color(uiColor: tools.color) },
            set: { tools.color = UIColor($0) }
        )
    }

    private var colorPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ink Colour")
                .font(CNFont.text(11, weight: .semibold))
                .foregroundStyle(CNColor.secondaryText)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 10), count: 4), spacing: 10) {
                ForEach(DrawingTools.palette) { swatch in
                    Button {
                        tools.color = swatch.uiColor
                        showColors = false
                    } label: {
                        Circle()
                            .fill(Color(uiColor: swatch.uiColor))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Circle().stroke(
                                    tools.colorHex.caseInsensitiveCompare(swatch.hex) == .orderedSame
                                        ? CNColor.accent
                                        : CNColor.border.opacity(0.5),
                                    lineWidth: 1.2
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name)
                }
            }

            Divider().overlay(CNColor.border)

            ColorPicker("Custom Colour", selection: colorBinding, supportsOpacity: false)
                .font(CNFont.text(12, weight: .medium))
                .foregroundStyle(CNColor.secondaryText)
        }
        .padding(16)
        .frame(width: 205)
        .background(CNColor.canvas)
        .presentationCompactAdaptation(.popover)
    }

    private var widthPopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Stroke Width")
                    .font(CNFont.text(11, weight: .semibold))
                    .foregroundStyle(CNColor.secondaryText)
                Spacer()
                Text(String(format: "%.1f", tools.width))
                    .font(CNFont.mono(10))
                    .foregroundStyle(CNColor.tertiaryText)
            }

            HStack {
                Spacer()
                Capsule()
                    .fill(Color(uiColor: tools.color))
                    .frame(width: 160, height: max(1, min(tools.effectiveWidth, 26)))
                Spacer()
            }
            .frame(height: 30)

            Slider(value: $tools.width, in: 1...18, step: 0.2)
                .tint(CNColor.accent)
        }
        .padding(16)
        .frame(width: 230)
        .background(CNColor.canvas)
        .presentationCompactAdaptation(.popover)
    }
}
