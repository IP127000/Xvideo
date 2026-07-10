import SwiftUI

struct MediaBrowserView: View {
    @Binding var searchDraft: String
    @Binding var selectedSection: LibrarySection
    let openMovie: (VodItem) -> Void
    let openFavorite: (FavoriteMovie) -> Void
    let openProgress: (WatchProgressItem) -> Void
    let playFavorite: (FavoriteMovie) -> Void
    let playProgress: (WatchProgressItem) -> Void
    let playMovie: (VodItem) -> Void

    var body: some View {
        Group {
            switch selectedSection {
            case .favorites:
                FavoritesBrowserView(openFavorite: openFavorite, playFavorite: playFavorite)
            case .continueWatching:
                ContinueWatchingBrowserView(openProgress: openProgress, playProgress: playProgress)
            case .home, .category:
                MovieListBrowserView(
                    searchDraft: $searchDraft,
                    openMovie: openMovie,
                    openProgress: openProgress,
                    playMovie: playMovie
                )
            }
        }
        .background(LuxuryBackdrop())
    }
}

private struct MovieListBrowserView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @EnvironmentObject private var favorites: FavoritesStore
    @EnvironmentObject private var watchProgress: WatchProgressStore
    @Binding var searchDraft: String
    let openMovie: (VodItem) -> Void
    let openProgress: (WatchProgressItem) -> Void
    let playMovie: (VodItem) -> Void

    @State private var isHoveringHeaderMore = false
    @State private var isFilterPanelManuallyOpened = false
    @State private var featuredBatchIndex = 0
    @State private var cardDetailPreview: MovieCardDetailPreview?
    @State private var lastScrollContentY: CGFloat?
    @State private var headerHeight: CGFloat = 146
    private let featuredMovieLimit = 10

    var body: some View {
        VStack(spacing: 0) {
            browserHeader

            if library.movies.isEmpty && library.isLoadingList {
                LoadingStateView(title: "正在加载片库", subtitle: "优先读取本地缓存，必要时连接数据源")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if library.movies.isEmpty {
                LuxuryEmptyState(
                    title: library.hasActiveVideoSource ? "暂未找到影片" : "开启你的私人影院",
                    subtitle: library.hasActiveVideoSource ? "尝试其他分类或关键词，新的故事也许就在下一页。" : "配置一个视频源后，Xvideo 会为你整理专属片库。",
                    systemImage: library.hasActiveVideoSource ? "film.stack" : "sparkles.tv"
                )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { containerProxy in
                    ZStack(alignment: .topLeading) {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 34) {
                                if library.isShowingSearchResults {
                                    SearchResultsGrid(
                                        movies: library.movies,
                                        paginationAnchor: library.movies.last,
                                        isLoading: library.isLoadingList,
                                        selectedMovieID: library.selectedMovie?.id,
                                        openMovie: openMovie,
                                        showDetailPreview: showCardDetailPreview,
                                        clearDetailPreview: clearCardDetailPreview,
                                        playMovie: playMovieFromCard
                                    )
                                    .padding(.horizontal, 28)
                                    .padding(.top, 26)
                                } else {
                                    if let spotlightMovie {
                                        SpotlightHero(movie: spotlightMovie) {
                                            playMovie(spotlightMovie)
                                        }
                                            .padding(.horizontal, 28)
                                            .padding(.top, 26)
                                    }

                                    if !watchProgress.items.isEmpty {
                                        ContinueWatchingRail(
                                            items: Array(watchProgress.items.prefix(10)),
                                            openProgress: openProgress
                                        )
                                    }

                                    MovieRail(
                                        title: railTitle,
                                        subtitle: "\(railMovies.count) 部正在展示",
                                        movies: railMovies,
                                        selectedMovieID: library.selectedMovie?.id,
                                        canShuffle: featuredCandidates.count > featuredMovieLimit,
                                        shuffleMovies: showNextFeaturedBatch,
                                        openMovie: openMovie,
                                        showDetailPreview: showCardDetailPreview,
                                        playMovie: playMovieFromCard
                                    )

                                    MoviePosterGrid(
                                        movies: gridMovies,
                                        paginationAnchor: library.movies.last,
                                        isLoading: library.isLoadingList,
                                        selectedMovieID: library.selectedMovie?.id,
                                        openMovie: openMovie,
                                        showDetailPreview: showCardDetailPreview,
                                        clearDetailPreview: clearCardDetailPreview,
                                        playMovie: playMovieFromCard
                                    )
                                    .padding(.horizontal, 28)
                                }

                                if library.isLoadingList {
                                    ProgressView()
                                        .controlSize(.small)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                }
                            }
                            .padding(.bottom, 42)
                            .background(alignment: .top) {
                                scrollOffsetReader
                            }
                        }
                        .coordinateSpace(name: "movieBrowserScroll")
                        .onPreferenceChange(MovieBrowserScrollYPreferenceKey.self, perform: handleScrollContentYChange)

                        if let cardDetailPreview {
                            MovieCardDetailPopover(movie: cardDetailPreview.movie)
                                .frame(width: cardDetailWidth)
                                .position(cardDetailPosition(for: cardDetailPreview.frame, in: containerProxy.size))
                                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                                .zIndex(100)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .onChange(of: library.movies.first?.id) { _, _ in
                    featuredBatchIndex = 0
                    cardDetailPreview = nil
                }
                .onChange(of: library.movies.count) { _, _ in
                    clampFeaturedBatchIndex()
                }
                .onChange(of: library.selectedCategory?.id) { _, _ in
                    featuredBatchIndex = 0
                    cardDetailPreview = nil
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if shouldShowFilterPanel {
                FilterSearchPanel(
                    searchDraft: $searchDraft,
                    closePanel: { isFilterPanelManuallyOpened = false }
                )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.top, headerHeight + 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .zIndex(200)
            }
        }
        .background(browserBackdrop)
        .onPreferenceChange(BrowserHeaderHeightPreferenceKey.self) { height in
            if height > 40 {
                headerHeight = height
            }
        }
        .alert("无法加载", isPresented: Binding(
            get: { library.errorMessage != nil },
            set: { if !$0 { library.errorMessage = nil } }
        )) {
            Button("好") { library.errorMessage = nil }
        } message: {
            Text(library.errorMessage ?? "")
        }
    }

    private var browserHeader: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    LuxuryEyebrow(text: "Xvideo Curated Selection")

                    Text(library.currentTitle)
                        .font(.system(size: 34, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(1)

                    Text(headerSubtitle)
                        .font(.callout)
                        .foregroundStyle(CinemaTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                if library.isRefreshingPreviewCache {
                    ProgressView()
                        .controlSize(.small)
                        .help("正在更新本地预览")
                }

                Button {
                    Task { await library.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .contentShape(Rectangle())
                }
                .buttonStyle(LuxuryIconButtonStyle())
                .help("刷新")

                if library.canRequestMoreForCurrentSelection {
                    Button {
                        isFilterPanelManuallyOpened = true
                        Task { await library.openFilterSearch(for: library.selectedCategory) }
                    } label: {
                        MoreFilterLabel()
                    }
                    .buttonStyle(LuxurySecondaryButtonStyle(compact: true))
                    .onHover { isHoveringHeaderMore = $0 }
                    .help("打开筛选搜索")
                    .disabled(library.isLoadingList)
                    .animation(.easeOut(duration: 0.12), value: isHoveringHeaderMore)
                }
            }

            if !library.childCategories.isEmpty {
                ChildCategoryStrip(searchDraft: $searchDraft)
            }

        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 17)
        .background {
            Rectangle()
                .fill(CinemaTheme.headerBackground)
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [.clear, CinemaTheme.goldLine, .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                        .frame(height: 1)
                }
        }
        .overlay {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: BrowserHeaderHeightPreferenceKey.self,
                    value: proxy.size.height
                )
                .allowsHitTesting(false)
            }
        }
    }

    private var spotlightMovie: VodItem? {
        library.selectedMovie ?? library.movies.first
    }

    private var railMovies: [VodItem] {
        guard !featuredCandidates.isEmpty else { return [] }

        let startIndex = min(featuredBatchIndex * featuredMovieLimit, max(featuredCandidates.count - 1, 0))
        let endIndex = min(startIndex + featuredMovieLimit, featuredCandidates.count)
        return Array(featuredCandidates[startIndex..<endIndex])
    }

    private var featuredCandidates: [VodItem] {
        return library.movies.enumerated().sorted { lhs, rhs in
            let lhsFavorite = favorites.isFavorite(lhs.element, sourceID: library.activeVideoSourceID)
            let rhsFavorite = favorites.isFavorite(rhs.element, sourceID: library.activeVideoSourceID)

            if lhsFavorite != rhsFavorite {
                return lhsFavorite && !rhsFavorite
            }

            return lhs.offset < rhs.offset
        }
        .map(\.element)
    }

    private var gridMovies: [VodItem] {
        let featuredIDs = Set(railMovies.map(\.id))
        return library.movies.filter { !featuredIDs.contains($0.id) }
    }

    private var shouldShowFilterPanel: Bool {
        library.isShowingFilterSearch && isFilterPanelManuallyOpened
    }

    private var railTitle: String {
        "精选影片"
    }

    private func showNextFeaturedBatch() {
        guard featuredCandidates.count > featuredMovieLimit else { return }
        let batchCount = Int(ceil(Double(featuredCandidates.count) / Double(featuredMovieLimit)))
        featuredBatchIndex = (featuredBatchIndex + 1) % batchCount
    }

    private func clampFeaturedBatchIndex() {
        let batchCount = max(Int(ceil(Double(featuredCandidates.count) / Double(featuredMovieLimit))), 1)
        if featuredBatchIndex >= batchCount {
            featuredBatchIndex = 0
        }
    }

    private var scrollOffsetReader: some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: MovieBrowserScrollYPreferenceKey.self,
                value: proxy.frame(in: .named("movieBrowserScroll")).minY
            )
        }
    }

    private func handleScrollContentYChange(_ contentY: CGFloat?) {
        guard let contentY else { return }
        defer { lastScrollContentY = contentY }
        guard let lastScrollContentY else { return }

        if abs(contentY - lastScrollContentY) > 1 {
            cardDetailPreview = nil
        }
    }

    private func playMovieFromCard(_ movie: VodItem) {
        playMovie(movie)
    }

    private var cardDetailWidth: CGFloat { 430 }

    private var cardDetailHeight: CGFloat { 340 }

    private func showCardDetailPreview(_ movie: VodItem, frame: CGRect) {
        cardDetailPreview = MovieCardDetailPreview(movie: movie, frame: frame)
    }

    private func clearCardDetailPreview() {
        cardDetailPreview = nil
    }

    private func cardDetailPosition(for frame: CGRect, in size: CGSize) -> CGPoint {
        let margin: CGFloat = 14
        let canOpenRight = frame.maxX + margin + cardDetailWidth <= size.width
        let x: CGFloat
        if canOpenRight {
            x = frame.maxX + margin + cardDetailWidth / 2
        } else {
            x = max(cardDetailWidth / 2 + margin, frame.minX - margin - cardDetailWidth / 2)
        }

        let minY = cardDetailHeight / 2 + margin
        let maxY = max(minY, size.height - cardDetailHeight / 2 - margin)
        let y = min(max(frame.minY + cardDetailHeight / 2, minY), maxY)
        return CGPoint(x: x, y: y)
    }

    private var browserBackdrop: some View {
        LuxuryBackdrop()
    }

    private var headerMoreBackground: Color {
        guard isHoveringHeaderMore, !library.isLoadingList else {
            return CinemaTheme.elevatedBackground
        }
        return CinemaTheme.accent
    }

    private var headerMoreForeground: Color {
        guard isHoveringHeaderMore, !library.isLoadingList else {
            return CinemaTheme.textPrimary
        }
        return .white
    }

    private var headerMoreBorder: Color {
        guard isHoveringHeaderMore, !library.isLoadingList else {
            return CinemaTheme.separator
        }
        return CinemaTheme.accent.opacity(0.55)
    }

    private var headerSubtitle: String {
        if library.isShowingSearchResults {
            return "\(library.total.formatted()) 条匹配结果"
        }
        if shouldShowFilterPanel {
            return filterSummary
        }
        if library.isShowingPreview {
            return "沉浸式浏览 · 单击影片查看详情，双击直接播放"
        }
        return "\(library.total.formatted()) 条结果"
    }

    private var filterSummary: String {
        let parts = [
            library.filterCategory?.typeName,
            library.filterYear.nilIfBlank,
            library.filterArea.nilIfBlank
        ].compactMap { $0 }
        return parts.isEmpty ? "筛选搜索" : parts.joined(separator: " · ")
    }
}

