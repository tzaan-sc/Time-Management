# Hợp đồng Database Schema — Personal Time OS (SQLite/Drift ↔ PostgreSQL)

Tài liệu này định nghĩa schema 1-1 giữa **Drift (SQLite local)** và **PostgreSQL (Cloud Phase 3)** để không phải đập đi xây lại khóa chính hay quan hệ khi bổ sung sync.

---

## 1. Quy ước chung

| Thuộc tính | Drift / SQLite | PostgreSQL (Phase 3) | Ghi chú |
| :--- | :--- | :--- | :--- |
| Khóa chính (`id`) | `TEXT` (UUIDv7, 36 ký tự) | `UUID` | Sinh ở client (`uuid` `v7()`), time-sortable |
| Thời điểm (`*_at`, `*_start`, `*_end`, `due_date`) | `INTEGER` (UTC epoch ms) | `TIMESTAMPTZ` | Trên JSON wire dùng ISO-8601 UTC (`Z`) |
| Ngày lịch cục bộ (`local_date_key`) | `TEXT` (`YYYY-MM-DD`) | `DATE` hoặc `CHAR(10)` | Dùng cho `habit_entries`, `daily_reviews` |
| Thời lượng (`*_seconds`) | `INTEGER` | `INTEGER` | Luôn lưu theo **giây** |
| Boolean | `INTEGER` (0/1) | `BOOLEAN` | — |
| Soft delete (`deleted_at`) | `INTEGER NULL` | `TIMESTAMPTZ NULL` | Tombstone bắt buộc cho sync |
| Quyền sở hữu (`user_id`) | `TEXT NULL` | `UUID NOT NULL` | `NULL` khi dùng local/guest chưa đăng nhập |
| Trạng thái sync (chỉ client) | `TEXT` (`pending`\|`synced`\|`conflict`) | *(không có)* | Default `'pending'` khi ghi local |
| Cursor đồng bộ (chỉ server) | *(không lưu từng row, chỉ giữ `lastSyncCursor`)* | `BIGINT` (`sync_seq`) | Tăng đơn điệu bằng sequence/trigger server |

### Bộ cột sync chuẩn (`SyncColumns` mixin trong Drift)
Áp dụng cho mọi bảng đồng bộ:
- `id` (PK, UUIDv7)
- `user_id` (nullable khi offline guest)
- `created_at` (UTC epoch ms, NOT NULL)
- `updated_at` (UTC epoch ms, NOT NULL)
- `deleted_at` (UTC epoch ms, NULL)
- `sync_status` (`pending` | `synced` | `conflict`, NOT NULL, default `'pending'`) — **chỉ client**
- `server_sync_seq` (`INTEGER NULL`) — **chỉ client**, lưu sequence gần nhất đã ack từ server để phát hiện xung đột

---

## 2. Schema v1 — Phase 1 (Desktop MVP)

### 2.1 `categories`
| Cột | Kiểu (SQLite) | Ràng buộc / Ghi chú |
| :--- | :--- | :--- |
| *(SyncColumns)* | — | `id`, `user_id`, `created_at`, `updated_at`, `deleted_at`, `sync_status`, `server_sync_seq` |
| `seed_key` | `TEXT NULL` | `'study'`, `'work'`, `'personal'`, `'entertainment'` để chống trùng khi gộp Guest → Account |
| `name` | `TEXT NOT NULL` | Tên hiển thị |
| `color_hex` | `TEXT NOT NULL` | Dạng `#RRGGBB` |
| `icon_name` | `TEXT NOT NULL` | Khóa icon cục bộ |
| `sort_order` | `INTEGER NOT NULL DEFAULT 0` | Thứ tự sắp xếp |

Index: `(user_id, seed_key)` (partial/nullable check), `(updated_at)`.

**Seed mặc định lần đầu:**
1. `study` — Học tập (`#3B82F6`, `book`)
2. `work` — Công việc (`#6366F1`, `briefcase`)
3. `personal` — Cá nhân (`#10B981`, `user`)
4. `entertainment` — Giải trí (`#F59E0B`, `gamepad`)

