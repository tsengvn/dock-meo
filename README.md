# DockMèo

Hand-painted 2D Mochi kittens that live on your macOS Dock, window top edges, and open pockets along the Menu Bar.

## Download

[Download DockMèo v2.0.0 for macOS (macOS 14.0+)](https://github.com/tsengvn/dock-meo/releases/latest/download/DockMeo-macOS.zip)

1. Unzip the archive and drag `DockMeo.app` into `/Applications`.
2. This release uses an ad-hoc signature. If macOS blocks the first launch, clear the quarantine flag:
   ```sh
   xattr -cr /Applications/DockMeo.app
   ```
3. Open DockMèo. It stays in the Menu Bar with no Dock icon and asks for zero macOS permissions (no Screen Recording, no Accessibility).

## Screenshots

![Four hand-painted v2 poses on dark and light backgrounds](docs/screenshots/01-v2-vs-reference-4x-crops.png)

![Posture transition chain from sleep to wake, sit, crouch, jump, land, and lie down](docs/screenshots/02-transition-chain-strip.png)

![Three-tap drowsy wake sequence with ear twitch, paw over nose, and yawn](docs/screenshots/03-three-tap-drowsy-wake-strip.png)

![Kitten resting in an empty Menu Bar pocket and perched on a vertical Dock cap](docs/screenshots/04-menubar-window-top-scene.png)

![All four breeds on dark and light backgrounds](docs/screenshots/05-four-breeds-dark-and-light-4x.png)

![Menu Bar popover, Settings window, and app icon](docs/screenshots/06-menubar-popover-settings-and-appicon.png)

## What is new in v2.0.0

- Hand-painted watercolor-gouache baby Mochi kittens replace the v1 vector drawings. Choose from four breeds (`Tam Thể Mochi`, `Mèo Cam Béo`, `Tuxedo Đen Trắng`, `Xám Tai Cụp`) in three sizes (`Nhỏ`, `Vừa`, `Bự`).
- Posture transitions connect naturally. A sleeping cat yawns and stretches before sitting up to walk or jump, then curls back down to rest. Jumps play cleanly in mid-air with no trajectory lines or target rings.
- The cat perches in empty pockets along the System Menu Bar, on top of horizontal or vertical Docks, and along open window top edges. It stays out of window content and lets clicks pass through everywhere outside the cat.
- Sleeping cats wake in three quick taps: an ear twitch (`"ưm..."`), a paw over the nose (`"5p nữa..."`), and a full yawn with hearts.
- Controls live in the Menu Bar popover and Settings window: switch breeds or sizes, test poses under `Thử động tác`, send the cat back to the Dock or up to a Menu Bar pocket, toggle the empty-edge overlay (`⇧⌘D`), pause or hide the cat (`⇧⌘P`), open Settings (`⌘,`), or turn on Launch at Login.

## Tiếng Việt

DockMèo là bé mèo Mochi 2D vẽ tay bằng màu nước gouache, sống ngay trên thanh Dock, mép trên cửa sổ và các khoảng trống trên thanh Menu Bar của macOS. Ứng dụng nằm gọn trên Menu Bar, không chiếm icon ở Dock và không xin quyền Screen Recording hay Accessibility.

[Tải DockMèo v2.0.0 cho macOS (macOS 14.0+)](https://github.com/tsengvn/dock-meo/releases/latest/download/DockMeo-macOS.zip)

1. Giải nén và kéo `DockMeo.app` vào `/Applications`.
2. Bản phát hành này ký ad-hoc. Nếu macOS chặn lần mở đầu, chạy lệnh sau:
   ```sh
   xattr -cr /Applications/DockMeo.app
   ```
3. Mở DockMèo để mèo xuất hiện trên Dock và thanh Menu Bar.

Điểm mới ở bản v2.0.0:

- Tranh vẽ tay màu nước gouache cho 4 giống mèo (`Tam Thể Mochi`, `Mèo Cam Béo`, `Tuxedo Đen Trắng`, `Xám Tai Cụp`) với 3 kích cỡ (`Nhỏ`, `Vừa`, `Bự`).
- Chuyển tư thế nối tiếp tự nhiên: mèo ngáp vươn vai trước khi ngồi dậy đi hoặc nhảy, rồi tự cuộn tròn nằm ngủ lại. Khi nhảy không còn đường quỹ đạo hay vòng đích.
- Đậu vào khoảng trống an toàn trên thanh Menu Bar, bên cạnh Dock ngang, nắp trên của Dock dọc và mép trên cửa sổ đang lộ ra. Mèo không đi vào nội dung cửa sổ và không chặn thao tác chuột.
- Chạm 3 lần để đánh thức mèo đang ngủ: lần đầu rung tai (`"ưm..."`), lần hai che mũi (`"5p nữa..."`), lần ba ngáp vươn vai và thả tim.
- Popover trên Menu Bar và cửa sổ Cài đặt cho phép đổi giống, chỉnh cỡ, thử động tác ở `Thử động tác`, gọi mèo về Dock hoặc nhảy lên Menu Bar, bật vùng rìa trống bằng `⇧⌘D`, tạm nghỉ hoặc ẩn mèo bằng `⇧⌘P`, mở Cài đặt bằng `⌘,`, và bật khởi động cùng macOS.

## Build from source

Requires macOS 14.0+ and Swift 6.

```sh
swift test
./Scripts/build_app.sh
```

The build script writes the app bundle to `dist/DockMeo.app` and verifies the ad-hoc signature.
