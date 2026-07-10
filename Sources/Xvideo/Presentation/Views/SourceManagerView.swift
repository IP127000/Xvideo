import SwiftUI

struct SourceManagerView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var homepageURL = ""
    @State private var apiURL = ""
    @State private var format: VideoSourceFormat = .auto
    @State private var isWorking = false
    @State private var statusText: String?
    @State private var statusIsError = false
    @State private var pendingDeletion: VideoSource?

    var body: some View {
        ZStack {
            LuxuryBackdrop()

            VStack(alignment: .leading, spacing: 22) {
                header

                HStack(alignment: .top, spacing: 18) {
                    sourceList
                    addSourcePanel
                }

                HStack(spacing: 8) {
                    Circle()
                        .fill(isWorking || library.isSwitchingVideoSource ? CinemaTheme.gold : CinemaTheme.teal)
                        .frame(width: 7, height: 7)

                    Text(activityLabel)
                        .font(.caption)
                        .foregroundStyle(CinemaTheme.textSecondary)

                    Spacer()

                    Text("数据仅保存在本机")
                        .font(.caption2)
                        .foregroundStyle(CinemaTheme.textTertiary)
                }
            }
            .padding(26)
        }
        .frame(width: 900, height: 570)
        .preferredColorScheme(.dark)
        .confirmationDialog(
            "删除视频源？",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            )
        ) {
            if let pendingDeletion {
                Button("删除“\(pendingDeletion.name)”", role: .destructive) {
                    let source = pendingDeletion
                    self.pendingDeletion = nil
                    Task { await library.deleteVideoSource(source) }
                }
            }
            Button("取消", role: .cancel) {
                pendingDeletion = nil
            }
        } message: {
            if pendingDeletion?.id == library.activeVideoSourceID {
                Text("这是当前片源。删除后将切换到其他可用片源，或返回未配置状态。")
            } else {
                Text("该操作只会删除片源配置，不会清除收藏和观看记录。")
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(CinemaTheme.goldGradient)
                Image(systemName: "server.rack")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.72))
            }
            .frame(width: 44, height: 44)
            .shadow(color: CinemaTheme.accent.opacity(0.24), radius: 12, y: 7)

            VStack(alignment: .leading, spacing: 4) {
                LuxuryEyebrow(text: "Private Source Vault")
                Text("视频源")
                    .font(.system(size: 29, weight: .bold, design: .serif))
                    .foregroundStyle(CinemaTheme.textPrimary)
                Text("连接、验证并管理你的私人媒体接口")
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textSecondary)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
            }
            .buttonStyle(LuxuryIconButtonStyle())
            .help("关闭")
        }
    }

    private var sourceList: some View {
        VStack(alignment: .leading, spacing: 14) {
            panelTitle("已保存片源", subtitle: "SOURCES", systemImage: "tray.full")

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if library.videoSources.isEmpty {
                        emptySourceState
                    } else {
                        ForEach(library.videoSources) { source in
                            sourceRow(source)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(18)
        .frame(width: 405)
        .frame(maxHeight: .infinity)
        .luxuryPanel(cornerRadius: 20)
    }

    private var emptySourceState: some View {
        VStack(alignment: .leading, spacing: 11) {
            ZStack {
                Circle()
                    .fill(CinemaTheme.accent.opacity(0.11))
                Image(systemName: "plus.rectangle.on.folder")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(CinemaTheme.accentHot)
            }
            .frame(width: 48, height: 48)

            Text("片源库还是空的")
                .font(.system(size: 18, weight: .bold, design: .serif))
                .foregroundStyle(CinemaTheme.textPrimary)
            Text("Xvideo 不内置任何数据源。请在右侧添加你信任的采集接口。")
                .font(.callout)
                .foregroundStyle(CinemaTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CinemaTheme.glassGradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(CinemaTheme.separator, lineWidth: 0.8)
        }
    }

    private var addSourcePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            panelTitle("添加片源", subtitle: "NEW CONNECTION", systemImage: "plus")

            SourceField(title: "名称", placeholder: "例如：私人片库", systemImage: "textformat", text: $name)
            SourceField(title: "网站地址", placeholder: "可选", systemImage: "globe", text: $homepageURL)
            SourceField(title: "采集接口", placeholder: "https://…", systemImage: "link", text: $apiURL)

            VStack(alignment: .leading, spacing: 7) {
                Text("接口格式")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(CinemaTheme.textTertiary)

                Picker("格式", selection: $format) {
                    ForEach(VideoSourceFormat.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .tint(CinemaTheme.accent)
            }

            if let statusText {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: statusIsError ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .foregroundStyle(statusIsError ? CinemaTheme.danger : CinemaTheme.teal)
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(statusIsError ? CinemaTheme.danger : CinemaTheme.textSecondary)
                        .lineLimit(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(
                    (statusIsError ? CinemaTheme.danger : CinemaTheme.teal).opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke((statusIsError ? CinemaTheme.danger : CinemaTheme.teal).opacity(0.24), lineWidth: 0.8)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                Button {
                    Task { await testSource() }
                } label: {
                    Label("仅测试", systemImage: "checkmark.seal")
                }
                .buttonStyle(LuxurySecondaryButtonStyle())
                .disabled(isWorking || apiURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()

                Button {
                    Task { await addSource() }
                } label: {
                    Label("测试并启用", systemImage: "plus.circle.fill")
                }
                .buttonStyle(LuxuryPrimaryButtonStyle())
                .disabled(
                    isWorking ||
                    name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    apiURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .luxuryPanel(cornerRadius: 20)
    }

    private func panelTitle(_ title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(CinemaTheme.accentHot)
                .frame(width: 28, height: 28)
                .background(CinemaTheme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(CinemaTheme.textPrimary)

            Spacer()

            Text(subtitle)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(CinemaTheme.textTertiary)
        }
    }

    private func sourceRow(_ source: VideoSource) -> some View {
        let isActive = source.id == library.activeVideoSourceID

        return HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(isActive ? CinemaTheme.accent.opacity(0.15) : Color.white.opacity(0.04))
                Image(systemName: isActive ? "checkmark" : "server.rack")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(isActive ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(source.name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(CinemaTheme.textPrimary)
                        .lineLimit(1)
                    if isActive {
                        Text("当前")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(CinemaTheme.accentHot)
                    }
                }
                Text(source.apiURL.host ?? source.apiURL.absoluteString)
                    .font(.caption2)
                    .foregroundStyle(CinemaTheme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if !isActive {
                Button {
                    Task { await library.selectVideoSource(source) }
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CinemaTheme.accentHot)
                .background(CinemaTheme.accent.opacity(0.1), in: Circle())
                .disabled(library.isSwitchingVideoSource || isWorking)
                .help("启用")
            }

            if !source.isBuiltIn {
                Button(role: .destructive) {
                    pendingDeletion = source
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CinemaTheme.danger.opacity(0.82))
                .disabled(library.isSwitchingVideoSource || isWorking)
                .help("删除")
            }
        }
        .padding(11)
        .background(
            isActive ? CinemaTheme.accent.opacity(0.08) : Color.black.opacity(0.14),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isActive ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: 0.8)
        }
    }

    private var activityLabel: String {
        if isWorking || library.isSwitchingVideoSource {
            return "正在验证连接，请稍候…"
        }
        return library.hasActiveVideoSource ? "片源连接正常" : "等待配置片源"
    }

    private func testSource() async {
        await runSourceAction(clearFormOnSuccess: false) {
            try await library.testVideoSource(
                name: name.isEmpty ? "临时资源" : name,
                homepageURLString: homepageURL,
                apiURLString: apiURL,
                format: format
            )
        }
    }

    private func addSource() async {
        await runSourceAction(clearFormOnSuccess: true) {
            try await library.addVideoSource(
                name: name,
                homepageURLString: homepageURL,
                apiURLString: apiURL,
                format: format
            )
        }
    }

    private func runSourceAction(
        clearFormOnSuccess: Bool,
        action: () async throws -> SourceTestResult
    ) async {
        isWorking = true
        statusText = nil
        defer { isWorking = false }

        do {
            let result = try await action()
            statusIsError = false
            statusText = "连接成功：\(result.categoryCount) 个分类，\(result.itemCount) 条影片"
            if clearFormOnSuccess {
                name = ""
                homepageURL = ""
                apiURL = ""
                format = .auto
            }
        } catch {
            statusIsError = true
            statusText = error.localizedDescription
        }
    }
}

private struct SourceField: View {
    let title: String
    let placeholder: String
    let systemImage: String
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(CinemaTheme.textTertiary)

            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isFocused ? CinemaTheme.accentHot : CinemaTheme.textTertiary)
                    .frame(width: 17)

                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .foregroundStyle(CinemaTheme.textPrimary)
                    .focused($isFocused)
            }
            .padding(.horizontal, 11)
            .frame(height: 39)
            .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(isFocused ? CinemaTheme.goldLine : CinemaTheme.separator, lineWidth: isFocused ? 1.1 : 0.8)
            }
        }
        .animation(.easeOut(duration: 0.14), value: isFocused)
    }
}
