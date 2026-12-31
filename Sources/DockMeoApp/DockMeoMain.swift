import AppKit
import DockMeoCore
import SwiftUI

@main
struct DockMeoMain {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if let flagIdx = args.firstIndex(of: "--capture-verification-suite") {
            let outputDir: String
            if flagIdx + 1 < args.count {
                outputDir = args[flagIdx + 1]
            } else {
                outputDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                    .appendingPathComponent("VerificationCaptures")
                    .path
            }
            let app = NSApplication.shared
            app.setActivationPolicy(.prohibited)
            do {
                try VerificationSuiteRenderer.renderAll(to: URL(fileURLWithPath: outputDir))
                print("Verification suite written to: \(outputDir)")
                exit(0)
            } catch {
                fputs("Verification suite failed: \(error)\n", stderr)
                exit(1)
            }
        }
        DockMeoMenuBarApp.main()
    }
}

struct DockMeoMenuBarApp: App {
    @StateObject private var coordinator = AppCoordinator()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(coordinator: coordinator)
                .onAppear {
                    coordinator.startIfNeeded()
                }
        } label: {
            Image(nsImage: coordinator.menuBarIcon)
                .accessibilityLabel("DockMèo")
                .task {
                    coordinator.startIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)
    }
}
