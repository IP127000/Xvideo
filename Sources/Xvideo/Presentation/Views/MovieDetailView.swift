import SwiftUI

struct MovieDetailView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @EnvironmentObject private var downloads: DownloadManager
    @EnvironmentObject private var favorites: FavoritesStore
    @EnvironmentObject private var watchProgress: WatchProgressStore

    @Binding var selectedPlaybackSourceID: PlaybackSource.ID?
    @Binding var selectedEpisode: Episode?
    let dismissToBrowser: () -> Void

    private var movie: VodItem? {
        library.detailMovie ?? library.selectedMovie
    }

    private var playbackSources: [PlaybackSource] {
        guard let movie else { return [] }
        return SourceParser.parsePlaybackSources(from: movie)
    }

    private var downloadEpisodes: [Episode] {
        guard let movie else { return [] }
        return SourceParser.parseDownloads(from: movie)
    }

    private var selectedSource: PlaybackSource? {
        playbackSources.first { $0.id == selectedPlaybackSourceID } ?? playbackSources.first
    }

    private var previousEpisode: Episode? {
        guard let selectedEpisode,
              let episodes = selectedSource?.episodes,
              let currentIndex = episodes.firstIndex(where: { $0.id == selectedEpisode.id }),
              currentIndex > episodes.startIndex else {
            return nil
        }

        return episodes[episodes.index(before: currentIndex)]
    }

    private var nextEpisode: Episode? {
        guard let selectedEpisode,
              let episodes = selectedSource?.episodes,
              let currentIndex = episodes.firstIndex(where: { $0.id == selectedEpisode.id }),
              episodes.indices.contains(currentIndex + 1) else {
            return nil
        }

        return episodes[currentIndex + 1]
    }

    var body: some View {
        Group {
            if let movie {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        PlayerPageHeader(
                            movie: movie,
                            selectedEpisode: selectedEpisode,
                            dismissToBrowser: dismissToBrowser
                        )

                        PlayerPanel(
                            movie: movie,
                            source: library.activeVideoSource,
                            episode: selectedEpisode,
                            playbackSource: selectedSource,
                            playlistEpisodes: selectedSource?.episodes ?? [],
                            previousEpisode: previousEpisode,
                            nextEpisode: nextEpisode,
                            resumeProgress: watchProgress.progress(for: movie, sourceID: library.activeVideoSourceID),
                            playPreviousEpisode: playPreviousEpisode,
                            playNextEpisode: playNextEpisode,
                            didAdvanceToEpisode: { selectedEpisode = $0 },
                            didUpdateWatchProgress: recordWatchProgress
                        )
                        .frame(minHeight: 440, idealHeight: 520)

                        DetailHeroSection(
                            movie: movie,
                            isLoadingDetail: library.isLoadingDetail,
                            isFavorite: favorites.isFavorite(movie, sourceID: library.activeVideoSourceID),
                            watchProgress: watchProgress.progress(for: movie, sourceID: library.activeVideoSourceID)
                        ) {
                            favorites.toggle(movie, source: library.activeVideoSource)
                        }

                        if !playbackSources.isEmpty {
                            playbackSection
                        }

                        if !downloadEpisodes.isEmpty {
                            downloadSection(movie)
                        }
                    }
                    .padding(28)
                }
                .background(detailBackdrop(for: movie))
            } else {
                EmptyDetailState()
            }
        }
    }

    private var playbackSection: some View {
        DetailSection(title: "播放列表", systemImage: "play.rectangle.on.rectangle") {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selectedEpisode?.title ?? "选择剧集")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(CinemaTheme.textPrimary)
                    Text(selectedSource?.name ?? "暂无播放源")
                        .font(.caption)
                        .foregroundStyle(CinemaTheme.textSecondary)
                }

                Spacer()

                if let previousEpisode {
                    Button {
                        playPreviousEpisode()
                    } label: {
                        Label("上一集", systemImage: "backward.end.fill")
                    }
                    .buttonStyle(LuxurySecondaryButtonStyle(compact: true))
                    .help("播放上一集：\(previousEpisode.title)")
                }

                if let nextEpisode {
                    Button {
                        playNextEpisode()
                    } label: {
                        Label("下一集", systemImage: "forward.end.fill")
                    }
                    .buttonStyle(LuxuryPrimaryButtonStyle(compact: true))
                    .help("播放下一集：\(nextEpisode.title)")
                }

                Picker("播放源", selection: Binding(
                    get: { selectedSource?.id },
                    set: { selectPlaybackSource(id: $0) }
                )) {
                    ForEach(playbackSources) { source in
                        Text(source.name).tag(source.id as PlaybackSource.ID?)
                    }
                }
                .labelsHidden()
                .frame(width: 168)
            }

            EpisodeGrid(
                episodes: selectedSource?.episodes ?? [],
                selectedEpisode: selectedEpisode,
                symbol: "play.circle"
            ) { episode in
                selectedEpisode = episode
            }
        }
    }

    private func downloadSection(_ movie: VodItem) -> some View {
        DetailSection(title: "下载", systemImage: "arrow.down.circle") {
            EpisodeGrid(episodes: downloadEpisodes, selectedEpisode: nil, symbol: "arrow.down.circle") { episode in
                downloads.download(episode, movieName: movie.vodName)
            }
        }
    }

    private func detailBackdrop(for movie: VodItem) -> some View {
        ZStack(alignment: .top) {
            LuxuryBackdrop()

            MovieArtworkBackdrop(url: movie.posterURL)
                .frame(height: 620)
                .opacity(0.1)
                .mask(
                    LinearGradient(
                        colors: [.white, .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .allowsHitTesting(false)
    }

    private func playPreviousEpisode() {
        guard let previousEpisode else { return }
        selectedEpisode = previousEpisode
    }

    private func playNextEpisode() {
        guard let nextEpisode else { return }
        selectedEpisode = nextEpisode
    }

    private func selectPlaybackSource(id: PlaybackSource.ID?) {
        selectedPlaybackSourceID = id
        selectedEpisode = playbackSources
            .first { $0.id == id }?
            .episodes
            .first
    }

    private func recordWatchProgress(
        episode: Episode,
        positionSeconds: Double,
        durationSeconds: Double?
    ) {
        guard let movie else { return }
        watchProgress.record(
            item: movie,
            source: library.activeVideoSource,
            playbackSource: selectedSource,
            episode: episode,
            positionSeconds: positionSeconds,
            durationSeconds: durationSeconds
        )
    }
}

private struct PlayerPageHeader: View {
    let movie: VodItem
    let selectedEpisode: Episode?
    let dismissToBrowser: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Button(action: dismissToBrowser) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .contentShape(Rectangle())
            }
            .buttonStyle(LuxuryIconButtonStyle())
            .help("返回浏览")

            VStack(alignment: .leading, spacing: 5) {
                LuxuryEyebrow(text: "Now Presenting")

                Text(movie.vodName)
                    .font(.system(size: 30, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
                    .lineLimit(1)
                    .textSelection(.enabled)

                Text(selectedEpisode.map { "正在播放：\($0.title)" } ?? "选择一集开始播放")
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 8) {
                Badge(text: movie.vodRemarks ?? "待播放", color: CinemaTheme.accentHot)
                Badge(text: "评分 \(movie.scoreText)", color: CinemaTheme.gold)
            }
        }
    }
}

private struct DetailHeroSection: View {
    let movie: VodItem
    let isLoadingDetail: Bool
    let isFavorite: Bool
    let watchProgress: WatchProgressItem?
    let toggleFavorite: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            ZStack(alignment: .bottom) {
                PosterView(url: movie.posterURL, width: 184, height: 262)

                LinearGradient(
                    colors: [.clear, .black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                LuxuryEyebrow(text: "Xvideo Selection")
                    .padding(.bottom, 14)
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(movie.vodName)
                            .font(.system(size: 35, weight: .bold, design: .serif))
                            .foregroundStyle(CinemaTheme.textPrimary)
                            .lineLimit(2)
                            .textSelection(.enabled)

                        HStack(spacing: 8) {
                            Badge(text: movie.vodRemarks ?? "待更新", color: CinemaTheme.accentHot)
                            Badge(text: "评分 \(movie.scoreText)", color: CinemaTheme.gold)
                            if let typeName = movie.typeName?.nilIfBlank {
                                Badge(text: typeName, color: CinemaTheme.blue)
                            }
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 10) {
                        if isFavorite {
                            Button {
                                toggleFavorite()
                            } label: {
                                Label("已收藏", systemImage: "heart.fill")
                            }
                            .buttonStyle(LuxurySecondaryButtonStyle(compact: true))
                        } else {
                            Button {
                                toggleFavorite()
                            } label: {
                                Label("加入收藏", systemImage: "heart")
                            }
                            .buttonStyle(LuxuryPrimaryButtonStyle(compact: true))
                        }

                        if isLoadingDetail {
                            ProgressView()
                                .controlSize(.small)
                                .tint(CinemaTheme.accentHot)
                        }
                    }
                    .help(isFavorite ? "取消收藏" : "加入收藏")
                }

                MetadataLine(movie: movie)

                if let watchProgress {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.caption.weight(.bold))
                        Text("上次看到 \(watchProgress.positionLabel)")
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(CinemaTheme.accentHot)
                    .padding(.horizontal, 11)
                    .frame(height: 32)
                    .background(CinemaTheme.accent.opacity(0.11), in: Capsule())
                    .overlay { Capsule().stroke(CinemaTheme.goldLine, lineWidth: 0.7) }
                }

                Text(movie.summary)
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(CinemaTheme.textSecondary)
                    .lineSpacing(6)
                    .textSelection(.enabled)
                    .lineLimit(8)
            }
        }
        .padding(20)
        .luxuryPanel(cornerRadius: 22, highlighted: isFavorite)
    }
}

