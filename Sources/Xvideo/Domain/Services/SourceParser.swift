import Foundation

enum SourceParser {
    static func parsePlaybackSources(from item: VodItem) -> [PlaybackSource] {
        let sourceNames = splitSourceNames(item.vodPlayFrom)
        let groups = splitGroups(item.vodPlayURL)

        return groups.enumerated().compactMap { index, group in
            let episodes = parseEpisodes(group)
            guard !episodes.isEmpty else { return nil }
            let name = sourceNames.indices.contains(index) ? sourceNames[index] : "播放源 \(index + 1)"
            return PlaybackSource(id: "\(index)-\(name)", name: name, episodes: episodes)
        }
    }

    static func parseDownloads(from item: VodItem) -> [Episode] {
        parseEpisodes(item.vodDownURL ?? "")
    }

    private static func splitGroups(_ raw: String?) -> [String] {
        guard let raw else { return [] }
        return raw.components(separatedBy: "$$$").filter { !$0.isEmpty }
    }

    private static func splitSourceNames(_ raw: String?) -> [String] {
        splitGroups(raw)
            .flatMap { $0.components(separatedBy: ",") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { readableSourceName($0) }
    }

    private static func parseEpisodes(_ raw: String) -> [Episode] {
        raw.components(separatedBy: "#").compactMap { pair in
            let pieces = pair.components(separatedBy: "$")
            guard pieces.count >= 2 else { return nil }
            let title = pieces[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let urlString = pieces.dropFirst().joined(separator: "$")
            guard let url = mediaURL(from: urlString) else {
                return nil
            }
            return Episode(title: title.isEmpty ? "未命名" : title, url: url)
        }
    }

    private static func mediaURL(from rawValue: String) -> URL? {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("//") {
            value = "https:\(value)"
        }

        guard let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host?.isEmpty == false else {
            return nil
        }
        return url
    }

    private static func readableSourceName(_ raw: String) -> String {
        raw
    }
}
