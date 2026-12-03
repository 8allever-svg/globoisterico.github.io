import Foundation

struct Photo: Codable {
    var id: String
}

struct Album: Codable {
    var id: String
    var name: String
    var photos: [Photo]
}

struct Settings: Codable {
    var title = "Album di famiglia"
    var subtitle = "Catalogo delle fotografie"
    var titleFont = "Didot"
    var bodyFont = "Georgia"
    var photosPerPage = 2
    var format = 0
}

struct LibraryData: Codable {
    var albums: [Album]
    var settings: Settings
}

final class Library {
    static let shared = Library()

    var data = LibraryData(albums: [], settings: Settings())
    let root: URL
    let photosDir: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("AlbumCatalog")
        photosDir = root.appendingPathComponent("photos")
        try? FileManager.default.createDirectory(at: photosDir, withIntermediateDirectories: true, attributes: nil)
        load()
    }

    var jsonURL: URL { return root.appendingPathComponent("library.json") }

    func photoURL(_ id: String) -> URL {
        return photosDir.appendingPathComponent(id + ".jpg")
    }

    func load() {
        guard let raw = try? Data(contentsOf: jsonURL),
            let decoded = try? JSONDecoder().decode(LibraryData.self, from: raw) else { return }
        data = decoded
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let raw = try? encoder.encode(data) {
            try? raw.write(to: jsonURL, options: .atomic)
        }
    }
}
