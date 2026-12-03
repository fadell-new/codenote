import SwiftUI
import UIKit

// MARK: - Styles

enum RichTextStyle: String, CaseIterable, Identifiable {
    case body
    case title
    case heading
    case subheading

    var id: String { rawValue }

    var title: String {
        switch self {
        case .body: return "Body"
        case .title: return "Title"
        case .heading: return "Heading"
        case .subheading: return "Subheading"
        }
    }

    var font: UIFont {
        switch self {
        case .body: return CNUIFont.text(17)
        case .title: return CNUIFont.serif(30, weight: .semibold)
        case .heading: return CNUIFont.serif(23, weight: .semibold)
        case .subheading: return CNUIFont.serif(19, weight: .medium)
        }
    }

    var lineSpacing: CGFloat {
        switch self {
        case .body: return 5
        case .title: return 5
        case .heading: return 4
        case .subheading: return 4
        }
    }

    var paragraphSpacing: CGFloat {
        switch self {
        case .body: return 8
        case .title: return 14
        case .heading: return 11
        case .subheading: return 9
        }
    }
}

// MARK: - Controller

final class RichTextController: ObservableObject {
    weak var textView: RichTextView?
    var onChange: (() -> Void)?

    @Published private(set) var isEmpty = true
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    private var pendingDocument: NSAttributedString?

    private let ink = UIColor(hex: 0x27251F)
    private let accent = UIColor(hex: 0x3A5C4E)
    private let paperLine = UIColor(hex: 0xDAD3C4)
    private let paperFill = UIColor(hex: 0xF0EBE1)

    var document: NSAttributedString {
        if let textView {
            return NSAttributedString(attributedString: textView.attributedText)
        }
        return pendingDocument ?? NSAttributedString()
    }

    func attach(_ view: RichTextView) {
        textView = view
        if let pendingDocument {
            applyDocument(pendingDocument)
            self.pendingDocument = nil
        }
        refreshState()
    }

    func setDocument(_ document: NSAttributedString) {
        guard textView != nil else {
            pendingDocument = NSAttributedString(attributedString: document)
            return
        }
        applyDocument(document)
    }

    private func applyDocument(_ document: NSAttributedString) {
        guard let textView else { return }
        textView.attributedText = NSAttributedString(attributedString: document)
        textView.typingAttributes = RichTextStore.bodyAttributes()
        textView.selectedRange = NSRange(location: 0, length: 0)
        textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
        refreshState()
    }

    func focus() {
        textView?.becomeFirstResponder()
    }

    func dismissKeyboard() {
        textView?.resignFirstResponder()
    }

    func notifyTextChanged() {
        refreshState()
        onChange?()
    }

    private func refreshState() {
        guard let textView else {
            let empty = (pendingDocument?.length ?? 0) == 0
            if isEmpty != empty { isEmpty = empty }
            if canUndo { canUndo = false }
            if canRedo { canRedo = false }
            return
        }
        let trimmed = textView.attributedText.string.trimmingCharacters(in: .whitespacesAndNewlines)
        let nowEmpty = textView.attributedText.length == 0 || trimmed.isEmpty
        if isEmpty != nowEmpty { isEmpty = nowEmpty }
        let undo = textView.undoManager?.canUndo ?? false
        let redo = textView.undoManager?.canRedo ?? false
        if canUndo != undo { canUndo = undo }
        if canRedo != redo { canRedo = redo }
    }

    private func edited() {
        refreshState()
        onChange?()
    }

    func undo() {
        guard let textView else { return }
        textView.undoManager?.undo()
        DispatchQueue.main.async { [weak self] in
            self?.notifyTextChanged()
        }
    }

    func redo() {
        guard let textView else { return }
        textView.undoManager?.redo()
        DispatchQueue.main.async { [weak self] in
            self?.notifyTextChanged()
        }
    }

    // MARK: Inline formatting

    func toggleBold() {
        toggleTrait(.traitBold)
    }

    func toggleItalic() {
        toggleTrait(.traitItalic)
    }

    private func toggleTrait(_ trait: UIFontDescriptor.SymbolicTraits) {
        guard let textView else { return }
        let range = textView.selectedRange
        let storage = textView.textStorage

        if range.length == 0 {
            let current = textView.typingAttributes[.font] as? UIFont ?? CNUIFont.text(17)
            textView.typingAttributes[.font] = toggledFont(current, trait: trait)
            return
        }

        storage.beginEditing()
        storage.enumerateAttribute(.font, in: range, options: []) { value, subrange, _ in
            let font = value as? UIFont ?? CNUIFont.text(17)
            storage.addAttribute(.font, value: toggledFont(font, trait: trait), range: subrange)
        }
        storage.endEditing()

        if let font = storage.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont {
            textView.typingAttributes[.font] = font
        }
        edited()
    }

