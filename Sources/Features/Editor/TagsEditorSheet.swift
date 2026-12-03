import SwiftData
import SwiftUI

struct TagsEditorSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Note.updatedAt, order: .reverse) private var allNotes: [Note]
    @Bindable var note: Note

    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    private struct TagSuggestion: Identifiable {
        let name: String
        let count: Int
        var id: String { name }
    }

    private var suggestions: [TagSuggestion] {
        var counts: [String: Int] = [:]
        for item in allNotes where !item.isTrashed {
            for tag in item.tagNames where !note.tagNames.contains(where: {
                $0.caseInsensitiveCompare(tag) == .orderedSame
            }) {
                counts[tag, default: 0] += 1
            }
        }
        return counts
            .map { TagSuggestion(name: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                }
                return lhs.count > rhs.count
            }
            .prefix(10)
            .map { $0 }
    }

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(
                title: "Tags",
                subtitle: note.displayTitle,
                close: { dismiss() }
            )

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    TextField("Add a tag", text: $draft)
                        .font(CNFont.text(14))
                        .textFieldStyle(.plain)
                        .focused($fieldFocused)
                        .submitLabel(.done)
                        .onSubmit(addTag)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(CNColor.field)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(fieldFocused ? CNColor.accent : CNColor.border, lineWidth: 1)
                                )
                        )

                    Button {
                        addTag()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .buttonStyle(CNPrimaryButtonStyle(compact: true))
                    .disabled(cleanedDraft.isEmpty)
                }

                VStack(alignment: .leading, spacing: 9) {
                    SectionLabel(title: "On this note")
                    if note.tagNames.isEmpty {
                        Text("No tags yet. Add one above to make this note easier to find.")
                            .font(CNFont.text(12))
                            .foregroundStyle(CNColor.tertiaryText)
                            .lineSpacing(2)
                    } else {
                        FlowLayout(spacing: 7) {
                            ForEach(note.tagNames, id: \.self) { tag in
                                Button {
                                    removeTag(tag)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("#\(tag)")
                                            .font(CNFont.text(11.5, weight: .medium))
                                        Image(systemName: "xmark")
                                            .font(.system(size: 7, weight: .bold))
                                    }
                                    .foregroundStyle(CNTagColor.color(for: tag))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(CNTagColor.color(for: tag).opacity(0.12))
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove tag \(tag)")
                            }
                        }
                    }
                }

                if !suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        SectionLabel(title: "Used in your library")
                        FlowLayout(spacing: 7) {
                            ForEach(suggestions) { suggestion in
                                Button {
                                    addExistingTag(suggestion.name)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus")
                                            .font(.system(size: 7, weight: .bold))
                                        Text(suggestion.name)
                                            .font(CNFont.text(11.5, weight: .medium))
                                    }
                                    .foregroundStyle(CNColor.secondaryText)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(CNColor.surfaceSunken)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 2)

            HStack {
                Text("Use Command-F to search tags too.")
                    .font(CNFont.text(10.5))
                    .foregroundStyle(CNColor.tertiaryText)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(CNPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(460)])
        .presentationDragIndicator(.visible)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                fieldFocused = true
            }
        }
    }

    private var cleanedDraft: String {
        var value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasPrefix("#") { value.removeFirst() }
        return value
    }

    private func addTag() {
        let value = cleanedDraft
        guard !value.isEmpty else { return }
        addExistingTag(value)
        draft = ""
        fieldFocused = true
    }

    private func addExistingTag(_ value: String) {
        guard !note.tagNames.contains(where: { $0.caseInsensitiveCompare(value) == .orderedSame }) else {
            return
        }
        app.updateTags(note, tags: note.tagNames + [value])
        CNHaptics.selection()
    }

    private func removeTag(_ tag: String) {
        app.updateTags(note, tags: note.tagNames.filter { $0 != tag })
        CNHaptics.selection()
    }
}