private struct SearchField: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Binding var searchDraft: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(isFocused ? CinemaTheme.accentHot : CinemaTheme.textTertiary)

            TextField("搜索影片、演员或关键词", text: $searchDraft)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .font(.callout)
                .foregroundStyle(CinemaTheme.textPrimary)
                .onSubmit {
                    library.searchText = searchDraft
                    Task { await library.search() }
                }

            if !searchDraft.isEmpty {
                Button {
                    searchDraft = ""
                    library.searchText = ""
                    Task { await library.selectCategory(library.selectedCategory) }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(CinemaTheme.textSecondary)
            }
        }
        .padding(.horizontal, 13)
        .frame(height: 42)
        .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CinemaTheme.controlRadius, style: .continuous)
                .stroke(isFocused ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: isFocused ? 1.2 : 0.8)
        }
        .animation(.easeOut(duration: 0.12), value: isFocused)
    }
}

private struct LoadingStateView: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(CinemaTheme.separator, lineWidth: 1)
                    .frame(width: 70, height: 70)
                ProgressView()
                    .controlSize(.large)
                    .tint(CinemaTheme.accentHot)
            }

            Text(title)
                .font(.system(size: 22, weight: .bold, design: .serif))
                .foregroundStyle(CinemaTheme.textPrimary)

            Text(subtitle)
                .font(.callout)
                .foregroundStyle(CinemaTheme.textSecondary)
        }
        .padding(32)
    }
}

