import Foundation

/// Where this application's bundle lies now. `Bundle.main` keeps the path icecap was
/// launched from, which no longer leads to the bundle once it has been moved while icecap
/// runs; a bookmark made at launch follows the bundle to its new place.
struct BundleLocation {
    /// The bundle could not be found where the bookmark leads, as once it has been deleted.
    struct Unavailable: LocalizedError {
        let underlying: Error

        var errorDescription: String? {
            "icecap's application bundle could not be found: \(underlying.localizedDescription)"
        }
    }

    private let bookmark: Result<Data, Error>

    /// Records where the bundle lies at launch.
    init() {
        bookmark = Result { try Bundle.main.bundleURL.bookmarkData(options: [.minimalBookmark]) }
    }

    /// The bundle's location now.
    func current() throws -> URL {
        do {
            var isStale = false
            return try URL(
                resolvingBookmarkData: bookmark.get(),
                options: [.withoutUI, .withoutMounting],
                bookmarkDataIsStale: &isStale
            )
        } catch {
            throw Unavailable(underlying: error)
        }
    }
}
