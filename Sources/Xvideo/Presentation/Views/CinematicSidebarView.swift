import SwiftUI

struct CinematicSidebarView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @EnvironmentObject private var favorites: FavoritesStore
    @EnvironmentObject private var watchProgress: WatchProgressStore

    @Binding var searchDraft: String
    @Binding var selectedSection: LibrarySection
    @State private var isShowingSourceManager = false

    var body: some View {
        VStack(spacing: 0) {
            sidebarHeader

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    navigationSection
                    categorySection
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 22)
            }

            sourceFooter
        }
        .background(sidebarBackdrop)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, CinemaTheme.goldLine, .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1)
        }
        .sheet(isPresented: $isShowingSourceManager) {
            SourceManagerView()
                .environmentObject(library)
        }
    }

    private var sidebarHeader: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(CinemaTheme.goldGradient)
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Color.white.opacity(0.34), lineWidth: 0.8)
                    Text("X")
                        .font(.system(size: 23, weight: .black, design: .serif))
                        .foregroundStyle(Color.black.opacity(0.72))
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(Color.black.opacity(0.58))
                        .offset(x: 13, y: -13)
                }
                .frame(width: 44, height: 44)
                .shadow(color: CinemaTheme.accent.opacity(0.25), radius: 14, y: 8)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Xvideo")
                        .font(.system(size: 26, weight: .bold, design: .serif))
                        .foregroundStyle(CinemaTheme.textPrimary)
                    Text("PRIVATE CINEMA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(2.5)
                        .foregroundStyle(CinemaTheme.accentHot)
                }
            }

            HStack(spacing: 0) {
                SidebarMetric(value: library.total.formatted(), title: "片库")
                metricDivider
                SidebarMetric(value: favorites.items.count.formatted(), title: "收藏")
                metricDivider
                SidebarMetric(value: watchProgress.items.count.formatted(), title: "足迹")
            }
            .padding(.vertical, 10)
            .background(CinemaTheme.glassGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(CinemaTheme.separator, lineWidth: 0.8)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .padding(.bottom, 20)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(CinemaTheme.separator)
            .frame(width: 1, height: 28)
    }

    private var navigationSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SidebarSectionTitle(title: "典藏空间", subtitle: "LIBRARY")

            SidebarNavButton(
                title: "最新甄选",
                subtitle: library.isRefreshingPreviewCache ? "正在同步片库" : "为你呈现最新内容",
                systemImage: "sparkles",
                isSelected: selectedSection == .home
            ) {
                selectedSection = .home
                searchDraft = ""
                Task { await library.selectCategory(nil) }
            }

            SidebarNavButton(
                title: "我的收藏",
                subtitle: favorites.items.isEmpty ? "建立你的私人片单" : "\(favorites.items.count) 部珍藏影片",
                systemImage: "heart.fill",
                isSelected: selectedSection == .favorites
            ) {
                selectedSection = .favorites
                searchDraft = ""
                library.showFavorites()
            }

            SidebarNavButton(
                title: "继续观看",
                subtitle: watchProgress.items.first?.positionLabel ?? "从上次离开的地方继续",
                systemImage: "play.circle.fill",
                isSelected: selectedSection == .continueWatching
            ) {
                selectedSection = .continueWatching
                searchDraft = ""
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 7) {
            SidebarSectionTitle(title: "影片分类", subtitle: "COLLECTIONS")

            if library.rootCategories.isEmpty {
                Text(library.hasActiveVideoSource ? "分类正在整理中" : "配置片源后显示分类")
                    .font(.caption)
                    .foregroundStyle(CinemaTheme.textTertiary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
            } else {
                ForEach(library.rootCategories) { category in
                    CategorySidebarRow(
                        category: category,
                        isSelected: selectedSection == .category(category.id),
                        systemImage: iconName(for: category.typeName)
                    ) {
                        selectedSection = .category(category.id)
                        searchDraft = ""
                        Task { await library.selectCategory(category) }
                    } openFilter: {
                        selectedSection = .category(category.id)
                        searchDraft = ""
                        Task { await library.openFilterSearch(for: category) }
                    }
                }
            }
        }
    }

    private var sourceFooter: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(CinemaTheme.separator)
                .frame(height: 1)

            Button {
                isShowingSourceManager = true
            } label: {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(CinemaTheme.accent.opacity(0.12))
                        Image(systemName: "server.rack")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(CinemaTheme.accentHot)
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(library.hasActiveVideoSource ? CinemaTheme.teal : CinemaTheme.textTertiary)
                                .frame(width: 6, height: 6)
                            Text(library.activeVideoSource?.name ?? "尚未配置片源")
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(CinemaTheme.textPrimary)
                                .lineLimit(1)
                        }

                        Text(sourceFooterSubtitle)
                            .font(.caption2)
                            .foregroundStyle(CinemaTheme.textTertiary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(CinemaTheme.accentHot)
                        .frame(width: 30, height: 30)
                        .background(CinemaTheme.accent.opacity(0.1), in: Circle())
                }
                .padding(11)
                .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)
            .background(CinemaTheme.glassGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(CinemaTheme.separator, lineWidth: 0.8)
            }
            .help("管理视频源")
            .padding(14)
        }
        .background(Color.black.opacity(0.18))
    }

    private var sourceFooterSubtitle: String {
        guard let source = library.activeVideoSource else {
            return "添加你的私人媒体接口"
        }
        return "\(source.format.title) · 已连接"
    }

    private var sidebarBackdrop: some View {
        ZStack(alignment: .topLeading) {
            CinemaTheme.sidebarBackground

            RadialGradient(
                colors: [CinemaTheme.gold.opacity(0.14), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 420
            )

            LinearGradient(
                colors: [.clear, CinemaTheme.blue.opacity(0.035), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .allowsHitTesting(false)
    }

    private func iconName(for name: String) -> String {
        if name.contains("电影") { return "film.stack" }
        if name.contains("连续") || name.contains("短剧") { return "play.tv" }
        if name.contains("动漫") { return "sparkles.tv" }
        if name.contains("综艺") { return "person.2.wave.2" }
        if name.contains("体育") { return "sportscourt" }
        return "rectangle.stack.fill"
    }
}

private struct SidebarSectionTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(CinemaTheme.textSecondary)
            Spacer()
            Text(subtitle)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(CinemaTheme.textTertiary)
        }
        .padding(.horizontal, 9)
        .padding(.bottom, 3)
    }
}