### 2.2 `tasks`
| Cột | Kiểu (SQLite) | Ràng buộc / Ghi chú |
| :--- | :--- | :--- |
| *(SyncColumns)* | — | — |
| `category_id` | `TEXT NULL` | FK → `categories(id)` `ON DELETE SET NULL` |
| `goal_id` | `TEXT NULL` | *(Thêm ở v2)* FK → `goals(id)` `ON DELETE SET NULL` |
| `parent_task_id` | `TEXT NULL` | *(Thêm ở v2 cho subtasks)* FK → `tasks(id)` `ON DELETE SET NULL` |
| `title` | `TEXT NOT NULL` | — |
| `description` | `TEXT NULL` | Ghi chú/mô tả Markdown nhẹ |
| `priority` | `TEXT NOT NULL DEFAULT 'none'` | `none` \| `low` \| `medium` \| `high` |
| `status` | `TEXT NOT NULL DEFAULT 'inbox'` | `inbox` \| `todo` \| `in_progress` \| `completed` \| `cancelled` |
| `estimated_seconds` | `INTEGER NULL` | Ước lượng thời lượng (giây) |
| `due_date` | `INTEGER NULL` | Hạn chót (UTC epoch ms) |
| `scheduled_start` | `INTEGER NULL` | Bắt đầu block trên lịch (UTC epoch ms) |
| `scheduled_end` | `INTEGER NULL` | Kết thúc block trên lịch (UTC epoch ms) |
| `is_all_day` | `INTEGER NOT NULL DEFAULT 0` | 0/1 |
| `sort_order` | `REAL NOT NULL DEFAULT 0` | Dùng `REAL` để chèn giữa khi kéo-thả nhanh |
| `completed_at` | `INTEGER NULL` | UTC epoch ms |
| `recurrence_rule` | `TEXT NULL` | *(Thêm ở v2)* RRULE rút gọn hoặc JSON rule |
| `recurrence_parent_id` | `TEXT NULL` | *(Thêm ở v2)* ID task gốc sinh chuỗi lặp |

Ràng buộc: `CHECK (scheduled_end IS NULL OR scheduled_start IS NULL OR scheduled_end > scheduled_start)`.
Index: `(status, due_date)`, `(scheduled_start)`, `(category_id)`, `(updated_at)`.

### 2.3 `time_entries`
| Cột | Kiểu (SQLite) | Ràng buộc / Ghi chú |
| :--- | :--- | :--- |
| *(SyncColumns)* | — | — |
| `task_id` | `TEXT NULL` | FK → `tasks(id)` `ON DELETE SET NULL` (NULL = Quick Focus) |
| `entry_type` | `TEXT NOT NULL` | `stopwatch` \| `pomodoro` \| `short_break` \| `long_break` |
| `start_time_utc` | `INTEGER NOT NULL` | UTC epoch ms |
| `end_time_utc` | `INTEGER NULL` | NULL khi đang chạy |
| `planned_duration_seconds` | `INTEGER NULL` | Thời lượng đặt trước (Pomodoro) |
| `duration_seconds` | `INTEGER NULL` | Thời lượng thực tế đã trừ pause (giây) |
| `is_manual` | `INTEGER NOT NULL DEFAULT 0` | 0 = tự đếm, 1 = nhập tay |
| `notes` | `TEXT NULL` | — |

Index: `(task_id, start_time_utc)`, `(start_time_utc)`, `(updated_at)`.

### 2.4 `app_settings` (cấu hình key-value)
| Cột | Kiểu (SQLite) | Ghi chú |
| :--- | :--- | :--- |
| `key` | `TEXT PRIMARY KEY` | vd: `theme_mode`, `pomodoro_focus_sec`, `daily_budget_sec` |
| `value_json` | `TEXT NOT NULL` | JSON encoded value |
| `scope` | `TEXT NOT NULL DEFAULT 'device'` | `device` (không sync: hotkey, window bounds) hoặc `user` (sync sau) |
| `updated_at` | `INTEGER NOT NULL` | UTC epoch ms |

### 2.5 `local_state` (chỉ local, KHÔNG bao giờ sync)
| Cột | Kiểu (SQLite) | Ghi chú |
| :--- | :--- | :--- |
| `key` | `TEXT PRIMARY KEY` | `device_id`, `active_timer_json`, `last_sync_cursor`, `last_sync_at` |
| `value_text` | `TEXT NOT NULL` | — |
| `updated_at` | `INTEGER NOT NULL` | — |

---

## 3. Schema v2 — Phase 2 (Mở rộng qua Drift migration)

### 3.1 `tags` & `task_tags`
- `tags`: `SyncColumns`, `name` (`TEXT NOT NULL`), `color_hex` (`TEXT NOT NULL`).
- `task_tags`: `task_id` (FK → `tasks`), `tag_id` (FK → `tags`), `user_id`, `created_at`, `updated_at`, `deleted_at`, `sync_status`, `server_sync_seq`. PK tổng hợp `(task_id, tag_id)`.