private struct ChildCategoryStrip: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Binding var searchDraft: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(library.childCategories) { category in
                    ChildCategoryControl(
                        category: category,
                        isSelected: library.selectedCategory?.id == category.id
                    ) {
                        searchDraft = ""
                        Task { await library.selectCategory(category) }
                    } openFilter: {
                        searchDraft = ""
                        Task { await library.openFilterSearch(for: category) }
                    }
                }
            }
        }
    }
}

private struct ChildCategoryControl: View {
    let category: VodCategory
    let isSelected: Bool
    let selectCategory: () -> Void
    let openFilter: () -> Void

    @State private var isHoveringTitle = false
    @State private var isHoveringFilter = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: selectCategory) {
                Text(category.typeName)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(isSelected ? CinemaTheme.accentHot : CinemaTheme.textPrimary)
            .background(titleBackground)
            .onHover { isHoveringTitle = $0 }

            Rectangle()
                .fill(isSelected ? CinemaTheme.goldLine : CinemaTheme.separator)
                .frame(width: 1, height: 22)

            Button(action: openFilter) {
                MoreFilterLabel()
                    .frame(width: 68, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(filterForeground)
            .background(filterBackground)
            .onHover { isHoveringFilter = $0 }
            .help("打开\(category.typeName)筛选搜索")
        }
        .background(containerBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: 0.8)
        }
        .animation(.easeOut(duration: 0.12), value: isHoveringTitle)
        .animation(.easeOut(duration: 0.12), value: isHoveringFilter)
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }

    private var containerBackground: some ShapeStyle {
        if isSelected {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [CinemaTheme.accent.opacity(0.2), CinemaTheme.elevatedBackground],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        return AnyShapeStyle(CinemaTheme.elevatedBackground)
    }

    private var titleBackground: Color {
        if isHoveringTitle {
            return isSelected ? .white.opacity(0.12) : CinemaTheme.softBackground
        }
        return .clear
    }

    private var filterBackground: Color {
        if isHoveringFilter {
            return isSelected ? CinemaTheme.accent.opacity(0.2) : CinemaTheme.accent.opacity(0.18)
        }
        return isSelected ? .clear : CinemaTheme.softBackground
    }

    private var filterForeground: Color {
        if isSelected || isHoveringFilter {
            return CinemaTheme.accentHot
        }
        return CinemaTheme.textSecondary
    }
}

