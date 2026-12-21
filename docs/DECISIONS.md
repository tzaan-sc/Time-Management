# Architecture Decision Records (ADR) — Personal Time OS

Các quyết định kiến trúc mặc định cho dự án. Những mục đánh dấu **Proposed (Default)** có thể đổi lại trước khi bắt tay code phần tương ứng.

---

## ADR-001: Feature-first Vertical Slices thay vì Layer-first Clean Architecture
- **Trạng thái:** Accepted
- **Bối cảnh:** Lộ trình v1 yêu cầu dựng toàn bộ tables → models → entities → repositories → ~30 UseCases → providers trước khi có UI đầu tiên (tới Phần 11), tạo rủi ro cao bỏ dở dự án.
- **Quyết định:** Chia module theo feature (`tasks`, `calendar`, `timer`, …), làm theo Vertical Slice hoàn chỉnh từ DB tới UI + test; bỏ UseCase pass-through.
- **Hệ quả:** Thấy app chạy ngay từ tuần 1; giảm ~40% code boilerplate; vẫn giữ được ranh giới rõ giữa Repository/Domain/UI.

## ADR-002: Khóa chính UUIDv7 + Soft Delete + UTC + `localDateKey`
- **Trạng thái:** Accepted
- **Bối cảnh:** Khóa chính `Int` auto-increment chắc chắn đụng độ khi 2 thiết bị tạo dữ liệu offline rồi đồng bộ lên PostgreSQL. Timestamp cục bộ làm gãy streak thói quen khi đổi múi giờ/DST.
- **Quyết định:**
  - Mọi bảng đồng bộ dùng **UUIDv7** (time-sortable, sinh phía client, `TEXT` 36 ký tự trong SQLite, `UUID` trong PostgreSQL).
  - Timestamp lưu **UTC epoch milliseconds** (`INTEGER` trong SQLite, `TIMESTAMPTZ` trên PostgreSQL, ISO-8601 UTC trên JSON wire).
  - Dữ liệu gắn với "ngày lịch người dùng" (`habit_entries`, `daily_reviews`) lưu thêm `local_date_key` (`YYYY-MM-DD`).
  - Xóa mềm bằng `deleted_at` (tombstone), không hard-delete trực tiếp.
- **Hệ quả:** Không cần migrate lại schema PK khi bước sang Phase 3 Sync.

## ADR-003: Backend Cloud mặc định là Java Spring Boot 4 + PostgreSQL
- **Trạng thái:** Proposed (Default)
- **Bối cảnh:** Kế hoạch ban đầu nhắm tới Java Spring Boot + PostgreSQL (máy hiện tại đã có Java 17, Maven 3.9.11, Docker 29.8.0). Spring Boot 4 hỗ trợ Java 17–25 (khuyến nghị JDK 21/25 LTS khi triển khai Phase 3).
- **Quyết định mặc định:** Giữ Spring Boot 4.x + PostgreSQL + Flyway + Testcontainers ở **Giai đoạn 3** (đưa lên **trước** Mobile).
- **Phương án thay thế nếu ưu tiên ra sản phẩm nhanh:** WebDAV E2EE (kiểu Super Productivity), LAN P2P (kiểu WHPH), hoặc Supabase. Có thể đổi lại khi bắt đầu Phase 3 vì client đã cách ly sau `SyncEngine`.

## ADR-004: Mobile-First (Android/iOS) trước, Desktop là bản mở rộng sau
- **Trạng thái:** Superseded by ADR-011
- **Ghi chú:** Quyết định cũ đặt Desktop trước → Cloud Sync → Mobile. Đã cập nhật sang **Mobile-First (Android/iOS)** theo định hướng sản phẩm của dự án.

