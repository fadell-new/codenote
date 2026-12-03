import SwiftUI
import UIKit

enum PDFPageThumbnailCache {
    static let images = NSCache<NSString, UIImage>()

    static func key(noteID: UUID, index: Int) -> NSString {
        "\(noteID.uuidString)-\(index)" as NSString
    }
}

struct PDFPageRailView: View {
    @EnvironmentObject private var app: AppModel

    let noteID: UUID
    let pageCount: Int
    let currentIndex: Int
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Pages")
                    .font(CNFont.text(11, weight: .semibold))
                    .foregroundStyle(CNColor.secondaryText)
                Spacer()
                Text("\(pageCount)")
                    .font(CNFont.mono(9))
                    .foregroundStyle(CNColor.tertiaryText)
            }
            .padding(.horizontal, 12)
            .padding(.top, 11)
            .padding(.bottom, 8)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(0..<max(0, pageCount), id: \.self) { index in
                            pageItem(index)
                                .id(index)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
                .onAppear {
                    proxy.scrollTo(currentIndex, anchor: .center)
                }
                .onChange(of: currentIndex) { _, newValue in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(newValue, anchor: .center)
                    }
                }
            }
        }
        .frame(width: 144)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(CNColor.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(CNColor.border, lineWidth: 1)
                )
        )
        .padding(.vertical, 12)
        .padding(.trailing, 16)
    }

    private func pageItem(_ index: Int) -> some View {
        let selected = currentIndex == index
        return Button {
            CNHaptics.selection()
            onSelect(index)
        } label: {
            VStack(spacing: 5) {
                PDFPageThumbnailView(noteID: noteID, index: index)
                    .frame(width: 92, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(selected ? CNColor.accent : CNColor.border, lineWidth: selected ? 1.8 : 0.8)
                    )
                    .shadow(color: Color.black.opacity(selected ? 0.14 : 0.06), radius: 4, y: 2)

                Text("\(index + 1)")
                    .font(CNFont.mono(9, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? CNColor.accent : CNColor.tertiaryText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct PDFPageThumbnailView: View {
    @EnvironmentObject private var app: AppModel
    let noteID: UUID
    let index: Int

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white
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
        .clipped()
        .task {
            await load()
        }
    }

    private func load() async {
        let cacheKey = PDFPageThumbnailCache.key(noteID: noteID, index: index)
        if let cached = PDFPageThumbnailCache.images.object(forKey: cacheKey) {
            image = cached
            return
        }

        let service = app.pdf
        let noteID = self.noteID
        let index = self.index
        let rendered = await Task.detached(priority: .utility) {
            service.renderThumbnail(
                noteID: noteID,
                index: index,
                size: CGSize(width: 92, height: 120),
                scale: 2
            )
        }.value

        if let rendered {
            PDFPageThumbnailCache.images.setObject(rendered, forKey: cacheKey)
        }
        image = rendered
    }
}