    private func toggledFont(_ font: UIFont, trait: UIFontDescriptor.SymbolicTraits) -> UIFont {
        var traits = font.fontDescriptor.symbolicTraits
        if traits.contains(trait) {
            traits.remove(trait)
        } else {
            traits.insert(trait)
        }
        guard let descriptor = font.fontDescriptor.withSymbolicTraits(traits) else { return font }
        return UIFont(descriptor: descriptor, size: font.pointSize)
    }

    func toggleUnderline() {
        toggleLineAttribute(.underlineStyle)
    }

    func toggleStrikethrough() {
        toggleLineAttribute(.strikethroughStyle)
    }

    private func toggleLineAttribute(_ key: NSAttributedString.Key) {
        guard let textView else { return }
        let range = textView.selectedRange
        let storage = textView.textStorage

        if range.length == 0 {
            if (textView.typingAttributes[key] as? Int) != nil {
                textView.typingAttributes.removeValue(forKey: key)
            } else {
                textView.typingAttributes[key] = NSUnderlineStyle.single.rawValue
            }
            return
        }

        var hasAttribute = false
        storage.enumerateAttribute(key, in: range, options: []) { value, _, stop in
            if value != nil {
                hasAttribute = true
                stop.pointee = true
            }
        }

        if hasAttribute {
            storage.removeAttribute(key, range: range)
            textView.typingAttributes.removeValue(forKey: key)
        } else {
            storage.addAttribute(key, value: NSUnderlineStyle.single.rawValue, range: range)
            textView.typingAttributes[key] = NSUnderlineStyle.single.rawValue
        }
        edited()
    }

    func applyTextColor(_ color: UIColor) {
        guard let textView else { return }
        let range = textView.selectedRange
        if range.length == 0 {
            textView.typingAttributes[.foregroundColor] = color
            return
        }
        textView.textStorage.addAttribute(.foregroundColor, value: color, range: range)
        textView.typingAttributes[.foregroundColor] = color
        edited()
    }

    func applyHighlight(_ color: UIColor?) {
        guard let textView else { return }
        let range = textView.selectedRange
        let storage = textView.textStorage

        if range.length == 0 {
            if let color {
                textView.typingAttributes[.backgroundColor] = color
            } else {
                textView.typingAttributes.removeValue(forKey: .backgroundColor)
            }
            return
        }

        if let color {
            storage.addAttribute(.backgroundColor, value: color, range: range)
            textView.typingAttributes[.backgroundColor] = color
        } else {
            storage.removeAttribute(.backgroundColor, range: range)
            textView.typingAttributes.removeValue(forKey: .backgroundColor)
        }
        edited()
    }

    func applyStyle(_ style: RichTextStyle) {
        guard let textView else { return }
        let storage = textView.textStorage
        let selection = textView.selectedRange

        if storage.length == 0 {
            textView.typingAttributes[.font] = style.font
            textView.typingAttributes[.paragraphStyle] = paragraphStyle(for: style)
            return
        }

        let nsString = storage.string as NSString
        let safeLocation = min(selection.location, nsString.length)
        let paragraphRange = nsString.paragraphRange(
            for: selection.length > 0
                ? selection
                : NSRange(location: safeLocation, length: 0)
        )
        guard paragraphRange.length > 0 else { return }

        storage.beginEditing()
        storage.enumerateAttribute(.font, in: paragraphRange, options: []) { value, subrange, _ in
            let original = value as? UIFont ?? CNUIFont.text(17)
            let traits = original.fontDescriptor.symbolicTraits.intersection([.traitBold, .traitItalic])
            var font = style.font
            if !traits.isEmpty, let descriptor = font.fontDescriptor.withSymbolicTraits(
                font.fontDescriptor.symbolicTraits.union(traits)
            ) {
                font = UIFont(descriptor: descriptor, size: font.pointSize)
            }
            storage.addAttribute(.font, value: font, range: subrange)
        }

        if let existing = storage.attribute(.paragraphStyle, at: paragraphRange.location, effectiveRange: nil) as? NSParagraphStyle,
           let paragraph = existing.mutableCopy() as? NSMutableParagraphStyle {
            paragraph.lineSpacing = style.lineSpacing
            paragraph.paragraphSpacing = style.paragraphSpacing
            paragraph.minimumLineHeight = max(paragraph.minimumLineHeight, style.font.pointSize * 1.36)
            storage.addAttribute(.paragraphStyle, value: paragraph, range: paragraphRange)
            textView.typingAttributes[.paragraphStyle] = paragraph
        } else {
            let paragraph = paragraphStyle(for: style)
            storage.addAttribute(.paragraphStyle, value: paragraph, range: paragraphRange)
            textView.typingAttributes[.paragraphStyle] = paragraph
        }

        storage.endEditing()
        textView.typingAttributes[.font] = style.font
        edited()
    }

