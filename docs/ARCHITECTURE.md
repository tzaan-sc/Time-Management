# Kiến trúc hệ thống — Personal Time OS

Tài liệu này mô tả kiến trúc thực dụng cho **Personal Time OS** (Flutter + Drift + Riverpod 3, mở rộng sang Spring Boot 4 + PostgreSQL ở Giai đoạn 3).

---

## 1. Nguyên tắc thiết kế

1. **Feature-first + Vertical Slice**: Tổ chức code theo từng tính năng (`tasks`, `calendar`, `timer`, …). Làm xong một tính năng đầu-cuối (DB → Repo → State → UI → Test) trước khi mở tính năng kế tiếp.
2. **Local-first (Single Source of Truth = SQLite)**: Giao diện **chỉ** đọc reactive streams từ Drift/SQLite (độ trễ ~0ms, chạy offline 100%). Mạng chỉ là kênh đồng bộ nền.
3. **Không lạm dụng abstraction**:
   - Không nhân đôi `Row` + `Model` + `Entity` khi logic chưa đòi hỏi. Dùng Drift data class hoặc domain model gọn (Dart 3 `sealed` / `freezed`).
   - Gọi Repository trực tiếp cho CRUD đơn giản. Chỉ tạo Domain Service / UseCase khi có logic điều phối đa bước hoặc transaction (vd: `CompleteTaskAndAdvanceRecurrence`, `CompleteTaskAndUpdateGoal`, `StartFocusSession`, `ComputeHabitStreak`).
4. **Sync-ready từ Ngày 1**: Dùng UUIDv7, UTC epoch ms, `localDateKey` (`YYYY-MM-DD`), soft delete (`deletedAt`), `syncStatus`, và `userId` nullable trên mọi bảng đồng bộ.

---

## 2. Sơ đồ luồng dữ liệu

### Giai đoạn 1–2 (Offline-only)

```text
Flutter UI (Widgets / Pages)
        │  ref.watch / ref.read
        ▼
Riverpod 3 (Notifier / AsyncNotifier / StreamProvider)
        │
        ▼
Domain Services (chỉ khi có business orchestration)
        │
        ▼
Repository (CRUD + query filtering + soft delete)
        │
        ▼
Drift Database (SQLite, WAL mode, FK ON)
```

### Giai đoạn 3–4 (Local-first + Cloud Sync)

```text
Flutter UI ──► Riverpod 3 ──► Repository ──► Drift (SQLite)  ◄── Single Source of Truth
                                                  ▲
                                                  │ push pending / apply delta (marked synced)
                                                  ▼
                                             SyncEngine (Outbox / Backoff / Conflict log)
                                                  ▲
                                                  │ HTTPS JSON (Dio + JWT mutex refresh)
                                                  ▼
                                        Spring Boot 4 API (Java 21/25 LTS)
                                                  │
                                                  ▼
                                        PostgreSQL (Flyway + sync_seq cursor)
```

---

## 3. Cấu trúc thư mục Flutter (`lib/`)

```text
lib/
├── core/
│   ├── constants/        # app constants, enums (Priority, TaskStatus, EntryType)
│   ├── database/         # app_database.dart, tables/, migrations/, seed_data.dart
│   ├── errors/           # AppFailure sealed class, local rotating logger
│   ├── l10n/             # ARB localization files (vi, en)
│   ├── routing/          # app_router.dart (go_router ShellRoute)
│   ├── services/         # notification, tray, window, hotkey, audio, backup, clock
│   ├── theme/            # Material 3 light/dark theme, tokens, typography
│   └── utils/            # date_utils (UTC ↔ local, localDateKey), duration_formatter
├── features/
│   ├── dashboard/        # Today command view + daily KPIs
│   ├── tasks/            # data/ domain/ presentation/ (Inbox, list, form, quick capture)
│   ├── calendar/         # Day/Week time-blocking timeline + mini calendar
│   ├── timer/            # Focus timer engine (UTC-based), Pomodoro, mini/tray controls
│   ├── settings/         # Theme, presets, backup/export, diagnostics
│   ├── habits/           # [Phase 2] Habits, streaks, heatmaps
│   ├── goals/            # [Phase 2] Goals & task/time linkage
│   ├── review/           # [Phase 2] Morning planning & evening shutdown
│   ├── analytics/        # [Phase 2] Advanced SQL reports & charts
│   ├── sync/             # [Phase 3] SyncEngine, API client, conflict viewer
│   └── auth/             # [Phase 3] Auth state, login/register, secure storage, guest merge
├── shared/
│   └── widgets/          # Reusable UI (empty state, undo snackbar, chips, dialogs)
├── app.dart
└── main.dart
```

