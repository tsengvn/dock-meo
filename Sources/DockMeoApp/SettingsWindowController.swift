import AppKit
import DockMeoCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                if let iconImage = AppIconIllustrator.renderIcon(pixelSize: 128) {
                    Image(nsImage: NSImage(cgImage: iconImage, size: NSSize(width: 56, height: 56)))
                        .resizable()
                        .frame(width: 56, height: 56)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("DockMèo")
                        .font(.system(size: 20, weight: .bold))
                    Text("Mèo Mochi 2D vẽ tay (Style A) · Zero-TCC · macOS 14+")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(coordinator.statusCaption)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
                Spacer()
            }

            Divider()

            Form {
                Section("Ngoại hình") {
                    Picker("Giống mèo", selection: $coordinator.breed) {
                        ForEach(CatBreed.allCases) { b in
                            HStack(spacing: 8) {
                                BreedSwatchView(breed: b)
                                Text(b.displayName)
                            }
                            .tag(b)
                        }
                    }

                    Picker("Kích cỡ", selection: $coordinator.catSize) {
                        ForEach(CatSize.allCases) { sz in
                            Text("\(sz.displayName) (cao \(Int(sz.catHeight)) pt)").tag(sz)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Hành vi & Phím tắt") {
                    Picker("Chế độ động tác", selection: $coordinator.previewMode) {
                        ForEach(AnimationPreviewMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    Toggle("Hiện vùng Rìa Trống (Debug Overlay) — ⇧⌘D", isOn: $coordinator.showDebugOverlay)
                    Toggle("Tạm nghỉ / Ẩn mèo — ⇧⌘P", isOn: $coordinator.isPaused)
                    Toggle("Khởi động cùng macOS", isOn: Binding(
                        get: { coordinator.launchAtLogin },
                        set: { coordinator.setLaunchAtLogin($0) }
                    ))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            HStack {
                Text(coordinator.perchSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Gọi về Dock") { coordinator.returnToDock() }
                Button("Nhảy tìm rìa Window ngủ") { coordinator.jumpToWindowSleepSpot() }
            }
        }
        .padding(20)
        .frame(width: 480, height: 530)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

@MainActor
final class SettingsWindowController: NSWindowController {
    init(coordinator: AppCoordinator) {
        let host = NSHostingView(rootView: SettingsView(coordinator: coordinator))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 530),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Cài đặt DockMèo"
        window.contentView = host
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
