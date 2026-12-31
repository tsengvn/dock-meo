import Foundation

public enum SpriteResourceLocator {
    public static func spritesDirectoryURL() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let envPath = ProcessInfo.processInfo.environment["DOCKMEO_SPRITES_DIR"], !envPath.isEmpty {
            candidates.append(URL(fileURLWithPath: envPath, isDirectory: true))
        }

        if let mainRes = Bundle.main.resourceURL {
            candidates.append(mainRes.appendingPathComponent("Sprites", isDirectory: true))
            candidates.append(
                mainRes
                    .appendingPathComponent("DockMeo_DockMeoCore.bundle", isDirectory: true)
                    .appendingPathComponent("Contents/Resources/Sprites", isDirectory: true)
            )
            candidates.append(
                mainRes
                    .appendingPathComponent("DockMeo_DockMeoCore.bundle", isDirectory: true)
                    .appendingPathComponent("Sprites", isDirectory: true)
            )
        }

        if let moduleRes = safeModuleSpritesURL() {
            candidates.append(moduleRes)
        }

        let execDir = URL(fileURLWithPath: CommandLine.arguments.first ?? "").deletingLastPathComponent()
        if !execDir.path.isEmpty {
            candidates.append(
                execDir
                    .appendingPathComponent("DockMeo_DockMeoCore.bundle", isDirectory: true)
                    .appendingPathComponent("Sprites", isDirectory: true)
            )
            candidates.append(
                execDir
                    .appendingPathComponent("DockMeo_DockMeoCore.bundle", isDirectory: true)
                    .appendingPathComponent("Contents/Resources/Sprites", isDirectory: true)
            )
        }

        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        candidates.append(cwd.appendingPathComponent("Sources/DockMeoCore/Resources/Sprites", isDirectory: true))

        for dir in candidates {
            let manifest = dir.appendingPathComponent("sprites_manifest.json")
            if fm.fileExists(atPath: manifest.path) {
                return dir
            }
        }
        return nil
    }

    public static func url(forResourceNamed filename: String) -> URL? {
        guard let dir = spritesDirectoryURL() else { return nil }
        let fileURL = dir.appendingPathComponent(filename)
        return FileManager.default.fileExists(atPath: fileURL.path) ? fileURL : nil
    }

    private static func safeModuleSpritesURL() -> URL? {
        let bundleNames = ["DockMeo_DockMeoCore.bundle"]
        let searchRoots: [URL] = [
            Bundle.main.bundleURL,
            Bundle.main.resourceURL,
            Bundle(for: BundleAnchor.self).resourceURL,
            Bundle(for: BundleAnchor.self).bundleURL.deletingLastPathComponent()
        ].compactMap { $0 }

        let fm = FileManager.default
        for root in searchRoots {
            for name in bundleNames {
                let candidateBundleURL = root.appendingPathComponent(name, isDirectory: true)
                if let bundle = Bundle(url: candidateBundleURL), let res = bundle.resourceURL {
                    let sprites = res.appendingPathComponent("Sprites", isDirectory: true)
                    if fm.fileExists(atPath: sprites.appendingPathComponent("sprites_manifest.json").path) {
                        return sprites
                    }
                }
            }
        }
        return nil
    }
}

private final class BundleAnchor {}
