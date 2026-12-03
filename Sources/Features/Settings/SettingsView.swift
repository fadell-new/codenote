import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var storageText = "Calculating…"
    @State private var showRestoreImporter = false
    @State private var showEmptyTrashConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    appearanceSection
                    writingSection
                    dataSection
                    aboutSection

                    Text("Designed for iPad · Offline by design")
                        .font(CNFont.text(10.5))
                        .foregroundStyle(CNColor.tertiaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 4)
                        .padding(.bottom, 30)
                }
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .background(CNColor.canvas)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .fileImporter(
            isPresented: $showRestoreImporter,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                app.importBackup(from: url)
            case .failure(let error):
                app.present(error, title: "Could not open backup")
            }
        }
        .confirmationDialog(
            "Empty Recently Deleted?",
            isPresented: $showEmptyTrashConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete All Permanently", role: .destructive) {
                app.emptyTrash()
                updateStorageText()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
        .task {
            await refreshStorage()
        }
        .onChange(of: app.isBusy) { _, busy in
            if !busy {
                Task { await refreshStorage() }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                CNIconButton(symbol: "chevron.left", size: 14, help: "Back") {
                    dismiss()
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("PREFERENCES")
                        .font(CNFont.text(9, weight: .semibold))
                        .tracking(1.3)
                        .foregroundStyle(CNColor.tertiaryText)
                    Text("Settings")
                        .font(CNFont.display(24, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                }

                Spacer()

                CodenoteMark(size: 30)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            CNDivider()
        }
        .background(CNColor.canvas)
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "Appearance")

            HStack(spacing: 10) {
                ForEach(AppAppearance.allCases) { option in
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            app.appearance = option
                        }
                        CNHaptics.selection()
                    } label: {
                        VStack(spacing: 8) {
                            AppearanceSwatch(option: option)
                                .frame(height: 74)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(
                                            app.appearance == option ? CNColor.accent : CNColor.border,
                                            lineWidth: app.appearance == option ? 1.8 : 1
                                        )
                                )
                                .overlay(alignment: .topTrailing) {
                                    if app.appearance == option {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(CNColor.onAccent)
                                            .frame(width: 16, height: 16)
                                            .background(Circle().fill(CNColor.accent))
                                            .padding(6)
                                    }
                                }

                            Text(option.title)
                                .font(CNFont.text(11.5, weight: app.appearance == option ? .semibold : .medium))
                                .foregroundStyle(app.appearance == option ? CNColor.accent : CNColor.secondaryText)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(app.appearance == option ? CNColor.accentWash : CNColor.surface)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var writingSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "Writing")

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SettingsIcon(symbol: "pencil.tip", tint: CNColor.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apple Pencil Only")
                            .font(CNFont.text(13.5, weight: .medium))
                            .foregroundStyle(CNColor.ink)
                        Text("Only Apple Pencil input creates ink; finger touches are ignored on the canvas.")
                            .font(CNFont.text(10.5))
                            .foregroundStyle(CNColor.tertiaryText)
                    }
                    Spacer()
                    Toggle("", isOn: $app.pencilOnly)
                        .labelsHidden()
                        .tint(CNColor.accent)
                }
                .padding(14)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIcon(symbol: "doc.plaintext", tint: CNColor.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Default Paper")
                            .font(CNFont.text(13.5, weight: .medium))
                            .foregroundStyle(CNColor.ink)
                        Text("Used when you create a new notebook or page.")
                            .font(CNFont.text(10.5))
                            .foregroundStyle(CNColor.tertiaryText)
                    }
                    Spacer()
                    Menu {
                        ForEach(PaperTemplate.allCases) { template in
                            Button {
                                app.defaultTemplate = template
                            } label: {
                                Label(
                                    template.title,
                                    systemImage: app.defaultTemplate == template ? "checkmark" : template.symbol
                                )
                            }
                        }
                    } label: {
                        HStack(spacing: 7) {
                            PaperBackground(template: app.defaultTemplate)
                                .frame(width: 22, height: 31)
                                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .stroke(CNColor.border, lineWidth: 0.8)
                                )
                            Text(app.defaultTemplate.title)
                                .font(CNFont.text(12, weight: .medium))
                                .foregroundStyle(CNColor.secondaryText)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8, weight: .medium))
                                .foregroundStyle(CNColor.tertiaryText)
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(CNColor.surfaceSunken)
                        )
                    }
                    .menuOrder(.fixed)
                }
                .padding(14)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIcon(symbol: "checkmark.seal", tint: CNColor.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Autosave")
                            .font(CNFont.text(13.5, weight: .medium))
                            .foregroundStyle(CNColor.ink)
                        Text("Changes are written continuously to this iPad.")
                            .font(CNFont.text(10.5))
                            .foregroundStyle(CNColor.tertiaryText)
                    }
                    Spacer()
                    Text("On")
                        .font(CNFont.text(11, weight: .semibold))
                        .foregroundStyle(CNColor.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(CNColor.accentSoft))
                }
                .padding(14)
            }
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
            )
        }
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "Data")

            VStack(spacing: 0) {
                Button {
                    app.createBackup()
                } label: {
                    settingsRow(
                        symbol: "archivebox",
                        title: "Back Up Library",
                        subtitle: "Export every note and notebook as a .zip file."
                    )
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    showRestoreImporter = true
                } label: {
                    settingsRow(
                        symbol: "arrow.down.doc",
                        title: "Restore from Backup",
                        subtitle: "Add notes from a Codenote backup. Existing notes are kept."
                    )
                }
                .buttonStyle(.plain)

                rowDivider

                HStack(spacing: 12) {
                    SettingsIcon(symbol: "internaldrive", tint: CNColor.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Storage Used")
                            .font(CNFont.text(13.5, weight: .medium))
                            .foregroundStyle(CNColor.ink)
                        Text("Notes, drawings, PDFs and previews.")
                            .font(CNFont.text(10.5))
                            .foregroundStyle(CNColor.tertiaryText)
                    }
                    Spacer()
                    Text(storageText)
                        .font(CNFont.mono(11))
                        .foregroundStyle(CNColor.secondaryText)
                }
                .padding(14)

                rowDivider

                Button {
                    showEmptyTrashConfirm = true
                } label: {
                    HStack(spacing: 12) {
                        SettingsIcon(symbol: "trash", tint: CNColor.danger)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Empty Recently Deleted")
                                .font(CNFont.text(13.5, weight: .medium))
                                .foregroundStyle(CNColor.danger)
                            Text("Recently Deleted is cleared automatically after 30 days.")
                                .font(CNFont.text(10.5))
                                .foregroundStyle(CNColor.tertiaryText)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
            )
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionLabel(title: "About")

            HStack(alignment: .top, spacing: 15) {
                CodenoteMark(size: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Codenote")
                        .font(CNFont.display(20, weight: .semibold))
                        .foregroundStyle(CNColor.ink)
                    Text("Version \(app.appVersion) (\(app.buildVersion))")
                        .font(CNFont.mono(10.5))
                        .foregroundStyle(CNColor.tertiaryText)
                    Text("A native iPad notebook for handwriting, writing and PDF markup. No account, no subscription, and no mandatory internet.")
                        .font(CNFont.text(11.5))
                        .foregroundStyle(CNColor.secondaryText)
                        .lineSpacing(2)
                        .padding(.top, 3)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(CNColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(CNColor.border, lineWidth: 1)
                    )
            )
        }
    }

    private var rowDivider: some View {
        CNDivider()
            .padding(.leading, 58)
    }

    private func settingsRow(symbol: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            SettingsIcon(symbol: symbol, tint: CNColor.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(CNFont.text(13.5, weight: .medium))
                    .foregroundStyle(CNColor.ink)
                Text(subtitle)
                    .font(CNFont.text(10.5))
                    .foregroundStyle(CNColor.tertiaryText)
                    .lineLimit(2)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(CNColor.tertiaryText.opacity(0.6))
        }
        .padding(14)
        .contentShape(Rectangle())
    }

    @MainActor
    private func refreshStorage() async {
        let bytes = await app.storageSize()
        storageText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func updateStorageText() {
        Task { await refreshStorage() }
    }
}

private struct SettingsIcon: View {
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tint.opacity(0.09))
            )
    }
}