---

## 4. Quy tắc kỹ thuật bắt buộc

### Riverpod 3
- Dùng `Notifier` / `AsyncNotifier` (hoặc `@riverpod`). **Không dùng `StateNotifier`** (đã chuyển sang `legacy.dart`).
- Nhớ Riverpod 3 tự động retry provider lỗi (mặc định tối đa 10 lần) → cấu hình `retry` rõ ràng (vd: tắt retry cho lỗi validation hoặc DB schema; chỉ retry có giới hạn cho mạng).
- Kiểm tra `ref.mounted` trước khi cập nhật `state` sau thao tác bất đồng bộ.

### Drift & SQLite
- Dùng `drift` + `drift_flutter` (KHÔNG thêm `sqlite3_flutter_libs` — đã EOL).
- Bật `PRAGMA foreign_keys = ON` và `PRAGMA journal_mode = WAL` khi mở connection.
- Tự động sao lưu file SQLite sang `backups/` trước mỗi bước nâng `schemaVersion`.
- Dùng `dart run drift_dev schema dump` + `make-migrations` và viết test migration tự động mỗi khi tăng `schemaVersion`.
- Mọi query đọc dữ liệu người dùng mặc định lọc `deleted_at IS NULL` (trừ truy vấn phục vụ Sync Push hoặc dọn rác).

### Timer Engine (chống lệch giờ)
- Tuyệt đối không lấy biến `remainingSeconds--` trong `Timer.periodic` làm nguồn sự thật.
- Lưu trạng thái vào `local_state.active_timer_json`:
  - `mode`, `taskId?`, `startedAtUtc`, `targetDurationSeconds?`, `pausedAtUtc?`, `accumulatedPausedSeconds`.
- Thời gian đã chạy tính bằng pure function:
  - Đang chạy: `nowUtc - startedAtUtc - accumulatedPausedSeconds`
  - Đang tạm dừng: `pausedAtUtc - startedAtUtc - accumulatedPausedSeconds`
- `Timer.periodic` chỉ đóng vai trò kích hoạt UI vẽ lại. Nhờ vậy máy sleep, app crash hay OS kill trên mobile đều phục hồi chính xác tới từng giây.

### Layout thích ứng & Tách plugin nền tảng
- Dùng `go_router` `ShellRoute`:
  - Màn hình rộng (`≥ 900px`): `NavigationRail` / Sidebar bên trái.
  - Màn hình vừa (`600–899px`): `NavigationRail` thu gọn.
  - Màn hình nhỏ (`< 600px`): `NavigationBar` đáy màn hình.
- Cô lập các plugin chỉ dành cho desktop (`window_manager`, `tray_manager`, `hotkey_manager`, single-instance lock) sau kiểm tra nền tảng (`!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)`).

---

## 5. Vòng lặp UX cốt lõi (Phase 1 MVP)

```text
Quick Capture (Ctrl+Shift+Space / nút +)
        │
        ▼
  [Universal Inbox] ──► (Gán ngày/block 15p) ──► [Today Timeline]
                                                       │
                                                       ▼
  [Daily Summary / KPIs] ◄── (Lưu TimeEntry giây) ◄── [Focus Timer / Tray]
```

- **Chống quá tải**: Thanh tổng thời lượng đã xếp vs ngân sách giờ/ngày.
- **Chống áp lực**: Banner xử lý overdue 1 chạm ("Dời hôm nay" / "Về Inbox").
- **Chống mất thao tác**: Mọi thao tác xóa mềm / hoàn thành nhanh đều kèm **Snackbar Undo**.

---

## 6. Rủi ro Windows cần lưu ý sớm

| Rủi ro | Nguyên nhân | Cách xử lý |
| :--- | :--- | :--- |
| `flutter_local_notifications` lặp định kỳ | `periodicallyShow` ném `UnsupportedError` trên Windows | Chỉ schedule thông báo one-shot; reschedule khi mở app hoặc dùng timer nền trong tray |
| `cancel()` / `getActiveNotifications()` lỗi | Windows yêu cầu Package Identity (MSIX) | Đóng gói bằng `msix` (sideload) cho bản release chính |
| Mở 2 instance cùng ghi 1 SQLite | Người dùng double-click shortcut 2 lần | Dùng single-instance lock khi khởi động Windows |
| Thiếu DLL SQLite ở bản Release | Package cũ hoặc thiếu build hook | Dùng `drift_flutter` + `sqlite3` v3 build hooks và test `flutter build windows --release` ngay ở Phase 0 |
