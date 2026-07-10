import AppKit
import Foundation

@MainActor
final class DownloadManager: NSObject, ObservableObject {
    @Published private(set) var tasks: [DownloadTaskInfo] = []

    private var urlSession: URLSession!
    private var taskIDs: [Int: UUID] = [:]

    override init() {
        super.init()
        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 4
        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }

    func download(_ episode: Episode, movieName: String) {
        let info = DownloadTaskInfo(
            title: "\(movieName) \(episode.title)",
            sourceURL: episode.url,
            progress: 0,
            status: .queued,
            localURL: nil
        )
        tasks.insert(info, at: 0)

        var request = URLRequest(url: episode.url)
        request.setValue("Xvideo/1.0", forHTTPHeaderField: "User-Agent")
        let task = urlSession.downloadTask(with: request)
        taskIDs[task.taskIdentifier] = info.id
        updateTask(id: info.id) { $0.status = .downloading }
        task.resume()
    }

    func reveal(_ task: DownloadTaskInfo) {
        guard let localURL = task.localURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([localURL])
    }

    private func updateTask(id: UUID, _ update: (inout DownloadTaskInfo) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        update(&tasks[index])
    }

    private func destinationURL(for title: String, sourceURL: URL, suggestedFilename: String?) throws -> URL {
        let fileManager = FileManager.default
        let downloads = fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        let directory = downloads.appendingPathComponent("Xvideo", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let suggestedExtension = suggestedFilename
            .map { URL(fileURLWithPath: $0).pathExtension }
            .flatMap(\.nilIfBlank)
        let ext = safeFileExtension(suggestedExtension ?? sourceURL.pathExtension)
        let safeName = safeFileName(title)
        let initialURL = directory.appendingPathComponent(safeName).appendingPathExtension(ext)

        guard fileManager.fileExists(atPath: initialURL.path) else {
            return initialURL
        }

        var suffix = 2
        while suffix < 10_000 {
            let candidate = directory
                .appendingPathComponent("\(safeName) (\(suffix))")
                .appendingPathExtension(ext)
            if !fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }
            suffix += 1
        }

        return directory
            .appendingPathComponent("\(safeName)-\(UUID().uuidString)")
            .appendingPathExtension(ext)
    }

    private func safeFileName(_ rawName: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: "/\\:?%*|\"<>")
            .union(.controlCharacters)
            .union(.newlines)
        let components = rawName.components(separatedBy: invalidCharacters)
        let sanitized = components
            .filter { !$0.isEmpty }
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String((sanitized.nilIfBlank ?? "Xvideo").prefix(120))
    }

    private func safeFileExtension(_ rawExtension: String) -> String {
        let normalized = rawExtension.lowercased().filter { $0.isLetter || $0.isNumber }
        guard !normalized.isEmpty, normalized.count <= 10 else { return "mp4" }
        return normalized
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let taskIdentifier = downloadTask.taskIdentifier
        Task { @MainActor in
            guard let id = taskIDs[taskIdentifier] else { return }
            updateTask(id: id) {
                $0.progress = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let taskIdentifier = downloadTask.taskIdentifier
        let suggestedFilename = downloadTask.response?.suggestedFilename
        let stableLocation = FileManager.default.temporaryDirectory
            .appendingPathComponent("xvideo-download-\(UUID().uuidString)")

        do {
            try FileManager.default.copyItem(at: location, to: stableLocation)
        } catch {
            Task { @MainActor in
                defer { taskIDs.removeValue(forKey: taskIdentifier) }
                guard let id = taskIDs[taskIdentifier] else { return }
                updateTask(id: id) {
                    $0.status = .failed(error.localizedDescription)
                }
            }
            return
        }

        Task { @MainActor in
            defer { taskIDs.removeValue(forKey: taskIdentifier) }
            guard let id = taskIDs[taskIdentifier],
                  let taskInfo = tasks.first(where: { $0.id == id }) else {
                try? FileManager.default.removeItem(at: stableLocation)
                return
            }

            do {
                let destination = try destinationURL(
                    for: taskInfo.title,
                    sourceURL: taskInfo.sourceURL,
                    suggestedFilename: suggestedFilename
                )
                try FileManager.default.moveItem(at: stableLocation, to: destination)
                updateTask(id: id) {
                    $0.progress = 1
                    $0.status = .finished
                    $0.localURL = destination
                }
            } catch {
                try? FileManager.default.removeItem(at: stableLocation)
                updateTask(id: id) {
                    $0.status = .failed(error.localizedDescription)
                }
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let error else { return }
        let taskIdentifier = task.taskIdentifier
        Task { @MainActor in
            defer { taskIDs.removeValue(forKey: taskIdentifier) }
            guard let id = taskIDs[taskIdentifier] else { return }
            updateTask(id: id) {
                $0.status = .failed(error.localizedDescription)
            }
        }
    }
}