private struct FilterSearchPanel: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Binding var searchDraft: String
    let closePanel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    LuxuryEyebrow(text: "Refine Collection", systemImage: "slider.horizontal.3")
                    Text("筛选片库")
                        .font(.system(size: 21, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                }

                Spacer()

                Button(action: closePanel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(LuxuryIconButtonStyle())
                .help("关闭筛选搜索")
            }

            SearchField(searchDraft: $searchDraft)

            filterRow(title: "类型") {
                ForEach(library.filterCategories) { category in
                    filterButton(
                        title: category.typeName,
                        isSelected: library.filterCategory?.id == category.id
                    ) {
                        Task { await library.updateFilterCategory(category) }
                    }
                }
            }

            filterRow(title: "时间") {
                ForEach(library.filterYears, id: \.self) { year in
                    filterButton(
                        title: year.isEmpty ? "全部" : year,
                        isSelected: library.filterYear == year
                    ) {
                        Task { await library.updateFilterYear(year) }
                    }
                }
            }

            filterRow(title: "地区") {
                ForEach(library.filterAreas, id: \.self) { area in
                    filterButton(
                        title: area.isEmpty ? "全部" : area,
                        isSelected: library.filterArea == area
                    ) {
                        Task { await library.updateFilterArea(area) }
                    }
                }
            }

            HStack {
                Label("高级筛选", systemImage: "slider.horizontal.3")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CinemaTheme.textSecondary)
                Spacer()
                Button("重置") {
                    Task { await library.resetFilters() }
                }
                .buttonStyle(.borderless)
                .disabled(library.filterYear.isEmpty && library.filterArea.isEmpty)
            }
        }
        .padding(18)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous)
                .stroke(CinemaTheme.panelBorder, lineWidth: 0.9)
        }
        .shadow(color: .black.opacity(0.44), radius: 34, y: 20)
    }

    private func filterRow<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(CinemaTheme.textTertiary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    content()
                }
            }
        }
    }

    private func filterButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .frame(minWidth: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isSelected ? Color.black.opacity(0.76) : CinemaTheme.textSecondary)
        .background(isSelected ? AnyShapeStyle(CinemaTheme.goldGradient) : AnyShapeStyle(CinemaTheme.softBackground), in: Capsule())
        .overlay {
            Capsule()
                .stroke(isSelected ? Color.white.opacity(0.2) : CinemaTheme.separator, lineWidth: 0.8)
        }
    }
}

private struct SpotlightHero: View {
    let movie: VodItem
    let playMovie: () -> Void

