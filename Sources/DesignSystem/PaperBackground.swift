import SwiftUI
import UIKit

/// The same paper geometry, drawn with Core Graphics for PDF and image export.
enum PaperUIKitRenderer {
    static func draw(template: PaperTemplate, in context: CGContext, size: CGSize) {
        let scale = size.width / CNMetrics.pageLogicalSize.width
        context.saveGState()
        UIColor(hex: 0xFBF8F0).setFill()
        context.fill(CGRect(origin: .zero, size: size))

        for mark in PaperGeometry.marks(for: template, size: size) {
            let width = max(0.5, mark.width * scale)
            switch mark.role {
            case .dot:
                context.setFillColor(UIColor(hex: 0xDAD3C4).cgColor)
                let radius = mark.width * scale
                context.fillEllipse(in: CGRect(
                    x: mark.start.x - radius,
                    y: mark.start.y - radius,
                    width: radius * 2,
                    height: radius * 2
                ))
            case .rule:
                context.setStrokeColor(UIColor(hex: 0xDAD3C4).withAlphaComponent(0.78).cgColor)
                context.setLineWidth(width)
                context.move(to: mark.start)
                context.addLine(to: mark.end)
                context.strokePath()
            case .strong:
                context.setStrokeColor(UIColor(hex: 0x746E62).withAlphaComponent(0.30).cgColor)
                context.setLineWidth(width)
                context.move(to: mark.start)
                context.addLine(to: mark.end)
                context.strokePath()
            case .margin:
                context.setStrokeColor(UIColor(hex: 0xD6B5A1).withAlphaComponent(0.62).cgColor)
                context.setLineWidth(width)
                context.move(to: mark.start)
                context.addLine(to: mark.end)
                context.strokePath()
            }
        }
        context.restoreGState()
    }
}

struct PaperMark {
    enum Role: Equatable {
        case rule
        case strong
        case margin
        case dot
    }

    let role: Role
    let start: CGPoint
    let end: CGPoint
    let width: CGFloat
}

enum PaperGeometry {
    static func marks(for template: PaperTemplate, size: CGSize) -> [PaperMark] {
        guard size.width > 0, size.height > 0 else { return [] }
        let width = size.width
        let height = size.height

        switch template {
        case .blank:
            return []

        case .ruled:
            var result: [PaperMark] = []
            let top = height * 0.105
            let bottom = height * 0.945
            let spacing = height / 31
            let marginX = width * 0.085
            result.append(
                PaperMark(
                    role: .margin,
                    start: CGPoint(x: marginX, y: top),
                    end: CGPoint(x: marginX, y: bottom),
                    width: 1
                )
            )
            var y = top + spacing
            while y < bottom {
                result.append(
                    PaperMark(
                        role: .rule,
                        start: CGPoint(x: width * 0.065, y: y),
                        end: CGPoint(x: width * 0.935, y: y),
                        width: 1
                    )
                )
                y += spacing
            }
            return result

        case .grid:
            var result: [PaperMark] = []
            let insetX = width * 0.055
            let insetY = height * 0.04
            let step = width / 24
            var x = insetX
            while x <= width - insetX {
                result.append(
                    PaperMark(
                        role: .rule,
                        start: CGPoint(x: x, y: insetY),
                        end: CGPoint(x: x, y: height - insetY),
                        width: 0.7
                    )
                )
                x += step
            }
            var y = insetY
            while y <= height - insetY {
                result.append(
                    PaperMark(
                        role: .rule,
                        start: CGPoint(x: insetX, y: y),
                        end: CGPoint(x: width - insetX, y: y),
                        width: 0.7
                    )
                )
                y += step
            }
            return result

        case .dotted:
            var result: [PaperMark] = []
            let stepX = width / 24
            let stepY = height / 34
            var row = 1
            while CGFloat(row) * stepY < height - stepY {
                var column = 1
                while CGFloat(column) * stepX < width - stepX {
                    let point = CGPoint(x: CGFloat(column) * stepX, y: CGFloat(row) * stepY)
                    result.append(PaperMark(role: .dot, start: point, end: point, width: 1.05))
                    column += 1
                }
                row += 1
            }
            return result

        case .cornell:
            var result: [PaperMark] = []
            let top = height * 0.11
            let summary = height * 0.82
            let cueX = width * 0.30
            let left = width * 0.065
            let right = width * 0.935

            result.append(
                PaperMark(role: .strong, start: CGPoint(x: left, y: top), end: CGPoint(x: right, y: top), width: 1.2)
            )
            result.append(
                PaperMark(role: .strong, start: CGPoint(x: left, y: summary), end: CGPoint(x: right, y: summary), width: 1.2)
            )
            result.append(
                PaperMark(role: .margin, start: CGPoint(x: cueX, y: top), end: CGPoint(x: cueX, y: summary), width: 1)
            )

            let spacing = height / 34
            var y = top + spacing
            while y < summary - 4 {
                result.append(
                    PaperMark(role: .rule, start: CGPoint(x: left, y: y), end: CGPoint(x: cueX - 8, y: y), width: 0.7)
                )
                result.append(
                    PaperMark(role: .rule, start: CGPoint(x: cueX + 10, y: y), end: CGPoint(x: right, y: y), width: 0.7)
                )
                y += spacing
            }
            return result

        case .music:
            var result: [PaperMark] = []
            let left = width * 0.075
            let right = width * 0.925
            let lineGap = height * 0.0082
            let staffGap = height * 0.044
            let startY = height * 0.135
            let staffHeight = lineGap * 4

            for staff in 0..<6 {
                let top = startY + CGFloat(staff) * (staffHeight + staffGap)
                for line in 0..<5 {
                    let y = top + CGFloat(line) * lineGap
                    result.append(
                        PaperMark(
                            role: line == 0 || line == 4 ? .strong : .rule,
                            start: CGPoint(x: left, y: y),
                            end: CGPoint(x: right, y: y),
                            width: line == 0 || line == 4 ? 0.9 : 0.7
                        )
                    )
                }
                // A quiet bracket at the start of each system.
                result.append(
                    PaperMark(
                        role: .strong,
                        start: CGPoint(x: left, y: top),
                        end: CGPoint(x: left, y: top + staffHeight),
                        width: 1.1
                    )
                )
            }
            return result
        }
    }
}