private struct MetadataLine: View {
    let movie: VodItem

    var body: some View {
        Text(parts.joined(separator: "  ·  "))
            .font(.callout)
            .foregroundStyle(CinemaTheme.textSecondary)
            .lineLimit(3)
            .textSelection(.enabled)
    }

    private var parts: [String] {
        [
            movie.vodYear,
            movie.vodArea,
            movie.vodLang,
            movie.vodClass,
            movie.vodDirector.map { "导演：\($0)" },
            movie.vodActor.map { "主演：\($0)" }
        ].compactMap { $0?.nilIfBlank }
    }
}

private struct DetailSection<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(CinemaTheme.accent.opacity(0.11))
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(CinemaTheme.accentHot)
                }
                .frame(width: 32, height: 32)

                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
            }
            content
        }
        .padding(18)
        .luxuryPanel()
    }
}

private struct EpisodeGrid: View {
    let episodes: [Episode]
    let selectedEpisode: Episode?
    var symbol: String
    let action: (Episode) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 104, maximum: 148), spacing: 10)
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(episodes) { episode in
                let isSelected = selectedEpisode?.id == episode.id

                Button {
                    action(episode)
                } label: {
                    Label(episode.title, systemImage: symbol)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(isSelected ? Color.black.opacity(0.78) : CinemaTheme.textPrimary)
                .background(
                    isSelected ? AnyShapeStyle(CinemaTheme.goldGradient) : AnyShapeStyle(CinemaTheme.elevatedBackground),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(isSelected ? Color.white.opacity(0.2) : CinemaTheme.separator, lineWidth: 0.8)
                }
            }
        }
    }
}

private struct EmptyDetailState: View {
    var body: some View {
        ZStack {
            LuxuryBackdrop()
            LuxuryEmptyState(
                title: "等待开场",
                subtitle: "选择一部影片后，这里会呈现详情、剧集与播放器。",
                systemImage: "film.stack"
            )
        }
    }
}
