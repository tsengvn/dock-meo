import DockMeoCore
import SwiftUI

struct BreedSwatchView: View {
    let breed: CatBreed

    var body: some View {
        let pal = MochiPalette.palette(for: breed)
        ZStack {
            Circle()
                .fill(Color(cgColor: pal.base.cgColor))
            if breed == .calico {
                Circle()
                    .trim(from: 0.0, to: 0.35)
                    .fill(Color(cgColor: pal.patchA.cgColor))
                    .rotationEffect(.degrees(-40))
                Circle()
                    .trim(from: 0.52, to: 0.85)
                    .fill(Color(cgColor: pal.patchB.cgColor))
                    .rotationEffect(.degrees(-20))
            } else if breed == .ginger {
                Rectangle()
                    .fill(Color(cgColor: pal.patchA.cgColor))
                    .frame(width: 14, height: 3)
                    .offset(y: -3)
                Rectangle()
                    .fill(Color(cgColor: pal.patchA.cgColor))
                    .frame(width: 14, height: 2.5)
                    .offset(y: 3)
            } else if breed == .tuxedo {
                Circle()
                    .trim(from: 0.0, to: 0.45)
                    .fill(Color(cgColor: pal.belly.cgColor))
                    .rotationEffect(.degrees(15))
            } else {
                Circle()
                    .trim(from: 0.0, to: 0.4)
                    .fill(Color(cgColor: pal.belly.cgColor))
                    .rotationEffect(.degrees(20))
            }
        }
        .frame(width: 16, height: 16)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color(cgColor: pal.ink.cgColor).opacity(0.65), lineWidth: 1.2))
    }
}

struct MenuBarPopoverView: View {
    @ObservedObject var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(nsImage: coordinator.menuBarIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(.primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("DockMèo v2 · Mochi 2D")
                        .font(.system(size: 13.5, weight: .bold))
                    Text(coordinator.statusCaption)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("GIỐNG MÈO")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(CatBreed.allCases) { item in
                        Button {
                            coordinator.breed = item
                        } label: {
                            HStack(spacing: 6) {
                                BreedSwatchView(breed: item)
                                Text(item.shortName)
                                    .font(.system(size: 11.5, weight: .medium))
                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(coordinator.breed == item ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7)
                                    .stroke(coordinator.breed == item ? Color.accentColor : Color.primary.opacity(0.10), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("KÍCH CỠ")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Picker("Kích cỡ", selection: $coordinator.catSize) {
                    ForEach(CatSize.allCases) { sz in
                        Text(sz.displayName).tag(sz)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("THỬ ĐỘNG TÁC")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    ForEach(AnimationPreviewMode.allCases) { mode in
                        Button {
                            coordinator.previewMode = mode
                        } label: {
                            Text(mode.displayName)
                                .font(.system(size: 11, weight: .medium))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(coordinator.previewMode == mode ? Color.pink.opacity(0.24) : Color.primary.opacity(0.06))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(coordinator.previewMode == mode ? Color.pink.opacity(0.7) : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        coordinator.returnToDock()
                    } label: {
                        Text("Gọi về Dock")
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)

                    Button {
                        coordinator.jumpToMenuBarPocket()
                    } label: {
                        Text("Nhảy khe Menu Bar")
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                }

                Button {
                    coordinator.putToSleepForTapWake()
                } label: {
                    Text("Cho ngủ (tap 3 lần để đánh thức)")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)

                Toggle(isOn: $coordinator.showDebugOverlay) {
                    HStack {
                        Text("Hiện vùng Rìa Trống (Debug Overlay)")
                            .font(.system(size: 11.5))
                        Spacer()
                        Text("⇧⌘D")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: $coordinator.isPaused) {
                    HStack {
                        Text("Tạm nghỉ / Ẩn mèo")
                            .font(.system(size: 11.5))
                        Spacer()
                        Text("⇧⌘P")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.checkbox)

                Toggle(isOn: Binding(
                    get: { coordinator.launchAtLogin },
                    set: { coordinator.setLaunchAtLogin($0) }
                )) {
                    HStack {
                        Text("Khởi động cùng macOS")
                            .font(.system(size: 11.5))
                        Spacer()
                    }
                }
                .toggleStyle(.checkbox)

                if let err = coordinator.launchAtLoginError {
                    Text(err)
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(coordinator.perchSummary)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(1)

                HStack {
                    Button("Cài đặt…") {
                        coordinator.openSettings()
                    }
                    .keyboardShortcut(",", modifiers: .command)
                    .controlSize(.small)

                    Spacer()

                    Button("Thoát DockMèo") {
                        coordinator.shutdown()
                        NSApp.terminate(nil)
                    }
                    .keyboardShortcut("q", modifiers: .command)
                    .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(width: 352)
    }
}
