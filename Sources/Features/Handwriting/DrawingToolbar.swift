import SwiftUI
import UIKit

struct DrawingToolbar: View {
    @ObservedObject var tools: DrawingTools
    @ObservedObject var controller: DrawingCanvasController
    var isEnabled = true
    let onClear: () -> Void

    @State private var showColors = false
    @State private var showWidth = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            bar
            ScrollView(.horizontal, showsIndicators: false) {
                bar
            }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }

    private var bar: some View {
        HStack(spacing: 2) {
            smallButton("arrow.uturn.backward", help: "Undo", enabled: controller.canUndo) {
                controller.undo()
            }
            smallButton("arrow.uturn.forward", help: "Redo", enabled: controller.canRedo) {
                controller.redo()
            }

            toolbarDivider

            toolButton(.pen)
            toolButton(.pencil)
            toolButton(.highlighter)
            toolButton(.eraser)
            toolButton(.lasso)
            shapeMenu

            toolbarDivider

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

            toolbarDivider

            Menu {
                Button(role: .destructive) {
                    onClear()
                } label: {
                    Label("Clear Page…", systemImage: "trash")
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

    private var toolbarDivider: some View {
        Rectangle()
            .fill(CNColor.border)
            .frame(width: 1, height: 18)
            .padding(.horizontal, 3)
    }

    private func smallButton(_ symbol: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(CNColor.secondaryText)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .help(help)
        .accessibilityLabel(help)
    }

    private func toolButton(_ tool: DrawingTool) -> some View {
        Button {
            CNHaptics.selection()
            tools.tool = tool
        } label: {
            Image(systemName: tool.symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tools.tool == tool ? CNColor.accent : CNColor.secondaryText)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tools.tool == tool ? CNColor.accentSoft : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tool.title)
        .accessibilityLabel(tool.title)
    }

    private var shapeMenu: some View {
        Menu {
            ForEach(ShapeKind.allCases) { kind in
                Button {
                    CNHaptics.selection()
                    tools.shape = kind
                    tools.tool = .shape
                } label: {
                    Label(kind.title, systemImage: tools.tool == .shape && tools.shape == kind ? "checkmark" : kind.symbol)
                }
            }
        } label: {
            Image(systemName: tools.tool == .shape ? tools.shape.symbol : "square.on.circle")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tools.tool == .shape ? CNColor.accent : CNColor.secondaryText)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tools.tool == .shape ? CNColor.accentSoft : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .help("Shape")
        .accessibilityLabel("Shape")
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

            Divider()
                .overlay(CNColor.border)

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