private struct SidebarMetric: View {
    let value: String
    let title: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .serif))
                .foregroundStyle(CinemaTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(CinemaTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SidebarNavButton: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(iconBackground)
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isSelected ? CinemaTheme.accentHot : CinemaTheme.textSecondary)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(isSelected ? CinemaTheme.textSecondary : CinemaTheme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if isSelected {
                    Capsule()
                        .fill(CinemaTheme.goldGradient)
                        .frame(width: 3, height: 24)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(background, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(isSelected ? CinemaTheme.goldLine : Color.white.opacity(isHovering ? 0.07 : 0), lineWidth: 0.8)
        }
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.16), value: isHovering)
        .animation(.easeOut(duration: 0.16), value: isSelected)
    }

    private var iconBackground: Color {
        isSelected ? CinemaTheme.accent.opacity(0.14) : Color.white.opacity(isHovering ? 0.055 : 0.028)
    }

    private var background: some ShapeStyle {
        if isSelected {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [CinemaTheme.accent.opacity(0.14), CinemaTheme.elevatedBackground.opacity(0.72)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        }
        if isHovering {
            return AnyShapeStyle(CinemaTheme.elevatedBackground.opacity(0.72))
        }
        return AnyShapeStyle(Color.clear)
    }
}

private struct CategorySidebarRow: View {
    let category: VodCategory
    let isSelected: Bool
    let systemImage: String
    let selectCategory: () -> Void
    let openFilter: () -> Void

    @State private var isHovering = false
    @State private var isHoveringFilter = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: selectCategory) {
                HStack(spacing: 10) {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 19)
                        .foregroundStyle(isSelected ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
                    Text(category.typeName)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(isSelected ? CinemaTheme.textPrimary : CinemaTheme.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
                .padding(.leading, 11)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: openFilter) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(isHoveringFilter ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
            .background(isHoveringFilter ? CinemaTheme.accent.opacity(0.13) : Color.clear, in: Circle())
            .onHover { isHoveringFilter = $0 }
            .help("筛选\(category.typeName)")
            .padding(.trailing, 6)
        }
        .background(rowBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(alignment: .leading) {
            if isSelected {
                Capsule()
                    .fill(CinemaTheme.goldGradient)
                    .frame(width: 2.5, height: 20)
                    .padding(.leading, 2)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(isSelected ? CinemaTheme.goldLine : Color.clear, lineWidth: 0.8)
        }
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .animation(.easeOut(duration: 0.14), value: isSelected)
    }

    private var rowBackground: Color {
        if isSelected { return CinemaTheme.accent.opacity(0.09) }
        if isHovering { return CinemaTheme.elevatedBackground.opacity(0.62) }
        return .clear
    }
}
