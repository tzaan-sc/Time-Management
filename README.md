# Personal Time OS

Ứng dụng quản lý thời gian cá nhân theo hướng **local-first**, **offline-first**, xây dựng theo từng vertical slice từ **Desktop MVP → Smart Time OS → Cloud Sync → Mobile**.

> **Trạng thái hiện tại (2026-12-21):** Đã hoàn thành **phần lõi Phase 1 MVP** bằng Flutter **3.50.3** (`Dart 3.14.3`) — 5 màn hình hoạt động đầy đủ trên Drift/SQLite sync-ready (`Today`, `Tasks & Inbox`, `Timeline`, `Focus Timer`, `Settings & Backup`), **22/22 unit & widget tests passed**, `flutter analyze` sạch và CI GitHub Actions đã cấu hình. Còn lại phần plugin native Windows (tray, hotkey, toast MSIX, audio, `.exe` release) đang chờ bật **Windows Developer Mode** và cài **Visual Studio 2022 C++ Build Tools**.

---

## Tính năng đã hoàn thành (Core MVP)

- **Drift DB v1 Sync-Ready:** UUIDv7, UTC epoch ms, soft-delete tombstones (`deletedAt`), `syncStatus`, `userId` nullable, `seedKey` chống trùng 4 danh mục mặc định, foreign keys ON, WAL mode, CHECK constraint `scheduled_end > scheduled_start`.
- **Responsive App Shell (`go_router` `StatefulShellRoute`):** `NavigationRail` mở rộng (`≥ 960px`), thu gọn (`600–959px`), `NavigationBar` đáy (`< 600px`), Material 3 Light/Dark/System theme lưu bền vững.
- **Tasks & Universal Inbox:** Quick Capture (`Enter`), CRUD Tasks & Categories, tách rõ `dueDate` vs `scheduledStart/End`, 5 views (`Inbox`/`Today`/`Upcoming`/`All`/`Completed`), search/filter/sort, banner xử lý Overdue hàng loạt, Snackbar Undo, phím tắt `Ctrl+F` / `Ctrl+N`.
- **UTC Focus Timer & Pomodoro:** Tính thời gian từ mốc UTC thực (không trôi giờ khi máy sleep/throttle), Stopwatch/Pomodoro/Short/Long Break, Quick Focus, phục hồi phiên sau crash/restart qua `local_state`, cảnh báo phiên quá dài (> 3h), lịch sử phiên + nhập tay + Undo.
- **Calendar Time-Blocking:** Mini-calendar `table_calendar` có dấu chấm ngày có task, Day Hourly Timeline, kéo-thả task vào khung giờ, overlay thời gian thực tế (`TimeEntry`), thanh cảnh báo quá tải ngày và cảnh báo mềm block trùng giờ.
- **Today Dashboard & Backup:** 3 KPI chính, banner timer đang chạy, checklist Today, biểu đồ cột 7 ngày (`fl_chart`), phân bố thời gian theo Category, Settings (`app_settings`), Export/Import JSON có `schemaVersion`, Export CSV chuẩn RFC 4180, xóa dữ liệu xác nhận 2 bước.

---

## Tài liệu dự án

| Tệp | Nội dung |
| :--- | :--- |
| [ROADMAP.txt](ROADMAP.txt) | Lộ trình phát triển v2.0 theo 6 giai đoạn (0 → 5) và tiến độ thực tế |
| [FEATURES.txt](FEATURES.txt) | Danh sách tính năng v2.0 đồng bộ hoàn toàn với lộ trình |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Kiến trúc Feature-first, Riverpod 3, Drift, Timer UTC engine, lưu ý Windows |
| [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Hợp đồng schema 1-1 SQLite/Drift ↔ PostgreSQL (UUIDv7, UTC, tombstone, `sync_seq`) |
| [docs/SYNC_PROTOCOL.md](docs/SYNC_PROTOCOL.md) | Giao thức Push/Pull delta, xử lý xung đột & luồng gộp Guest → Account |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Các ADR (Architecture Decision Records) |

---

## Lệnh phát triển & Lưu ý quan trọng (Windows)

```powershell
# Codegen Drift (bắt buộc dùng --force-jit nếu đường dẫn chứa ký tự Unicode như "chưa làm")
dart run build_runner build --force-jit

# Format, analyze & test
dart format lib test
flutter analyze
flutter test
```

### Lưu ý kỹ thuật trên Flutter 3.50.3 / Windows
- `build_runner 2.17+` đã bỏ cờ `--delete-conflicting-outputs`; trên thư mục có dấu tiếng Việt, AOT compiler của `build_runner` lỗi ghi path → dùng **`--force-jit`**.
- Template Flutter 3.50.3 dùng `package:material_ui/material_ui.dart`; riêng `table_calendar 3.3.0` còn dùng `InkWell` cổ điển (`package:flutter/material.dart`) nên đã được bọc `legacy_material.Material(type: transparency)` tại `lib/features/calendar/presentation/calendar_page.dart`.
- **Để build Windows `.exe` / MSIX (có plugins):**
  1. Bật **Developer Mode** trên Windows: `start ms-settings:developers`
  2. Cài **Visual Studio 2022 Build Tools** (hoặc Community) với workload **"Desktop development with C++"** (yêu cầu quyền Admin).
  3. *(Tùy chọn Android)*: cài `cmdline-tools` qua Android Studio SDK Manager rồi chạy `flutter doctor --android-licenses`.
