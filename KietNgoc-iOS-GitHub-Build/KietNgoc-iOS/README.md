# Kiệt ❤️ Ngọc — Native iOS app

Ứng dụng UIKit + WKWebView, target iOS 14.0 trở lên. Màn hình chính có hai mục mở website độc lập:

1. `https://kietlovengoc.github.io/Iloveyou/`
2. `https://kietyeungoc.lovable.app/`

## Cấu trúc

- `KietNgoc.xcodeproj` — project Xcode.
- `KietNgoc/` — Swift source, Info.plist, Launch Screen và Assets.
- `KietNgoc/Assets.xcassets/CouplePhoto.imageset/couple-photo.jpg` — ảnh người dùng đã tải lên, giữ nguyên tỷ lệ ảnh gốc.
- `KietNgoc/Assets.xcassets/AppIcon.appiconset/` — bộ App Icon được tạo từ ảnh đó.
- `Scripts/prepare_assets.sh` — tạo lại các kích thước App Icon từ ảnh đã nhúng (không cần tải ảnh từ Internet).
- `Scripts/build_ipa.sh` — archive và export IPA trên macOS khi Xcode + signing team đã sẵn sàng.

## Ảnh ứng dụng

Ảnh được nhúng trực tiếp trong project. Ảnh dọc gốc được dùng cho Launch Screen; icon sử dụng bản crop vuông ở giữa ảnh. Không cần tải ảnh Catbox nữa.

## Mở và chạy bằng Xcode

1. Giải nén ZIP trên máy Mac có Xcode.
2. Mở `KietNgoc.xcodeproj`.
3. Chọn target **KietNgoc** → **Signing & Capabilities**.
4. Chọn Team (Apple ID/Apple Developer) và kiểm tra Bundle Identifier: `com.kietlovengoc.loveapp`. Nếu ID đã được dùng, đổi sang ID riêng của bạn.
5. Chọn iPhone chạy iOS 14 trở lên hoặc iOS Simulator để thử giao diện.
6. Chọn **Product → Build** hoặc nhấn `⌘B`.

Ứng dụng cần Internet để tải hai website. Native shell có thể mở, nhưng nội dung website không hoạt động ngoại tuyến.

## Xuất IPA trên Mac

Với Xcode được cài và tài khoản Apple đã đăng nhập, lấy Team ID trong Xcode → Settings → Accounts → chọn tài khoản/team. Sau đó chạy:

```bash
TEAM_ID=YOUR_TEAM_ID ./Scripts/build_ipa.sh
```

Script sẽ archive Release và thử export development IPA vào `build/ipa/`. Thành công phụ thuộc việc Apple ID/team có quyền ký, provisioning profile hợp lệ và kiểu phân phối được hỗ trợ. Tài khoản miễn phí thường dùng profile phát triển có thời hạn ngắn; cần cài lại/ký lại định kỳ theo giới hạn Apple.

## Giới hạn đã biết

- Chưa thể build, chạy Simulator, ký hoặc xuất IPA trong môi trường này: không có Xcode/macOS và chứng chỉ Apple.
- Chưa xác nhận tương thích thực tế trên iOS 14/16 cho đến khi chạy trên thiết bị hoặc Simulator tương ứng.
- Một WKWebView được tái sử dụng để giảm footprint bộ nhớ. Khi đổi website, ứng dụng lưu URL và vị trí cuộn, rồi tải lại website còn lại.
- Hai website là nội dung online độc lập; video/âm thanh phụ thuộc website và chính sách autoplay của iOS.
- Liên kết HTTPS ngoài hai host chính được mở bằng Safari View Controller; `tel:`, `mailto:` và `sms:` được chuyển cho iOS.

## Yêu cầu kỹ thuật

- Swift 5, UIKit, WebKit, SafariServices, Network.
- Minimum Deployment Target: iOS 14.0.
- Bundle Identifier mặc định: `com.kietlovengoc.loveapp`.

## Build IPA online from Windows using GitHub Actions

This repository includes `.github/workflows/build-unsigned-ipa.yml`. It uses a GitHub-hosted macOS runner to compile the app and package an **unsigned IPA**. It does not require putting Apple credentials or certificates into GitHub.

1. Create a new GitHub repository (Public or Private) and upload the contents of this `KietNgoc-iOS` folder to the repository root. The `.github` folder must also be uploaded.
2. Open the repository on GitHub, select **Actions**, and enable workflows if GitHub asks.
3. Select **Build unsigned IPA for Sideloadly** → **Run workflow** → **Run workflow**.
4. Wait for the run to finish with a green check. Open that run, find **Artifacts**, and download `KietNgoc-unsigned-IPA`. Extract the downloaded artifact ZIP to get `KietNgoc-unsigned.ipa`.
5. On Windows, install Sideloadly from https://sideloadly.io/ and connect the iPhone by USB. Drag `KietNgoc-unsigned.ipa` into Sideloadly, enter the Apple ID used for signing, then press Start. Use an app-specific password if Sideloadly requests one.
6. On iPhone, if prompted, enable Developer Mode (iOS 16+) under Settings → Privacy & Security → Developer Mode, restart, then trust the developer profile under Settings → General → VPN & Device Management. Exact labels can vary by iOS version.

Important:
- The GitHub artifact is deliberately **unsigned**. It is not directly installable until Sideloadly signs it.
- With a free Apple account, sideloaded apps generally need refreshing/re-signing every 7 days and are subject to Apple's device/app limits. A paid Apple Developer membership has different signing options.
- Never add your Apple ID password, certificates, or private keys to repository files or public GitHub secrets for this unsigned workflow.
- GitHub-hosted macOS minutes and artifact availability depend on your GitHub account limits.
- This workflow proves that the source compiles only if the run succeeds; it does not replace testing on a physical iPhone.