    var body: some View {
        ZStack {
            MovieArtworkBackdrop(url: movie.posterURL)

            LinearGradient(
                colors: [.black.opacity(0.34), .black.opacity(0.76), .black.opacity(0.94)],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )

            LinearGradient(
                colors: [Color.black.opacity(0.94), Color.black.opacity(0.58), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )

            RadialGradient(
                colors: [CinemaTheme.gold.opacity(0.16), .clear],
                center: .topTrailing,
                startRadius: 30,
                endRadius: 440
            )

            HStack(spacing: 28) {
                VStack(alignment: .leading, spacing: 15) {
                    LuxuryEyebrow(text: "Featured Presentation", systemImage: "diamond.fill")

                    HStack(spacing: 8) {
                        Badge(text: movie.vodRemarks ?? "本期甄选", color: CinemaTheme.accentHot)
                        Badge(text: "评分 \(movie.scoreText)", color: CinemaTheme.gold)
                        if let typeName = movie.typeName?.nilIfBlank {
                            Badge(text: typeName, color: CinemaTheme.teal)
                        }
                    }

                    Text(movie.vodName)
                        .font(.system(size: 44, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                        .multilineTextAlignment(.leading)

                    if !metadataText.isEmpty {
                        Text(metadataText.uppercased())
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(CinemaTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Text(movie.summary)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundStyle(CinemaTheme.textSecondary)
                        .lineSpacing(5)
                        .lineLimit(3)
                        .frame(maxWidth: 610, alignment: .leading)

                    HStack(spacing: 12) {
                        Button(action: playMovie) {
                            Label("开始播放", systemImage: "play.fill")
                        }
                        .buttonStyle(LuxuryPrimaryButtonStyle())
                        .help("进入播放页")

                        HStack(spacing: 7) {
                            Image(systemName: "cursorarrow.click.2")
                            Text("单击海报查看详情")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CinemaTheme.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(CinemaTheme.goldLine, lineWidth: 1)
                        .frame(width: 230, height: 326)
                        .offset(x: 10, y: 8)

                    PosterView(url: movie.posterURL, width: 230, height: 326)
                }
                .rotation3DEffect(.degrees(-3.5), axis: (x: 0, y: 1, z: 0))
                .padding(.trailing, 14)
            }
            .padding(32)
        }
        .frame(maxWidth: .infinity, minHeight: 390, maxHeight: 440)
        .clipShape(RoundedRectangle(cornerRadius: CinemaTheme.heroRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CinemaTheme.heroRadius, style: .continuous)
                .stroke(CinemaTheme.panelBorder, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.52), radius: 32, x: 0, y: 20)
    }

    private var metadataText: String {
        [
            movie.vodYear,
            movie.vodArea,
            movie.vodLang,
            movie.vodClass
        ].compactMap { $0?.nilIfBlank }.joined(separator: " · ")
    }
}

private struct MovieRail: View {
    let title: String
    let subtitle: String
    let movies: [VodItem]
    let selectedMovieID: VodItem.ID?
    let canShuffle: Bool
    let shuffleMovies: () -> Void
    let openMovie: (VodItem) -> Void
    let showDetailPreview: (VodItem, CGRect) -> Void
    let playMovie: (VodItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Capsule()
                    .fill(CinemaTheme.goldGradient)
                    .frame(width: 24, height: 2)
                Text(title)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textTertiary)
                Spacer()

                Button(action: shuffleMovies) {
                    Label("换一批", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
                .foregroundStyle(canShuffle ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
                .background(CinemaTheme.elevatedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(CinemaTheme.separator, lineWidth: 0.8)
                }
                .disabled(!canShuffle)
                .help(canShuffle ? "换一批精选影片" : "暂无更多精选影片")
            }
            .padding(.horizontal, 28)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 16) {
                    ForEach(movies) { movie in
                        MoviePosterCard(
                            movie: movie,
                            isSelected: selectedMovieID == movie.id,
                            width: 156,
                            posterHeight: 222,
                            openMovie: openMovie,
                            showDetailPreview: showDetailPreview,
                            playMovie: playMovie
                        )
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 6)
            }
        }
    }
}

private struct MoviePosterGrid: View {
    @EnvironmentObject private var library: LibraryViewModel

    let movies: [VodItem]
    let paginationAnchor: VodItem?
    let isLoading: Bool
    let selectedMovieID: VodItem.ID?
    let openMovie: (VodItem) -> Void
    let showDetailPreview: (VodItem, CGRect) -> Void
    let clearDetailPreview: () -> Void
    let playMovie: (VodItem) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 156, maximum: 196), spacing: 18)
    ]
    private let rowCount = 2
    private let minimumColumnWidth: CGFloat = 156
    private let columnSpacing: CGFloat = 18

    @State private var batchIndex = 0
    @State private var gridWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Capsule()
                    .fill(CinemaTheme.goldGradient)
                    .frame(width: 24, height: 2)
                Text("全部影片")
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)

                if !movies.isEmpty {
                    Text("\(visibleMovies.count) 部正在展示")
                        .font(.callout)
                        .foregroundStyle(CinemaTheme.textTertiary)
                }

                Spacer()

                Button(action: showNextBatch) {
                    Label("换一批", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
                .foregroundStyle(canShuffle ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
                .background(CinemaTheme.elevatedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(CinemaTheme.separator, lineWidth: 0.8)
                }
                .disabled(!canShuffle)
                .help(canShuffle ? "换一批全部影片" : "暂无更多全部影片")
            }

            if movies.isEmpty {
                AllMoviesLoadingHint(isLoading: isLoading)
                    .task(id: paginationAnchor?.id) {
                        if let paginationAnchor {
                            await library.loadBrowsableGridPageIfNeeded(current: paginationAnchor)
                        }
                    }
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
                    ForEach(visibleMovies) { movie in
                        MoviePosterCard(
                            movie: movie,
                            isSelected: selectedMovieID == movie.id,
                            width: nil,
                            posterHeight: 236,
                            openMovie: openMovie,
                            showDetailPreview: showDetailPreview,
                            playMovie: playMovie
                        )
                        .task {
                            await library.loadBrowsableGridPageIfNeeded(current: movie)
                        }
                    }
                }
            }
        }
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: MovieGridWidthPreferenceKey.self, value: proxy.size.width)
            }
        }
        .onPreferenceChange(MovieGridWidthPreferenceKey.self) { width in
            gridWidth = width
            clampBatchIndex()
        }
        .onChange(of: movies.first?.id) { _, _ in
            batchIndex = 0
        }
        .onChange(of: movies.count) { _, _ in
            clampBatchIndex()
        }
    }

    private var visibleMovies: [VodItem] {
        guard !movies.isEmpty else { return [] }
        let size = batchSize
        let start = min(batchIndex * size, max(movies.count - 1, 0))
        return Array(movies.dropFirst(start).prefix(size))
    }

    private var batchSize: Int {
        max(columnCount * rowCount, 1)
    }

    private var columnCount: Int {
        guard gridWidth > 0 else { return 5 }
        return max(Int((gridWidth + columnSpacing) / (minimumColumnWidth + columnSpacing)), 1)
    }

    private var batchCount: Int {
        max(Int(ceil(Double(movies.count) / Double(batchSize))), 1)
    }

    private var canShuffle: Bool {
        movies.count > batchSize
    }

    private func showNextBatch() {
        guard canShuffle else { return }
        clearDetailPreview()
        batchIndex = (batchIndex + 1) % batchCount
    }

    private func clampBatchIndex() {
        if batchIndex >= batchCount {
            batchIndex = 0
        }
    }
}

