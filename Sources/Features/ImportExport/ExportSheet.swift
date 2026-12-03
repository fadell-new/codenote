import SwiftUI

struct ExportSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let item: ShareItem

    @State private var fileSize: String = ""

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(title: item.title, close: { dismiss() })

            VStack(spacing: 18) {
                Image(systemName: item.symbol)
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(CNColor.accent)
                    .frame(width: 68, height: 68)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(CNColor.accentSoft)
                    )

                VStack(spacing: 5) {
                    Text(item.subtitle)
                        .font(CNFont.text(14, weight: .medium))
                        .foregroundStyle(CNColor.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    if !fileSize.isEmpty {
                        Text(fileSize)
                            .font(CNFont.text(11.5))
                            .foregroundStyle(CNColor.tertiaryText)
                    }
                }

                ShareLink(item: item.url) {
                    HStack(spacing: 7) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Save or Share")
                            .font(CNFont.text(14, weight: .semibold))
                    }
                    .foregroundStyle(CNColor.onAccent)
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(CNColor.accent)
                    )
                }

                Text("Saving to Files keeps the export after Codenote closes.")
                    .font(CNFont.text(10.5))
                    .foregroundStyle(CNColor.tertiaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)

            Spacer(minLength: 0)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(380)])
        .presentationDragIndicator(.visible)
        .onAppear {
            let size = app.storage.fileSize(at: item.url)
            fileSize = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
        }
    }
}

struct RestorePromptView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            CNSheetHeader(
                title: "Restore Backup",
                subtitle: "This backup has been verified.",
                close: { cancel() }
            )

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "archivebox")
                        .font(.system(size: 20, weight: .light))
                        .foregroundStyle(CNColor.accent)
                        .frame(width: 48, height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(CNColor.accentSoft)
                        )

                    Text(app.restoreSummary)
                        .font(CNFont.text(13))
                        .foregroundStyle(CNColor.secondaryText)
                        .lineSpacing(3)
                }

                VStack(alignment: .leading, spacing: 7) {
                    bullet("Existing notes are kept.")
                    bullet("Notes already in this library are skipped.")
                    bullet("Restored notes stay on this iPad.")
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            HStack {
                Spacer()
                Button("Cancel") { cancel() }
                    .buttonStyle(CNSecondaryButtonStyle(compact: true))
                Button {
                    app.applyPendingRestore()
                } label: {
                    Text("Restore")
                }
                .buttonStyle(CNPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 22)
        }
        .background(CNColor.canvas)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .onDisappear {
            if app.pendingRestore != nil && !app.isBusy {
                app.cancelPendingRestore()
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(CNColor.accent)
                .frame(width: 14, height: 14)
                .background(Circle().fill(CNColor.accentSoft))
            Text(text)
                .font(CNFont.text(12))
                .foregroundStyle(CNColor.secondaryText)
        }
    }

    private func cancel() {
        app.cancelPendingRestore()
        dismiss()
    }
}
