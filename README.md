<p align="center">
  <img src="docs/screenshots/app-icon.png" alt="DockMèo app icon" width="110" />
</p>

<h1 align="center">DockMèo</h1>

<p align="center">
  A hand-drawn 2D Mochi cat companion that lives on your macOS Dock and window top edges.
</p>

## Download

[Download DockMèo v1.0.0 for macOS (macOS 14.0+)](https://github.com/tsengvn/dock-meo/releases/latest/download/DockMeo-macOS.zip)

1. Unzip the archive and drag `DockMeo.app` into `/Applications`.
2. This release is ad-hoc signed. If macOS blocks the first launch, clear the quarantine flag:
   ```sh
   xattr -cr /Applications/DockMeo.app
   ```
3. Open `DockMèo`. It runs from the Menu Bar and asks for zero permissions (no Screen Recording, no Accessibility).

## Screenshots

![DockMèo resting on a bottom Dock](docs/screenshots/bottom-dock.png)

![DockMèo on a vertical Dock top cap and window edges](docs/screenshots/vertical-dock-parkour.png)

![The 7 drawn animations](docs/screenshots/animations-7-clips.png)

![The 4 Mochi coats on light and dark backgrounds](docs/screenshots/style-a-breeds.png)

![Menu Bar popover and Settings window](docs/screenshots/menubar-and-settings.png)

## Features

- Four hand-drawn 2D Mochi coats (`Tam Thể Mochi`, `Mèo Cam Béo`, `Tuxedo Đen Trắng`, `Xám Tai Cụp`) in three sizes (`Nhỏ`, `Vừa`, `Bự`).
- Seven drawn animation clips: `Ngủ 1: Cuộn tròn`, `Ngủ 2: Bánh mì`, `Ngủ 3: Phơi bụng`, `Di chuyển` with firefly chase, `Ngồi`, `Liếm lông`, and a 5-phase `Nhảy`. Pet the cat for hearts or surprise it for a startled jump.
- Rests on bottom Docks and vertical Dock top caps, then hops onto uncovered window top edges. It stays out of window interiors and leaves clicks and drags alone.
- Lives in the Menu Bar with no Dock icon and no permissions. Open the popover to try animations under `Thử động tác`, open Settings with `⌘,`, toggle the empty-edge debug overlay with `⇧⌘D`, pause or hide the cat with `⇧⌘P`, or enable Launch at Login.

## Tiếng Việt

DockMèo là bé mèo 2D phong cách Mochi vẽ tay, sống ngay trên Dock và mép trên cửa sổ macOS. Ứng dụng nằm gọn trên thanh Menu Bar, không chiếm icon ở Dock và không cần cấp quyền Screen Recording hay Accessibility.

- 4 giống mèo (`Tam Thể Mochi`, `Mèo Cam Béo`, `Tuxedo Đen Trắng`, `Xám Tai Cụp`) với 3 kích cỡ (`Nhỏ`, `Vừa`, `Bự`).
- 7 động tác vẽ tay (`Ngủ 1: Cuộn tròn`, `Ngủ 2: Bánh mì`, `Ngủ 3: Phơi bụng`, `Di chuyển` đuổi đom đóm, `Ngồi`, `Liếm lông`, `Nhảy` 5 pha) cùng phản ứng thả tim khi vuốt ve và giật mình.
- Đậu trên Dock ngang, nắp trên của Dock dọc, và nhảy sang mép trên cửa sổ đang lộ ra mà không đi vào trong cửa sổ hay chặn thao tác chuột.
- Hỗ trợ `Thử động tác` ngay trong popover, phím tắt `⇧⌘D` (hiện vùng rìa trống), `⇧⌘P` (tạm nghỉ hoặc ẩn mèo), `⌘,` (cài đặt), và khởi động cùng macOS.

## Build from source

Requires macOS 14.0+ and Swift 6.

```sh
swift test
./Scripts/build_app.sh
```

The build script writes the app bundle to `dist/DockMeo.app` and verifies the ad-hoc signature.