private struct SearchResultsGrid: View {
    @EnvironmentObject private var library: LibraryViewModel

    let movies: [VodItem]
    let paginationAnchor: VodItem?
    let isLoading: Bool
    let selectedMovieID: VodItem.ID?
    let openMovie: (VodItem) -> Void
    let showDetailPreview: (VodItem, CGRect) -> Void
    let clearDetailPreview: () -> Void
    let playMovie: (VodItem) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 156, maximum: 196), spacing: 18)
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
            ForEach(movies) { movie in
                MoviePosterCard(
                    movie: movie,
                    isSelected: selectedMovieID == movie.id,
                    width: nil,
                    posterHeight: 236,
                    openMovie: openMovie,
                    showDetailPreview: showDetailPreview,
                    playMovie: playMovie
                )
                .task {
                    await library.loadNextPageIfNeeded(current: movie)
                }
            }
        }
        .onDisappear(perform: clearDetailPreview)
        .task(id: paginationAnchor?.id) {
            if let paginationAnchor {
                await library.loadNextPageIfNeeded(current: paginationAnchor)
            }
        }
        .overlay {
            if movies.isEmpty && !isLoading {
                LuxuryEmptyState(
                    title: "没有匹配的影片",
                    subtitle: "换一个关键词，或回到分类片库继续探索。",
                    systemImage: "magnifyingglass"
                )
            }
        }
    }
}

private struct AllMoviesLoadingHint: View {
    let isLoading: Bool

    var body: some View {
        HStack(spacing: 10) {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "arrow.down.circle")
                    .font(.headline)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(isLoading ? "正在加载全部影片" : "加载全部影片")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(CinemaTheme.textPrimary)
            }

            Spacer()
        }
        .padding(16)
        .background(CinemaTheme.panelGradient, in: RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous)
                .stroke(CinemaTheme.panelBorder, lineWidth: 0.8)
        }
    }
}

private struct MovieBrowserScrollYPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = nextValue() ?? value
    }
}

private struct MovieGridWidthPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct BrowserHeaderHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct MoviePosterCard: View {
    @EnvironmentObject private var favorites: FavoritesStore
    @EnvironmentObject private var library: LibraryViewModel

    let movie: VodItem
    let isSelected: Bool
    let width: CGFloat?
    let posterHeight: CGFloat
    var showsFavoriteBadge: Bool? = nil
    let openMovie: (VodItem) -> Void
    var showDetailPreview: ((VodItem, CGRect) -> Void)? = nil
    var playMovie: ((VodItem) -> Void)? = nil

    @State private var isHovering = false
    @State private var cardFrame = CGRect.zero