private struct AppearanceSwatch: View {
    let option: AppAppearance

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch option {
                case .light:
                    lightSide
                case .dark:
                    darkSide
                case .system:
                    HStack(spacing: 0) {
                        lightSide
                        darkSide
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(option == .dark ? Color.white.opacity(0.55) : Color(hex: 0x3A3833).opacity(0.55))
                        .frame(width: geo.size.width * 0.34, height: 2)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(option == .dark ? Color.white.opacity(0.26) : Color(hex: 0x3A3833).opacity(0.24))
                        .frame(width: geo.size.width * 0.52, height: 2)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(option == .dark ? Color.white.opacity(0.26) : Color(hex: 0x3A3833).opacity(0.24))
                        .frame(width: geo.size.width * 0.42, height: 2)
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var lightSide: some View {
        Color(hex: 0xF4F0E7)
            .overlay(alignment: .topLeading) {
                Circle()
                    .fill(Color(hex: 0x3A5C4E))
                    .frame(width: 5, height: 5)
                    .padding(8)
            }
    }

    private var darkSide: some View {
        Color(hex: 0x151613)
            .overlay(alignment: .topLeading) {
                Circle()
                    .fill(Color(hex: 0x8AAE9A))
                    .frame(width: 5, height: 5)
                    .padding(8)
            }
    }
}