    private func paragraphStyle(for style: RichTextStyle) -> NSMutableParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = style.lineSpacing
        paragraph.paragraphSpacing = style.paragraphSpacing
        paragraph.minimumLineHeight = style.font.pointSize * 1.36
        return paragraph
    }

    // MARK: Lists

    private enum ListKind: Equatable {
        case bullet
        case numbered
        case checklist
    }

    func toggleBulletList() { toggleList(.bullet) }
    func toggleNumberedList() { toggleList(.numbered) }
    func toggleChecklist() { toggleList(.checklist) }

    private func toggleList(_ desired: ListKind) {
        guard let textView else { return }
        let storage = textView.textStorage
        let nsString = storage.string as NSString
        let selection = textView.selectedRange
        let safeLocation = min(selection.location, nsString.length)
        let block = nsString.paragraphRange(
            for: selection.length > 0
                ? selection
                : NSRange(location: safeLocation, length: 0)
        )

        var lines: [NSRange] = []
        var cursor = block.location
        let blockEnd = NSMaxRange(block)
        if blockEnd == block.location {
            lines = [NSRange(location: block.location, length: 0)]
        } else {
            while cursor < blockEnd {
                let line = nsString.lineRange(for: NSRange(location: cursor, length: 0))
                lines.append(line)
                if line.length == 0 { break }
                cursor = NSMaxRange(line)
            }
        }

        let lineInfo = lines.map { line -> (range: NSRange, kind: ListKind?, prefixLength: Int, hasContent: Bool) in
            let prefix = prefixInfo(at: line.location, in: nsString, limit: min(NSMaxRange(line), nsString.length))
            let contentRange = NSRange(location: line.location, length: max(0, line.length - 1))
            let content = contentRange.length > 0 ? nsString.substring(with: contentRange) : ""
            let trimmed = content
                .replacingOccurrences(of: "•", with: "")
                .replacingOccurrences(of: "☐", with: "")
                .replacingOccurrences(of: "☑", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let hasContent = !trimmed.isEmpty
            return (line, prefix?.kind, prefix?.length ?? 0, hasContent)
        }

        let contentLines = lineInfo.filter { $0.hasContent }
        let allHaveDesired = !contentLines.isEmpty && contentLines.allSatisfy { $0.kind == desired }
        let shouldEnable = !allHaveDesired

        storage.beginEditing()
        for (index, info) in lineInfo.enumerated().reversed() {
            if info.prefixLength > 0, info.kind != nil {
                storage.deleteCharacters(in: NSRange(location: info.range.location, length: info.prefixLength))
            }
            if shouldEnable {
                let prefix: String
                switch desired {
                case .bullet: prefix = "• "
                case .numbered: prefix = "\(index + 1). "
                case .checklist: prefix = "☐ "
                }
                let attributeLocation = min(info.range.location, storage.length)
                let attributes: [NSAttributedString.Key: Any]
                if attributeLocation < storage.length {
                    attributes = storage.attributes(at: attributeLocation, effectiveRange: nil)
                } else {
                    attributes = textView.typingAttributes
                }
                storage.insert(NSAttributedString(string: prefix, attributes: attributes), at: info.range.location)
            }
        }

        var netChange = 0
        for info in lineInfo {
            if info.prefixLength > 0 { netChange -= info.prefixLength }
            if shouldEnable {
                netChange += desired == .numbered ? "\(1). ".count : 2
            }
        }
        let newCursor = min(max(0, NSMaxRange(block) + netChange), storage.length)
        storage.endEditing()
        textView.selectedRange = NSRange(location: newCursor, length: 0)
        edited()
    }

    private func prefixInfo(at location: Int, in string: NSString, limit: Int) -> (kind: ListKind, length: Int)? {
        guard location < limit, location + 1 < limit else { return nil }

        let first = string.character(at: location)
        let second = string.character(at: location + 1)

        if first == 0x2022, second == 0x20 {
            return (.bullet, 2)
        }
        if (first == 0x2610 || first == 0x2611), second == 0x20 {
            return (.checklist, 2)
        }

        var cursor = location
        var digits = 0
        while cursor < limit {
            let character = string.character(at: cursor)
            if character >= 0x30, character <= 0x39 {
                digits += 1
                cursor += 1
            } else {
                break
            }
        }
        if digits > 0, cursor + 1 < limit,
           string.character(at: cursor) == 0x2E,
           string.character(at: cursor + 1) == 0x20 {
            return (.numbered, cursor + 2 - location)
        }
        return nil
    }

    func requestChecklistToggle(near offset: Int) {
        guard let textView, textView.textStorage.length > 0 else { return }
        let nsString = textView.textStorage.string as NSString
        var candidateIndex: Int?

        for delta in [0, -1, 1, -2, 2] {
            let index = offset + delta
            guard index >= 0, index < nsString.length else { continue }
            let character = nsString.character(at: index)
            if character == 0x2610 || character == 0x2611 {
                candidateIndex = index
                break
            }
        }

        guard let index = candidateIndex else { return }
        let lineStart = nsString.paragraphRange(for: NSRange(location: index, length: 0)).location
        guard index == lineStart else { return }

        let replacement = nsString.character(at: index) == 0x2610 ? "☑" : "☐"
        textView.textStorage.replaceCharacters(in: NSRange(location: index, length: 1), with: replacement)
        textView.selectedRange = NSRange(location: min(index + 2, textView.textStorage.length), length: 0)
        edited()
    }

    // MARK: Insertions

    func insertLink(_ rawURL: String, title: String? = nil) {
        guard let textView else { return }
        var value = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if !value.contains("://") {
            value = "https://\(value)"
        }
        guard let url = URL(string: value) else { return }

        let selection = textView.selectedRange
        let linkAttributes: [NSAttributedString.Key: Any] = [
            .link: url,
            .foregroundColor: accent,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]

        if selection.length > 0 {
            textView.textStorage.addAttributes(linkAttributes, range: selection)
            textView.selectedRange = NSRange(location: NSMaxRange(selection), length: 0)
        } else {
            let display = title?.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = (display?.isEmpty == false ? display! : (url.host ?? value))
            var attributes = textView.typingAttributes
            attributes.merge(linkAttributes) { _, new in new }
            let link = NSAttributedString(string: label, attributes: attributes)
            textView.textStorage.insert(link, at: min(selection.location, textView.textStorage.length))
            textView.selectedRange = NSRange(location: selection.location + link.length, length: 0)
        }
        edited()
    }

    func insertTable() {
        guard let textView else { return }
        let storage = textView.textStorage
        let location = min(textView.selectedRange.location, storage.length)
        let nsString = storage.string as NSString
        let needsLeadingNewline = location > 0 && nsString.character(at: location - 1) != 0x0A

        // The iOS SDK does not expose NSTextTable to Swift, so Codenote uses
        // a tab-aligned text table. It stays fully editable with a keyboard,
        // works with Thai and other scripts, and survives archiving.
        let columnWidths: [CGFloat] = [0, 182, 364]
        let tabStops = columnWidths.map { location in
            NSTextTab(textAlignment: .left, location: location, options: [:])
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = tabStops
        paragraph.defaultTabInterval = 182
        paragraph.lineSpacing = 3
        paragraph.paragraphSpacing = 0

        let headerAttributes: [NSAttributedString.Key: Any] = [
            .font: CNUIFont.text(13, weight: .semibold),
            .foregroundColor: ink,
            .backgroundColor: paperFill,
            .paragraphStyle: paragraph
        ]
        let cellAttributes: [NSAttributedString.Key: Any] = [
            .font: CNUIFont.text(13),
            .foregroundColor: ink,
            .paragraphStyle: paragraph
        ]

        let result = NSMutableAttributedString()
        if needsLeadingNewline {
            result.append(NSAttributedString(string: "\n", attributes: textView.typingAttributes))
        }

        let rows = [
            ["Item", "Notes", "Done"],
            ["", "", ""],
            ["", "", ""]
        ]
        for (index, row) in rows.enumerated() {
            result.append(
                NSAttributedString(
                    string: row.joined(separator: "\t") + "\n",
                    attributes: index == 0 ? headerAttributes : cellAttributes
                )
            )
        }

        result.append(NSAttributedString(string: "\n", attributes: textView.typingAttributes))
        storage.insert(result, at: location)
        textView.selectedRange = NSRange(location: location + result.length, length: 0)
        edited()
    }

    func insertImage(_ image: UIImage) {
        guard let textView else { return }
        let maxDimension: CGFloat = 1600
        let longest = max(image.size.width, image.size.height)
        let resizeScale = min(1, maxDimension / max(longest, 1))
        let target = CGSize(
            width: max(1, image.size.width * resizeScale),
            height: max(1, image.size.height * resizeScale)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }

        let attachment = NSTextAttachment()
        attachment.image = resized
        let displayWidth = min(430, max(120, (textView.bounds.width - 84)))
        let displayHeight = displayWidth * (resized.size.height / max(resized.size.width, 1))
        attachment.bounds = CGRect(x: 0, y: 0, width: displayWidth, height: displayHeight)

        let storage = textView.textStorage
        let location = min(textView.selectedRange.location, storage.length)
        let nsString = storage.string as NSString
        let needsLeadingNewline = location > 0 && nsString.character(at: location - 1) != 0x0A

        let insertion = NSMutableAttributedString()
        if needsLeadingNewline {
            insertion.append(NSAttributedString(string: "\n", attributes: textView.typingAttributes))
        }
        insertion.append(NSAttributedString(attachment: attachment))
        insertion.append(NSAttributedString(string: "\n", attributes: textView.typingAttributes))

        storage.insert(insertion, at: location)
        textView.selectedRange = NSRange(location: location + insertion.length, length: 0)
        edited()
    }
}

// MARK: - UITextView

final class RichTextView: UITextView {
    weak var controller: RichTextController?

    override var keyCommands: [UIKeyCommand]? {
        let base = super.keyCommands ?? []
        let commands = [
            UIKeyCommand(title: "Bold", action: #selector(commandBold), input: "b", modifierFlags: .command),
            UIKeyCommand(title: "Italic", action: #selector(commandItalic), input: "i", modifierFlags: .command),
            UIKeyCommand(title: "Underline", action: #selector(commandUnderline), input: "u", modifierFlags: .command),
            UIKeyCommand(
                title: "Highlight",
                action: #selector(commandHighlight),
                input: "h",
                modifierFlags: [.command, .shift]
            )
        ]
        return base + commands
    }

    @objc private func commandBold() { controller?.toggleBold() }
    @objc private func commandItalic() { controller?.toggleItalic() }
    @objc private func commandUnderline() { controller?.toggleUnderline() }
    @objc private func commandHighlight() {
        controller?.applyHighlight(UIColor(hex: 0xF2D98A))
    }
}

struct RichTextEditorRepresentable: UIViewRepresentable {
    @ObservedObject var controller: RichTextController
    var isEditable: Bool
    var isDark: Bool
    var onChange: () -> Void

    func makeUIView(context: Context) -> RichTextView {
        let textView = RichTextView(usingTextLayoutManager: false)
        textView.backgroundColor = .clear
        textView.isOpaque = false
        textView.isScrollEnabled = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.alwaysBounceVertical = true
        textView.alwaysBounceHorizontal = false
        textView.showsVerticalScrollIndicator = true
        textView.showsHorizontalScrollIndicator = false
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainer.widthTracksTextView = true
        textView.overrideUserInterfaceStyle = .light
        textView.tintColor = UIColor(hex: 0x3A5C4E)
        textView.keyboardDismissMode = .interactive
        textView.keyboardAppearance = isDark ? .dark : .light
        textView.autocorrectionType = .yes
        textView.spellCheckingType = .yes
        textView.linkTextAttributes = [
            .foregroundColor: UIColor(hex: 0x3A5C4E),
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        textView.textColor = UIColor(hex: 0x27251F)
        textView.font = CNUIFont.text(17)
        textView.typingAttributes = RichTextStore.bodyAttributes()
        textView.delegate = context.coordinator
        textView.controller = controller
        textView.accessibilityLabel = "Note body"

        context.coordinator.textView = textView
        context.coordinator.onChange = onChange
        controller.onChange = onChange
        controller.attach(textView)

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.cancelsTouchesInView = false
        textView.addGestureRecognizer(tap)

        return textView
    }

    func updateUIView(_ textView: RichTextView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.textView = textView
        controller.onChange = onChange
        textView.isEditable = isEditable
        textView.keyboardAppearance = isDark ? .dark : .light
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, onChange: onChange)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        weak var textView: RichTextView?
        var onChange: () -> Void
        let controller: RichTextController

        init(controller: RichTextController, onChange: @escaping () -> Void) {
            self.controller = controller
            self.onChange = onChange
        }

        func textViewDidChange(_ textView: UITextView) {
            controller.notifyTextChanged()
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let textView, gesture.state == .ended else { return }
            let point = gesture.location(in: textView)
            guard let position = textView.closestPosition(to: point) else { return }
            let offset = textView.offset(from: textView.beginningOfDocument, to: position)
            controller.requestChecklistToggle(near: offset)
        }
    }
}
