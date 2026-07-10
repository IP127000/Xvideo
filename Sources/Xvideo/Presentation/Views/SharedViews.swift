import AppKit
import SwiftUI

private struct ArtworkSource: View {
    @EnvironmentObject private var library: LibraryViewModel

    let url: URL?

    var body: some View {
        Group {
            if let localURL = library.cachedPosterFileURL(for: url),
               let image = NSImage(contentsOf: localURL) {
                Image(nsImage: image)
                    .resizable()
            } else if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable()
                    default:
                        artworkPlaceholder
                    }
                }
            } else {
                artworkPlaceholder
            }
        }
    }

    private var artworkPlaceholder: some View {
        ZStack {
            LinearGradient(
                colors: [CinemaTheme.softBackground, CinemaTheme.panelBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 9) {
                Image(systemName: "sparkles.rectangle.stack")
                    .font(.system(size: 27, weight: .light))
                Text("XVIDEO")
                    .font(.system(size: 9, weight: .bold, design: .serif))
                    .tracking(2.2)
            }
            .foregroundStyle(CinemaTheme.textTertiary)
        }
    }
}

struct PosterView: View {
    let url: URL?
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ArtworkSource(url: url)
            .scaledToFill()
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(CinemaTheme.panelBorder, lineWidth: 0.9)
            }
            .shadow(color: .black.opacity(0.38), radius: 18, x: 0, y: 12)
    }
}

struct MovieArtworkBackdrop: View {
    let url: URL?

    var body: some View {
        GeometryReader { proxy in
            ArtworkSource(url: url)
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .blur(radius: 16)
                .scaleEffect(1.08)
                .clipped()
        }
        .clipped()
    }
}

struct Badge: View {
    let text: String
    var color: Color = CinemaTheme.accent

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .frame(height: 25)
            .background(Color.black.opacity(0.34), in: Capsule())
            .overlay {
                Capsule()
                    .stroke(color.opacity(0.42), lineWidth: 0.8)
            }
            .foregroundStyle(color)
    }
}

struct MoreFilterLabel: View {
    var body: some View {
        Label("筛选", systemImage: "slider.horizontal.3")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
    }
}

struct LuxuryEmptyState: View {
    let title: String
    let subtitle: String
    var systemImage = "sparkles.rectangle.stack"
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(CinemaTheme.goldGradient.opacity(0.13))
                    .frame(width: 76, height: 76)
                Circle()
                    .stroke(CinemaTheme.goldLine, lineWidth: 1)
                    .frame(width: 76, height: 76)
                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(CinemaTheme.accentHot)
            }

            VStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(LuxuryPrimaryButtonStyle(compact: true))
            }
        }
        .padding(34)
    }
}

struct DownloadShelfView: View {
    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        if !downloads.tasks.isEmpty {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(CinemaTheme.goldGradient)
                        Image(systemName: "arrow.down")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color.black.opacity(0.72))
                    }
                    .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("下载队列")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(CinemaTheme.textPrimary)
                        Text("本地媒体传输")
                            .font(.caption2)
                            .foregroundStyle(CinemaTheme.textTertiary)
                    }

                    Spacer()

                    Text("\(downloads.tasks.count)")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(CinemaTheme.accentHot)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background(CinemaTheme.accent.opacity(0.12), in: Capsule())
                }

                ForEach(downloads.tasks.prefix(3)) { task in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 10) {
                            Text(task.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(CinemaTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            if task.status == .finished {
                                Button("显示") {
                                    downloads.reveal(task)
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(CinemaTheme.accentHot)
                            }
                        }

                        ProgressView(value: task.progress)
                            .tint(CinemaTheme.gold)

                        Text(task.status.label)
                            .font(.caption2)
                            .foregroundStyle(CinemaTheme.textSecondary)
                            .lineLimit(2)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(16)
            .frame(width: 350)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous)
                    .stroke(CinemaTheme.panelBorder, lineWidth: 0.9)
            }
            .shadow(color: .black.opacity(0.46), radius: 30, y: 18)
        }
    }
}