    var body: some View {
        Button {
            showDetailPreview?(movie, cardFrame)
            openMovie(movie)
        } label: {
            VStack(alignment: .leading, spacing: 11) {
                ZStack(alignment: .topTrailing) {
                    PosterView(url: movie.posterURL, width: posterWidth, height: posterHeight)
                        .frame(maxWidth: width ?? .infinity)

                    LinearGradient(
                        colors: [.clear, .black.opacity(0.84)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .allowsHitTesting(false)

                    if isHovering {
                        ZStack {
                            Color.black.opacity(0.16)
                            ZStack {
                                Circle()
                                    .fill(.ultraThinMaterial)
                                Circle()
                                    .stroke(CinemaTheme.goldLine, lineWidth: 1)
                                Image(systemName: "play.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(CinemaTheme.accentHot)
                                    .offset(x: 1)
                            }
                            .frame(width: 46, height: 46)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .transition(.opacity)
                        .allowsHitTesting(false)
                    }

                    if shouldShowFavoriteBadge {
                        Image(systemName: "heart.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(CinemaTheme.accentHot)
                            .padding(8)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay { Circle().stroke(CinemaTheme.goldLine, lineWidth: 0.8) }
                            .padding(8)
                    }

                    VStack {
                        Spacer()
                        HStack {
                            if isHovering {
                                Text("双击播放")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .tracking(0.6)
                                    .foregroundStyle(CinemaTheme.textPrimary)
                                    .padding(.horizontal, 9)
                                    .frame(height: 24)
                                    .background(.black.opacity(0.64), in: Capsule())
                            }
                            Spacer()
                        }
                        .padding(10)
                    }
                    .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(movie.vodName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if let remarks = movie.vodRemarks?.nilIfBlank {
                            Text(remarks)
                        }
                        if movie.episodeCount > 1 {
                            Text("\(movie.episodeCount) 集")
                        }
                        if let year = movie.vodYear?.nilIfBlank {
                            Text(year)
                        }
                        if let updateDate = movie.formattedUpdateDate {
                            Text(updateDate)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(CinemaTheme.textTertiary)
                    .lineLimit(1)
                }
            }
            .frame(width: width)
            .padding(7)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(
                        isSelected ? CinemaTheme.goldGradient : LinearGradient(colors: [Color.white.opacity(isHovering ? 0.16 : 0.055)], startPoint: .top, endPoint: .bottom),
                        lineWidth: isSelected ? 1.25 : 0.8
                    )
            }
            .shadow(color: .black.opacity(isHovering ? 0.42 : 0.22), radius: isHovering ? 22 : 12, x: 0, y: isHovering ? 14 : 8)
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovering ? 1.018 : 1)
        .zIndex(isHovering ? 50 : 0)
        .background(cardFrameReader)
        .simultaneousGesture(
            TapGesture(count: 2).onEnded {
                playMovie?(movie)
            }
        )
        .onHover { isHovering in
            self.isHovering = isHovering
        }
        .help(playMovie == nil ? "单击查看详情" : "单击查看详情，双击播放")
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .animation(.easeOut(duration: 0.14), value: isSelected)
    }

    private var cardFrameReader: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .named("movieBrowserScroll"))
            Color.clear
                .onAppear {
                    cardFrame = frame
                }
                .onChange(of: frame) { _, newFrame in
                    cardFrame = newFrame
                }
        }
    }

    private var cardBackground: some ShapeStyle {
        if isSelected {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [CinemaTheme.accent.opacity(0.16), CinemaTheme.elevatedBackground],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        if isHovering {
            return AnyShapeStyle(CinemaTheme.elevatedBackground)
        }
        return AnyShapeStyle(Color.black.opacity(0.16))
    }

    private var posterWidth: CGFloat {
        width ?? 164
    }

    private var shouldShowFavoriteBadge: Bool {
        showsFavoriteBadge ?? favorites.isFavorite(movie, sourceID: library.activeVideoSourceID)
    }

}

private struct MovieCardDetailPreview {
    let movie: VodItem
    let frame: CGRect
}

private struct MovieCardDetailPopover: View {
    let movie: VodItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    LuxuryEyebrow(text: "Quick Look")
                    Text(movie.vodName)
                        .font(.system(size: 22, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(2)

                    Text(metadataText)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(CinemaTheme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Label("双击播放", systemImage: "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.black.opacity(0.76))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CinemaTheme.goldGradient, in: Capsule())
            }

            Text(movie.summary)
                .font(.callout)
                .foregroundStyle(CinemaTheme.textSecondary)
                .lineLimit(6)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                detailLine(title: "更新", value: updateText)
                detailLine(title: "剧集", value: episodeText)
                detailLine(title: "主演", value: movie.vodActor)
                detailLine(title: "导演", value: movie.vodDirector)
            }
        }
        .padding(20)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous)
                .stroke(CinemaTheme.panelBorder, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.5), radius: 30, x: 0, y: 18)
    }

    private var metadataText: String {
        [
            movie.vodYear,
            movie.vodArea,
            movie.typeName,
            movie.vodClass
        ].compactMap { $0?.nilIfBlank }
            .joined(separator: " · ")
            .nilIfBlank ?? "暂无元数据"
    }

    private var updateText: String {
        movie.formattedUpdateDate ?? movie.vodTime?.nilIfBlank ?? "暂无"
    }

    private var episodeText: String {
        if movie.episodeCount > 1 {
            return "\(movie.episodeCount) 集"
        }
        return movie.vodRemarks?.nilIfBlank ?? "暂无"
    }

    private func detailLine(title: String, value: String?) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(CinemaTheme.textTertiary)
                .frame(width: 38, alignment: .leading)
            Text(value?.nilIfBlank ?? "暂无")
                .font(.caption)
                .foregroundStyle(CinemaTheme.textSecondary)
                .lineLimit(2)
        }
    }
}

private extension VodItem {
    var episodeCount: Int {
        SourceParser.parsePlaybackSources(from: self)
            .map(\.episodes.count)
            .max() ?? 0
    }

    var formattedUpdateDate: String? {
        guard let raw = vodTime?.nilIfBlank else { return nil }
        let datePart = raw.split(separator: " ").first.map(String.init) ?? raw
        return datePart.replacingOccurrences(of: "/", with: "-")
    }
}

private struct FavoritesBrowserView: View {
    @EnvironmentObject private var favorites: FavoritesStore

