# Personal Time OS

Ứng dụng quản lý thời gian cá nhân theo hướng **local-first**, **offline-first**, xây dựng theo từng vertical slice từ **Desktop MVP → Smart Time OS → Cloud Sync → Mobile**.

> **Trạng thái hiện tại:** Đang ở **Giai đoạn 0 (Foundation & Specs)** — đã hoàn tất kiểm toán lộ trình v2.0, đồng bộ danh sách tính năng, đặc tả kiến trúc, database schema sync-ready và giao thức đồng bộ. Chưa khởi tạo source code Flutter (cần cài Flutter SDK và Visual Studio C++ workload trên máy phát triển).

---

## Tài liệu dự án

| Tệp | Nội dung |
| :--- | :--- |
| [ROADMAP.txt](ROADMAP.txt) | Lộ trình phát triển v2.0 theo 6 giai đoạn (0 → 5) và Definition of Done |
| [FEATURES.txt](FEATURES.txt) | Danh sách tính năng v2.0 đồng bộ hoàn toàn với lộ trình |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Kiến trúc Feature-first, Riverpod 3, Drift, Timer UTC engine, lưu ý Windows |
| [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Hợp đồng schema 1-1 SQLite/Drift ↔ PostgreSQL (UUIDv7, UTC, tombstone, `sync_seq`) |
| [docs/SYNC_PROTOCOL.md](docs/SYNC_PROTOCOL.md) | Giao thức Push/Pull delta, xử lý xung đột & luồng gộp Guest → Account |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Các ADR (Architecture Decision Records) mặc định & phương án thay thế |

---

## Tech Stack (v2.0)

- **Client (Phase 1–2, 4):** Flutter + Dart 3, Riverpod 3 (`Notifier` / `AsyncNotifier`), Drift + `drift_flutter` (SQLite, không dùng `sqlite3_flutter_libs`), `go_router`, `uuid` (v7), `intl`, `fl_chart`, `table_calendar` + timeline grid.
- **Desktop Polish (Windows/macOS):** `window_manager`, `tray_manager`, `hotkey_manager`, `audioplayers`, `flutter_local_notifications` v23+, `msix`.
- **Cloud Sync Backend (Phase 3):** Java 21/25 LTS (tương thích 17+), Spring Boot 4.x, PostgreSQL, Flyway, Docker Compose, Testcontainers, `dio` + `flutter_secure_storage`.

---

## Cài đặt môi trường Windows (trước khi chạy `flutter create`)

Kiểm tra nhanh môi trường hiện tại:

- ✅ Đã có sẵn: **Git**, **Java 17 LTS**, **Maven 3.9.11**, **Docker 29.8.0**, **Android SDK**.
- ❌ Còn thiếu để build Desktop Windows:
  1. **Flutter SDK**: cài bản stable và thêm `...\flutter\bin` vào `PATH`, sau đó chạy `flutter doctor -v`.
  2. **Visual Studio 2022 Community / Build Tools**: chọn workload **"Desktop development with C++"** (MSVC compiler).
  3. *(Tùy chọn cho Phase 3)*: nâng cấp lên **JDK 21 hoặc 25 LTS** (Spring Boot 4 vẫn chạy được trên JDK 17 nhưng khuyến nghị LTS mới hơn).

Các bước tiếp theo sau khi cài đủ công cụ:

```powershell
# 1. Xác nhận môi trường
flutter doctor -v

# 2. Khởi tạo dự án Flutter tại thư mục hiện tại (hoặc nhánh riêng)
flutter create --platforms=windows,macos .

# 3. Cài dependencies lõi (để Dart solver chọn bản tương thích SDK)
flutter pub add flutter_riverpod go_router drift drift_flutter uuid intl path_provider path
flutter pub add -d drift_dev build_runner

# 4. Chạy thử bản Windows
flutter run -d windows
```

---

## Lộ trình tóm tắt

1. **Phase 0:** Đặc tả, ADR, `.gitignore`, cài môi trường, Windows spikes & CI.
2. **Phase 1 — Desktop MVP:** Inbox/Tasks, Timeline Time-blocking, Focus Timer UTC bền vững, Daily Summary, Backup JSON/CSV + dogfooding 1–2 tuần.
3. **Phase 2 — Smart Time OS:** Subtasks, Tags, Recurrence, Time Estimation vs Actual, Daily Planning & Shutdown, Habits (`localDateKey`), Goals, Reminders + Snooze, SQL Analytics.
4. **Phase 3 — Cloud Sync:** Spring Boot 4 + PostgreSQL + Flyway + Delta Push/Pull (`sync_seq`) trước khi lên Mobile.
5. **Phase 4 — Mobile (Android/iOS):** Responsive UI, Home Widgets, Background Timer, Sync nền.
6. **Phase 5 — Intelligence (tùy chọn):** `.ics`/Google Calendar, Auto time-tracking opt-in, Offline NLP, LLM opt-in.
