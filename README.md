# Personal Time OS

Ứng dụng quản lý thời gian cá nhân **Mobile-First (Android / iOS)** theo hướng **local-first**, **offline-first**, xây dựng bằng **Flutter 3.50.3** (`Dart 3.14.3`) theo từng vertical slice (vẫn hỗ trợ responsive tablet/desktop).

> **Trạng thái hiện tại (2026-12-21):** Đã hoàn thành **phần lõi Phase 1 MVP** — 5 màn hình tối ưu cho điện thoại (`Today`, `Tasks & Inbox`, `Timeline`, `Focus Timer`, `Settings & Backup`) trên Drift/SQLite sync-ready, đã bật `android/` và `ios/` (tên hiển thị: `Personal Time OS`), pass **22/22 unit & widget tests** (gồm test kích thước điện thoại `390×844`), `flutter analyze` sạch và CI GitHub Actions đã cấu hình.

---

## Tính năng đã hoàn thành (Core Mobile MVP)

- **Drift DB v1 Sync-Ready:** UUIDv7, UTC epoch ms, soft-delete tombstones (`deletedAt`), `syncStatus`, `userId` nullable, `seedKey` chống trùng 4 danh mục mặc định, foreign keys ON, WAL mode, CHECK constraint `scheduled_end > scheduled_start`.
- **Mobile-first Responsive Shell (`go_router` `StatefulShellRoute`):** `NavigationBar` đáy màn hình trên điện thoại (`< 600px`), `NavigationRail` tự mở rộng trên tablet/desktop. Material 3 Light/Dark/System theme lưu bền vững.
- **Tasks & Universal Inbox:** Quick Capture (`Enter`), CRUD Tasks & Categories, tách rõ `dueDate` vs `scheduledStart/End`, 5 views (`Inbox`/`Today`/`Upcoming`/`All`/`Completed`), search/filter/sort, banner xử lý Overdue hàng loạt, Snackbar Undo.
- **UTC Focus Timer & Pomodoro:** Tính thời gian từ mốc UTC thực (không trôi giờ khi app bị tắt/kill hoặc máy sleep), Stopwatch/Pomodoro/Short/Long Break, Quick Focus, phục hồi phiên qua `local_state`, cảnh báo phiên quá dài (> 3h), lịch sử phiên + nhập tay + Undo.
- **Calendar Time-Blocking:** Day Hourly Timeline tối ưu màn hình dọc, bottom sheet **Chọn ngày** (`table_calendar`) & bottom sheet **Unscheduled tasks**, overlay thời gian thực tế (`TimeEntry`), thanh cảnh báo quá tải ngày và cảnh báo mềm block trùng giờ.
- **Today Dashboard & Backup:** 3 KPI chính, banner timer đang chạy, checklist Today, biểu đồ cột 7 ngày (`fl_chart`), phân bố thời gian theo Category, Settings (`app_settings`), Export/Import JSON có `schemaVersion`, Export CSV chuẩn RFC 4180, xóa dữ liệu xác nhận 2 bước.

---

## Chạy thử trên Android (máy hiện tại)

**KHÔNG cần cài Visual Studio C++** (chỉ cần cho Desktop Windows). Máy đã có sẵn:
- ✅ **Flutter 3.50.3** (`D:\flutter`, đã thêm vào User `PATH`).
- ✅ **Android SDK 36.1.0**, **Android Emulator** (`Resizable_Experimental`) và **Android license** đã chấp nhận.

Các bước chạy trên điện thoại ảo / điện thoại thật:

```powershell
# 1. Mở terminal mới rồi kiểm tra thiết bị
flutter doctor -v
flutter emulators

# 2. Mở emulator có sẵn (hoặc cắm điện thoại Android đã bật USB Debugging)
flutter emulators --launch Resizable_Experimental

# 3. Chạy app
flutter run
```

*(Nếu `flutter doctor` báo thiếu `cmdline-tools`, mở Android Studio → SDK Manager → tab SDK Tools → tick **Android SDK Command-line Tools (latest)** → Apply. Nếu đường dẫn có dấu tiếng Việt `chưa làm` gây lỗi Gradle/CMake khi build Android, đổi tên folder cha sang không dấu như `chua-lam`.)*

---

## Lệnh phát triển

```powershell
# Codegen Drift (dùng --force-jit nếu thư mục có dấu tiếng Việt)
dart run build_runner build --force-jit

# Format, analyze & test
dart format lib test
flutter analyze
flutter test
```

## Tài liệu dự án

| Tệp | Nội dung |
| :--- | :--- |
| [ROADMAP.txt](ROADMAP.txt) | Lộ trình phát triển v2.0 (Mobile-First, 6 giai đoạn 0 → 5) |
| [FEATURES.txt](FEATURES.txt) | Danh sách tính năng v2.0 |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Kiến trúc Feature-first, Riverpod 3, Drift, Timer UTC engine |
| [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Hợp đồng schema 1-1 SQLite/Drift ↔ PostgreSQL |
| [docs/SYNC_PROTOCOL.md](docs/SYNC_PROTOCOL.md) | Giao thức Push/Pull delta, xử lý xung đột & gộp Guest → Account |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Các ADR (đã cập nhật ADR-011: Mobile-First) |