    let openFavorite: (FavoriteMovie) -> Void
    let playFavorite: (FavoriteMovie) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 158, maximum: 198), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        LuxuryEyebrow(text: "Private Collection", systemImage: "heart.fill")
                        Text("我的收藏")
                            .font(.system(size: 34, weight: .bold, design: .serif))
                            .foregroundStyle(CinemaTheme.textPrimary)

                        Text(favorites.items.isEmpty ? "收藏喜欢的影片后会出现在这里" : "\(favorites.items.count) 部常看内容")
                            .font(.callout)
                            .foregroundStyle(CinemaTheme.textSecondary)
                    }

                    Spacer()
                }

                if favorites.items.isEmpty {
                    LuxuryEmptyState(
                        title: "尚未建立收藏",
                        subtitle: "在影片详情中点亮爱心，逐步构建你的私人典藏。",
                        systemImage: "heart"
                    )
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                        ForEach(favorites.items) { favorite in
                            MoviePosterCard(
                                movie: favorite.item,
                                isSelected: false,
                                width: nil,
                                posterHeight: 238,
                                showsFavoriteBadge: true,
                                openMovie: { _ in openFavorite(favorite) },
                                playMovie: { _ in playFavorite(favorite) }
                            )
                        }
                    }
                }
            }
            .padding(28)
        }
        .background(LuxuryBackdrop())
    }
}

private struct ContinueWatchingRail: View {
    let items: [WatchProgressItem]
    let openProgress: (WatchProgressItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Capsule()
                    .fill(CinemaTheme.goldGradient)
                    .frame(width: 24, height: 2)
                Text("继续观看")
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
                Text("\(items.count) 部最近播放")
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textTertiary)
                Spacer()
            }
            .padding(.horizontal, 28)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 16) {
                    ForEach(items) { item in
                        WatchProgressCard(item: item, width: 252, openProgress: openProgress)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 4)
            }
        }
    }
}

private struct ContinueWatchingBrowserView: View {
    @EnvironmentObject private var watchProgress: WatchProgressStore

    let openProgress: (WatchProgressItem) -> Void
    let playProgress: (WatchProgressItem) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 246, maximum: 310), spacing: 16)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        LuxuryEyebrow(text: "Continue Your Story", systemImage: "play.circle.fill")
                        Text("继续观看")
                            .font(.system(size: 34, weight: .bold, design: .serif))
                            .foregroundStyle(CinemaTheme.textPrimary)

                        Text(watchProgress.items.isEmpty ? "播放过的剧集会出现在这里" : "\(watchProgress.items.count) 部最近播放")
                            .font(.callout)
                            .foregroundStyle(CinemaTheme.textSecondary)
                    }

                    Spacer()
                }

                if watchProgress.items.isEmpty {
                    LuxuryEmptyState(
                        title: "等待第一段旅程",
                        subtitle: "播放任意影片后，Xvideo 会为你保存离场时刻。",
                        systemImage: "play.circle"
                    )
                        .frame(maxWidth: .infinity, minHeight: 360)
                } else {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                        ForEach(watchProgress.items) { item in
                            WatchProgressCard(item: item, width: nil) { progress in
                                playProgress(progress)
                            }
                            .contextMenu {
                                Button("继续播放") {
                                    openProgress(item)
                                }
                                Button("移除记录", role: .destructive) {
                                    watchProgress.remove(item)
                                }
                            }
                        }
                    }
                }
            }
            .padding(28)
        }
        .background(LuxuryBackdrop())
    }
}

private struct WatchProgressCard: View {
    let item: WatchProgressItem
    let width: CGFloat?
    let openProgress: (WatchProgressItem) -> Void

    @State private var isHovering = false

    var body: some View {
        Button {
            openProgress(item)
        } label: {
            HStack(spacing: 12) {
                PosterView(url: item.item.posterURL, width: 82, height: 116)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 7) {
                        Image(systemName: "sparkles")
                            .font(.caption2.weight(.bold))
                        Text("CONTINUE")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(1.2)
                    }
                    .foregroundStyle(CinemaTheme.accentHot)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(CinemaTheme.accent.opacity(0.12), in: Capsule())
                    .overlay { Capsule().stroke(CinemaTheme.goldLine, lineWidth: 0.7) }

                    Text(item.item.vodName)
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(2)

                    Text(item.positionLabel)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(CinemaTheme.textSecondary)
                        .lineLimit(1)

                    ProgressView(value: item.progressFraction ?? 0)
                        .tint(CinemaTheme.gold)
                        .opacity(item.progressFraction == nil ? 0.36 : 1)

                    Text(item.sourceName ?? item.playbackSourceName ?? "本地记录")
                        .font(.caption)
                        .foregroundStyle(CinemaTheme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(13)
            .frame(width: width)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous)
                    .stroke(isHovering ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: 0.9)
            }
            .shadow(color: .black.opacity(isHovering ? 0.34 : 0.2), radius: isHovering ? 20 : 12, y: 10)
            .contentShape(RoundedRectangle(cornerRadius: CinemaTheme.panelRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("继续播放 \(item.item.vodName)")
        .animation(.easeOut(duration: 0.14), value: isHovering)
    }

    private var cardBackground: some ShapeStyle {
        if isHovering {
            return AnyShapeStyle(CinemaTheme.panelGradient)
        }
        return AnyShapeStyle(Color.black.opacity(0.16))
    }
}