## ADR-005: Ngôn ngữ giao diện song ngữ VI/EN qua `ARB`
- **Trạng thái:** Proposed (Default)
- **Bối cảnh:** Tài liệu dự án dùng song ngữ Việt/Anh; việc tách chuỗi sau khi viết xong hàng chục màn hình rất tốn công.
- **Quyết định mặc định:** Dùng `flutter_localizations` + file `app_vi.arb` (mặc định) và `app_en.arb` ngay từ Phase 1. Có thể khóa tạm 1 ngôn ngữ nếu muốn rút ngắn thêm MVP, nhưng vẫn không hardcode chuỗi hiển thị trong widget nếu dễ tránh.

## ADR-006: Đóng gói Windows bằng MSIX (sideload)
- **Trạng thái:** Deferred (khi làm Desktop companion)
- **Bối cảnh:** Dự án chuyển trọng tâm sang Mobile (Android/iOS) trước nên chưa cần Visual Studio C++ hay MSIX ở Phase 1–2. Khi triển khai bản Desktop Windows sau này, vẫn dùng `msix` sideload nếu cần đầy đủ Windows toast lifecycle (`cancel()`).

## ADR-007: Không dùng `sqlite3_flutter_libs` và `StateNotifier`
- **Trạng thái:** Accepted
- **Bối cảnh:** `sqlite3_flutter_libs` đã EOL (`0.6.0+eol`) khi `sqlite3` v3 chuyển sang native build hooks; `StateNotifier` đã chuyển sang `legacy.dart` trong Riverpod 3.
- **Quyết định:** Dùng `drift` + `drift_flutter` + `drift_dev`, và `flutter_riverpod` v3 với `Notifier` / `AsyncNotifier`.

## ADR-008: Timer dựa trên mốc thời gian thực UTC
- **Trạng thái:** Accepted
- **Bối cảnh:** Đếm lùi `remaining--` trong `Timer.periodic` bị lệch khi máy sleep, ứng dụng bị OS throttle/kill, hoặc mất điện.
- **Quyết định:** Lưu `active_timer_json` trong `local_state` theo `startedAtUtc` + `accumulatedPausedSeconds` và luôn tính lại thời gian từ đồng hồ thực.

## ADR-009: Tách `dueDate`, `scheduledStart/End` và `TimeEntry`
- **Trạng thái:** Accepted
- **Bối cảnh:** Dùng chung 1 trường `dueDate` không thể biểu diễn time-blocking và không đo được Planned vs Actual.
- **Quyết định:** Phân tách rõ hạn chót (`due_date`), khung giờ dự kiến (`scheduled_start`/`scheduled_end`), và thực tế thực hiện (`time_entries`, lưu theo **giây**).

## ADR-010: Tách `seed_key` cho danh mục mặc định
- **Trạng thái:** Accepted
- **Bối cảnh:** Hai thiết bị offline cùng tự seed 4 danh mục mặc định bằng UUID ngẫu nhiên sẽ sinh trùng lặp (`Study`, `Study`) khi gộp vào cùng tài khoản cloud.
- **Quyết định:** Gắn cột `seed_key` nullable (`study`, `work`, `personal`, `entertainment`) trên `categories` để bước Guest → Account merge ánh xạ/gộp gọn danh mục mặc định.

## ADR-011: Chiến lược Mobile-First (Android/iOS)
- **Trạng thái:** Accepted
- **Bối cảnh:** Người dùng xác nhận mục tiêu chính là **ứng dụng Mobile** (Android/iOS); máy dev đã có sẵn Android SDK 36.1.0 + AVD `Resizable_Experimental` + license đã chấp nhận.
- **Quyết định:** Ưu tiên Android/iOS làm nền tảng chính từ Phase 1 (`NavigationBar`, bottom sheets, touch-friendly, Home Widgets, Background Timer, Notifications). Giữ code responsive + `windows/`/`macos/` làm nền tảng mở rộng tùy chọn sau khi có Cloud Sync.
- **Hệ quả:** Không bắt buộc cài Visual Studio C++ Build Tools hay MSIX; chỉ cần bổ sung Android `cmdline-tools` trong SDK Manager (nếu chạy `flutter doctor --android-licenses`) để build/chạy trên emulator hoặc điện thoại Android.