struct PaperBackground: View {
    var template: PaperTemplate
    var showsShadowTint = false

    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(CNColor.paper)
            )

            for mark in PaperGeometry.marks(for: template, size: size) {
                switch mark.role {
                case .dot:
                    let rect = CGRect(
                        x: mark.start.x - mark.width,
                        y: mark.start.y - mark.width,
                        width: mark.width * 2,
                        height: mark.width * 2
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(CNColor.paperLine.opacity(0.9)))
                case .rule:
                    var path = Path()
                    path.move(to: mark.start)
                    path.addLine(to: mark.end)
                    context.stroke(path, with: .color(CNColor.paperLine.opacity(0.78)), lineWidth: mark.width)
                case .strong:
                    var path = Path()
                    path.move(to: mark.start)
                    path.addLine(to: mark.end)
                    context.stroke(path, with: .color(CNColor.paperSecondary.opacity(0.30)), lineWidth: mark.width)
                case .margin:
                    var path = Path()
                    path.move(to: mark.start)
                    path.addLine(to: mark.end)
                    context.stroke(path, with: .color(CNColor.paperMargin.opacity(0.62)), lineWidth: mark.width)
                }
            }
        }
        .overlay {
            if showsShadowTint {
                LinearGradient(
                    colors: [Color.black.opacity(0.025), .clear, Color.black.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
        }
    }
}

struct PaperTemplateSwatch: View {
    let template: PaperTemplate
    var selected = false
    var previewHeight: CGFloat = 96

    var body: some View {
        VStack(spacing: 7) {
            PaperBackground(template: template)
                .aspectRatio(0.72, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(selected ? CNColor.accent : CNColor.border, lineWidth: selected ? 1.6 : 1)
                )
                .frame(height: previewHeight)

            Text(template.title)
                .font(CNFont.text(11, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? CNColor.accent : CNColor.secondaryText)
                .lineLimit(1)
        }
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? CNColor.accentWash : Color.clear)
        )
        .contentShape(Rectangle())
    }
}