### 3.2 `daily_reviews`
- `SyncColumns`
- `local_date_key` (`TEXT NOT NULL`, `YYYY-MM-DD`, UNIQUE trong phạm vi `user_id` khi `deleted_at IS NULL`)
- `morning_intention` (`TEXT NULL`)
- `what_went_well` (`TEXT NULL`)
- `what_to_improve` (`TEXT NULL`)
- `mood_or_energy` (`INTEGER NULL`, 1–5)
- `completed_at` (`INTEGER NULL`)

### 3.3 `habits` & `habit_entries`
- `habits`: `SyncColumns`, `name`, `description?`, `frequency_type` (`daily` | `weekly_target` | `specific_days`), `target_count` (`INTEGER DEFAULT 1`), `days_of_week_mask` (`INTEGER NULL` bitmask T2–CN), `color_hex`, `icon_name`, `reminder_time_local` (`TEXT NULL`, `HH:mm`), `sort_order`, `is_archived` (`0/1`).
- `habit_entries`: `SyncColumns`, `habit_id` (FK → `habits`), `local_date_key` (`YYYY-MM-DD`), `value` (`INTEGER NOT NULL DEFAULT 1`), `completed_at` (`INTEGER NULL`), `notes` (`TEXT NULL`).
- Index & Unique: UNIQUE `(habit_id, local_date_key)` (xử lý soft-delete bằng upsert khôi phục `deleted_at = NULL` khi check-in lại cùng ngày!).

### 3.4 `goals`
- `SyncColumns`, `title`, `description?`, `tracking_type` (`manual` | `task_count` | `time_seconds` | `habit_streak`), `target_value` (`INTEGER`), `current_value` (`INTEGER DEFAULT 0`), `unit` (`TEXT`), `deadline` (`INTEGER NULL`), `status` (`active` | `completed` | `paused` | `cancelled`), `completed_at` (`INTEGER NULL`).
- Liên kết với `tasks` qua `tasks.goal_id` (hoặc bảng nối `goal_tasks` nếu sau này cần 1 task thuộc nhiều goal).

### 3.5 `reminders`
- `SyncColumns`, `entity_type` (`task` | `habit`), `entity_id` (`TEXT NOT NULL`), `trigger_at_utc` (`INTEGER NOT NULL`), `snoozed_until_utc` (`INTEGER NULL`), `is_enabled` (`INTEGER DEFAULT 1`), `fired_at` (`INTEGER NULL`).
- Index: `(is_enabled, trigger_at_utc)`, `(entity_type, entity_id)`.

### 3.6 `sync_conflicts` (chỉ client, thêm ở Phase 3)
- `id` (`TEXT PK`, UUIDv7)
- `entity_type` (`TEXT NOT NULL`)
- `entity_id` (`TEXT NOT NULL`)
- `local_payload_json` (`TEXT NOT NULL`)
- `remote_payload_json` (`TEXT NOT NULL`)
- `detected_at` (`INTEGER NOT NULL`)
- `resolved_at` (`INTEGER NULL`)

---

## 4. Khác biệt phía PostgreSQL (Phase 3 — Flyway `V1__init.sql`)

- Bổ sung bảng `users`, `devices`, `refresh_tokens` (lưu **SHA-256 hash** của refresh token, `revoked_at`, `expires_at`).
- Mọi bảng đồng bộ có thêm cột `sync_seq BIGINT NOT NULL` gán từ một PostgreSQL sequence dùng chung (`sync_seq_global`) qua trigger `BEFORE INSERT OR UPDATE`.
- Index bắt buộc trên mọi bảng sync: `(user_id, sync_seq)` và `(user_id, updated_at)`.
- Hibernate: `@SQLRestriction("deleted_at IS NULL")` cho truy vấn nghiệp vụ thường; **native query / bypass filter** cho Sync Pull để trả đủ tombstones.
- Tuyệt đối không bật `spring.jpa.hibernate.ddl-auto=update` trên môi trường production (chỉ dùng `validate` + Flyway).

---

## 5. Lưu ý an toàn & hiệu năng

- **KHÔNG** tạo bảng `statistics_cache` cho tới khi benchmark với dữ liệu lớn (vd: 5.000 tasks + 20.000 time entries) chứng minh truy vấn SQL thật vượt 50ms.
- **KHÔNG** dùng trigger SQLite gây vòng lặp vô tận khi sync áp dụng dữ liệu từ server.
- Bật **WAL mode** và sao lưu file SQLite tự động trước mọi migration tăng `schemaVersion`.
