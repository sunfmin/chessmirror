import Foundation
import Testing

/// The camera and photo library usage strings say where the pictures go (docs/adr/0012): the
/// photograph filed beside a recognised game goes to the player's own iCloud with it, so no
/// string may promise 不会上传. They are Info.plist text — `App/project.yml` and each language's
/// `InfoPlist.strings` — which no code reads, so they are read here as files.
@Test("the camera and photo library strings name iCloud, in every language, and never say 不会上传")
func usageStringsSayWhereThePicturesGo() throws {
    let app = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "App")
    let languages = try FileManager.default.contentsOfDirectory(
        atPath: app.appending(path: "Chessmirror").path
    ).filter { $0.hasSuffix(".lproj") }
    let files = [app.appending(path: "project.yml")]
        + languages.map { app.appending(path: "Chessmirror/\($0)/InfoPlist.strings") }
    #expect(files.count >= 9, "project.yml and eight languages")
    for file in files {
        let text = try String(contentsOf: file, encoding: .utf8)
        for key in ["NSCameraUsageDescription", "NSPhotoLibraryUsageDescription"] {
            let said = text.split(separator: "\n").first { $0.contains(key) }.map(String.init)
            let place = "\(file.deletingLastPathComponent().lastPathComponent) \(key)"
            #expect(said?.contains("iCloud") == true, "\(place) does not say where the pictures go")
            #expect(said?.contains("不会上传") == false, "\(place) promises no upload")
        }
    }
}

/// The age rating answers `sharedLocation` false because the app never reads the location
/// (docs/adr/0056). Reading it needs CoreLocation in some source and a location usage string in
/// the Info.plist text, so neither may appear: in the package's and the app's sources, or in
/// `App/project.yml` and anything under `App/` that is Info.plist text.
@Test("no source imports CoreLocation and nothing asks for a location usage string")
func theAppNeverReadsTheLocation() throws {
    let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var read = 0
    for folder in ["Sources", "App"] {
        let walk = try #require(
            FileManager.default.enumerator(atPath: root.appending(path: folder).path)
        )
        for case let relative as String in walk {
            let isSource = relative.hasSuffix(".swift")
            let isInfo = relative.hasSuffix(".yml") || relative.hasSuffix(".plist")
                || relative.hasSuffix("InfoPlist.strings")
            guard isSource || isInfo else { continue }
            let file = root.appending(path: "\(folder)/\(relative)")
            let text = try String(contentsOf: file, encoding: .utf8)
            read += 1
            if isSource {
                #expect(!text.contains("import CoreLocation"), "\(folder)/\(relative) reads the location")
            }
            #expect(!text.contains("NSLocation"), "\(folder)/\(relative) asks for the location")
        }
    }
    #expect(read > 100, "the walk found the sources: \(read) files")
}
