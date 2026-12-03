import SwiftUI

struct NewNotebookSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = "Untitled Notebook"
    @State private var template: PaperTemplate = .ruled
    @State private var coverHex = CoverPalette.defaultCover.hex
    @State private var didLoadDefaults = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(
                title: "New Notebook",
                subtitle: "Choose a cover and the first page.",
                close: { close() }
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 22) {
                        NotebookCoverSample(
                            title: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled Notebook" : name,
                            coverHex: coverHex
                        )
                        .frame(width: 126, height: 174)

                        VStack(alignment: .leading, spacing: 16) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text("Name")
                                    .font(CNFont.text(11, weight: .semibold))
                                    .foregroundStyle(CNColor.secondaryText)
                                TextField("Notebook name", text: $name)
                                    .font(CNFont.text(16))
                                    .textFieldStyle(.plain)
                                    .focused($nameFocused)
                                    .submitLabel(.done)
                                    .padding(.horizontal, 13)
                                    .frame(height: 42)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(CNColor.field)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .stroke(nameFocused ? CNColor.accent : CNColor.border, lineWidth: 1)
                                            )
                                    )
                            }

                            VStack(alignment: .leading, spacing: 9) {
                                Text("Cover")
                                    .font(CNFont.text(11, weight: .semibold))
                                    .foregroundStyle(CNColor.secondaryText)

                                FlowLayout(spacing: 10) {
                                    ForEach(CoverPalette.covers) { colour in
                                        Button {
                                            coverHex = colour.hex
                                            CNHaptics.selection()
                                        } label: {
                                            Circle()
                                                .fill(Color(hexString: colour.hex))
                                                .frame(width: 27, height: 27)
                                                .overlay(
                                                    Circle()
                                                        .stroke(coverHex == colour.hex ? CNColor.accent : Color.clear, lineWidth: 1.6)
                                                        .padding(2)
                                                )
                                                .overlay {
                                                    if coverHex == colour.hex {
                                                        Image(systemName: "checkmark")
                                                            .font(.system(size: 9, weight: .bold))
                                                            .foregroundStyle(Color.contrastingText(forHex: colour.hex))
                                                    }
                                                }
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(colour.name)
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("First Page")
                                .font(CNFont.text(11, weight: .semibold))
                                .foregroundStyle(CNColor.secondaryText)
                            Spacer()
                            Text(template.subtitle)
                                .font(CNFont.text(10.5))
                                .foregroundStyle(CNColor.tertiaryText)
                        }

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                            spacing: 8
                        ) {
                            ForEach(PaperTemplate.allCases) { option in
                                Button {
                                    template = option
                                    CNHaptics.selection()
                                } label: {
                                    PaperTemplateSwatch(
                                        template: option,
                                        selected: template == option,
                                        previewHeight: 62
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }

            HStack {
                Text("You can add more pages later.")
                    .font(CNFont.text(10.5))
                    .foregroundStyle(CNColor.tertiaryText)
                Spacer()
                Button("Cancel") { close() }
                    .buttonStyle(CNSecondaryButtonStyle(compact: true))
                Button {
                    create()
                } label: {
                    Text("Create Notebook")
                }
                .buttonStyle(CNPrimaryButtonStyle(compact: true))
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
            .padding(.top, 10)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(600)])
        .presentationDragIndicator(.visible)
        .onAppear {
            guard !didLoadDefaults else { return }
            didLoadDefaults = true
            template = app.defaultTemplate
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                nameFocused = true
            }
        }
    }

    private func create() {
        app.createNotebook(name: name, template: template, coverHex: coverHex)
        dismiss()
    }

    private func close() {
        app.showNewNotebook = false
        dismiss()
    }
}

private struct NotebookCoverSample: View {
    let title: String
    let coverHex: String

    private var color: Color {
        Color(hexString: coverHex, fallback: CNColor.accent)
    }

    private var label: Color {
        Color.contrastingText(forHex: coverHex)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                color

                Rectangle()
                    .fill(Color.black.opacity(0.13))
                    .frame(width: 7)

                RoundedRectangle(cornerRadius: 5)
                    .stroke(label.opacity(0.24), lineWidth: 0.8)
                    .padding(12)

                VStack(alignment: .leading, spacing: 0) {
                    Text("CODENOTE")
                        .font(CNFont.text(6, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(label.opacity(0.6))
                    Spacer()
                    Text(title)
                        .font(CNFont.display(15, weight: .semibold))
                        .foregroundStyle(label.opacity(0.96))
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                    Spacer()
                    Text("1 PAGE")
                        .font(CNFont.text(6, weight: .medium))
                        .tracking(0.8)
                        .foregroundStyle(label.opacity(0.55))
                }
                .padding(.leading, 22)
                .padding(.trailing, 14)
                .padding(.vertical, 20)

                label.opacity(0.8)
                    .frame(width: 5, height: 32)
                    .offset(x: geo.size.width - 19, y: 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .cnCardShadow(strength: 0.8)
        }
    }
}
