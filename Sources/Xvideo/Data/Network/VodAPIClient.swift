import Foundation

struct SourceTestResult: Sendable {
    let categoryCount: Int
    let itemCount: Int
}

struct VodAPIClient: Sendable {
    private let httpClient: HTTPClient
    private let defaultHeaders = [
        "User-Agent": "Xvideo/1.0",
        "Accept": "application/json,application/xml,text/xml,text/plain,*/*"
    ]

    init(httpClient: HTTPClient) {
        self.httpClient = httpClient
    }

    func fetchList(
        source: VideoSource,
        typeId: Int? = nil,
        page: Int = 1,
        keyword: String? = nil,
        year: String? = nil,
        area: String? = nil
    ) async throws -> VodListResponse {
        var items = [URLQueryItem(name: "pg", value: "\(page)")]

        if let typeId {
            items.append(URLQueryItem(name: "t", value: "\(typeId)"))
        }

        if let keyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines), !keyword.isEmpty {
            items.append(URLQueryItem(name: "wd", value: keyword))
        }

        appendFilterItems(to: &items, year: year, area: area)

        return try await request(source: source, url: makeURL(source.apiURL, queryItems: items))
    }

    func fetchDetailedList(
        source: VideoSource,
        typeId: Int? = nil,
        page: Int = 1,
        keyword: String? = nil,
        year: String? = nil,
        area: String? = nil
    ) async throws -> VodListResponse {
        var items = [
            URLQueryItem(name: "ac", value: "detail"),
            URLQueryItem(name: "pg", value: "\(page)")
        ]

        if let typeId {
            items.append(URLQueryItem(name: "t", value: "\(typeId)"))
        }

        if let keyword = keyword?.trimmingCharacters(in: .whitespacesAndNewlines), !keyword.isEmpty {
            items.append(URLQueryItem(name: "wd", value: keyword))
        }

        appendFilterItems(to: &items, year: year, area: area)

        return try await request(source: source, url: makeURL(source.apiURL, queryItems: items))
    }

    func search(source: VideoSource, keyword: String, page: Int = 1) async throws -> VodListResponse {
        let searchURL = source.searchURL ?? source.apiURL
        let action = source.searchURL == nil ? "detail" : "videolist"
        let items = [
            URLQueryItem(name: "ac", value: action),
            URLQueryItem(name: "wd", value: keyword),
            URLQueryItem(name: "pg", value: "\(page)")
        ]
        let data = try await requestData(url: makeURL(searchURL, queryItems: items))
        if isUnsupportedSearchResponse(data) {
            return VodListResponse(code: 1, page: page, pagecount: 1, total: 0, list: [])
        }
        return try decode(data, preferredFormat: source.format)
    }

    func fetchCategories(source: VideoSource) async throws -> [VodCategory] {
        let categoryProbes = [
            [
                URLQueryItem(name: "ac", value: "detail"),
                URLQueryItem(name: "pg", value: "1")
            ],
            [],
            [
                URLQueryItem(name: "ac", value: "list")
            ],
            [
                URLQueryItem(name: "ac", value: "videolist"),
                URLQueryItem(name: "pg", value: "1")
            ]
        ]

        var sawReachableResponse = false

        for items in categoryProbes {
            try Task.checkCancellation()
            do {
                let response: VodListResponse = try await request(
                    source: source,
                    url: makeURL(source.apiURL, queryItems: items)
                )
                sawReachableResponse = true

                if let categories = response.class, !categories.isEmpty {
                    return categories
                }
            } catch {
                try propagateCancellation(error)
                continue
            }
        }

        if sawReachableResponse {
            return []
        }

        throw APIError.badResponse
    }

    func fetchDetail(source: VideoSource, id: Int) async throws -> VodItem {
        let items = [
            URLQueryItem(name: "ac", value: "detail"),
            URLQueryItem(name: "ids", value: "\(id)")
        ]
        let response: VodListResponse = try await request(source: source, url: makeURL(source.apiURL, queryItems: items))

        guard let item = response.list.first else {
            throw APIError.emptyDetail
        }

        return item
    }

    func test(source: VideoSource) async throws -> SourceTestResult {
        let probes = [
            [
                URLQueryItem(name: "ac", value: "detail"),
                URLQueryItem(name: "pg", value: "1")
            ],
            [
                URLQueryItem(name: "ac", value: "videolist"),
                URLQueryItem(name: "pg", value: "1")
            ],
            [],
            [
                URLQueryItem(name: "ac", value: "list")
            ]
        ]
        var listOnlyResult: SourceTestResult?

        for items in probes {
            try Task.checkCancellation()
            do {
                let response: VodListResponse = try await request(
                    source: source,
                    url: makeURL(source.apiURL, queryItems: items)
                )
                let categoryCount = response.class?.count ?? 0

                if categoryCount > 0 {
                    return SourceTestResult(categoryCount: categoryCount, itemCount: response.list.count)
                }

                if !response.list.isEmpty, listOnlyResult == nil {
                    listOnlyResult = SourceTestResult(categoryCount: 0, itemCount: response.list.count)
                }
            } catch {
                try propagateCancellation(error)
                continue
            }
        }

        if let listOnlyResult {
            return listOnlyResult
        }

        throw APIError.badResponse
    }

    private func request(source: VideoSource, url: URL) async throws -> VodListResponse {
        let data = try await requestData(url: url)
        return try decode(data, preferredFormat: source.format)
    }

    private func requestData(url: URL) async throws -> Data {
        let data = try await httpClient.data(from: url, headers: defaultHeaders)
        return data
    }

    private func decode(_ data: Data, preferredFormat: VideoSourceFormat) throws -> VodListResponse {
        switch preferredFormat {
        case .json:
            return try JSONDecoder().decode(VodListResponse.self, from: data)
        case .xml:
            return try VodXMLParser.parse(data)
        case .auto:
            if looksLikeXML(data) {
                return try VodXMLParser.parse(data)
            }
            return try JSONDecoder().decode(VodListResponse.self, from: data)
        }
    }

    private func looksLikeXML(_ data: Data) -> Bool {
        normalizedPreview(data).hasPrefix("<")
    }

    private func looksLikeJSON(_ data: Data) -> Bool {
        let preview = normalizedPreview(data)
        return preview.hasPrefix("{") || preview.hasPrefix("[")
    }

    private func isUnsupportedSearchResponse(_ data: Data) -> Bool {
        guard !looksLikeXML(data), !looksLikeJSON(data),
              let text = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            return false
        }

        let lowercasedText = text.lowercased()
        return text.contains("不支持搜索") ||
            text.contains("暂不支持") ||
            lowercasedText.contains("search not supported") ||
            lowercasedText.contains("unsupported search")
    }

    private func makeURL(_ url: URL, queryItems: [URLQueryItem]) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        var items = components.queryItems ?? []
        items.append(contentsOf: queryItems)
        components.queryItems = items
        return components.url ?? url
    }

    private func normalizedPreview(_ data: Data) -> String {
        let preview = String(decoding: data.prefix(128), as: UTF8.self)
        let ignoredCharacters = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "\u{feff}"))
        return preview.trimmingCharacters(in: ignoredCharacters)
    }

    private func propagateCancellation(_ error: Error) throws {
        if error is CancellationError {
            throw error
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            throw error
        }
        try Task.checkCancellation()
    }

    private func appendFilterItems(to items: inout [URLQueryItem], year: String?, area: String?) {
        if let year = year?.trimmingCharacters(in: .whitespacesAndNewlines), !year.isEmpty {
            items.append(URLQueryItem(name: "year", value: year))
        }

        if let area = area?.trimmingCharacters(in: .whitespacesAndNewlines), !area.isEmpty {
            items.append(URLQueryItem(name: "area", value: area))
        }
    }
}

enum APIError: LocalizedError {
    case badResponse
    case emptyDetail
    case missingSource

    var errorDescription: String? {
        switch self {
        case .badResponse:
            return "网站接口返回异常。"
        case .emptyDetail:
            return "没有找到影片详情。"
        case .missingSource:
            return "请先添加并启用视频源。"
        }
    }
}
