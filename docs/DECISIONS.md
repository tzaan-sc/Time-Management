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

## ADR-004: Đồng bộ trước Mobile (Phase 3 → Phase 4)
- **Trạng thái:** Accepted
- **Bối cảnh:** Nếu làm Mobile trước khi có Sync, người dùng có 2 app hoàn toàn cô lập dữ liệu trên laptop và điện thoại.
- **Quyết định:** Hoàn tất Cloud Sync (Phase 3) trước khi phát hành Mobile (Phase 4).

## ADR-005: Ngôn ngữ giao diện song ngữ VI/EN qua `ARB`
- **Trạng thái:** Proposed (Default)
- **Bối cảnh:** Tài liệu dự án dùng song ngữ Việt/Anh; việc tách chuỗi sau khi viết xong hàng chục màn hình rất tốn công.
- **Quyết định mặc định:** Dùng `flutter_localizations` + file `app_vi.arb` (mặc định) và `app_en.arb` ngay từ Phase 1. Có thể khóa tạm 1 ngôn ngữ nếu muốn rút ngắn thêm MVP, nhưng vẫn không hardcode chuỗi hiển thị trong widget nếu dễ tránh.

## ADR-006: Đóng gói Windows bằng MSIX (sideload) là bản chính
- **Trạng thái:** Proposed (Default)
- **Bối cảnh:** Trên Windows, `flutter_local_notifications` cần Package Identity (MSIX) để `cancel()` và `getActiveNotifications()` hoạt động đúng.
- **Quyết định mặc định:** Dùng gói `msix` (sideload, không bắt buộc lên Microsoft Store) làm kênh phát hành Windows chính. Tùy chọn thêm installer `.exe` rời (Inno Setup) khi cần chia sẻ nhanh, ghi chú rõ giới hạn thông báo.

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
