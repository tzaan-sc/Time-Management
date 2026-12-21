# Giao thức đồng bộ Local-First (Phase 3) — Personal Time OS

Tài liệu thiết kế đồng bộ hai chiều giữa **Flutter (Drift/SQLite)** và **Spring Boot 4 (PostgreSQL)**, rút kinh nghiệm trực tiếp từ các vấn đề thực tế của `Super Productivity` (popup ghi đè *Local vs Server?*) và `WHPH` (nút thắt đồng bộ từng ô & trigger loop).

---

## 1. Mục tiêu & nguyên tắc

1. **Client never blocks on network**: Mọi thao tác đọc/ghi của UI đi thẳng vào SQLite cục bộ.
2. **Idempotent**: Gửi lại cùng 1 batch push nhiều lần khi mạng chập chờn không sinh bản ghi trùng hay lỗi 500.
3. **Server-sequenced delta pull**: Dùng `sync_seq` đơn điệu phía server (PostgreSQL sequence), **không** dùng `client.updated_at` làm cursor pull vì đồng hồ máy người dùng có thể chạy nhanh/chậm.
4. **Không âm thầm mất dữ liệu**: Dù v1 dùng Last-Write-Wins (LWW) theo bản ghi, bản ghi phía thua luôn được lưu vào bảng `sync_conflicts` cục bộ để người dùng có thể xem lại/khôi phục nếu cần.
5. **Tombstones cho xóa**: Mọi xóa dữ liệu đều là soft delete (`deleted_at`), được kéo xuống tất cả thiết bị offline khác.

---

## 2. Xác thực & bảo mật API

- `POST /api/auth/register`
- `POST /api/auth/login` → trả `{ accessToken, refreshToken, user }`
- `POST /api/auth/refresh` → xoay vòng (rotate) refresh token; phát hiện reuse token cũ thì thu hồi toàn bộ phiên của user đó
- `POST /api/auth/logout` → thu hồi refresh token hiện tại
- `GET /api/auth/me`
- `POST /api/auth/forgot-password` & `/reset-password` *(chỉ bật khi cấu hình xong SMTP)*

Quy tắc bắt buộc:
- Access token sống ngắn (15–30 phút), lưu trên client bằng `flutter_secure_storage` (không bao giờ lưu trong SQLite / SharedPreferences).
- `Dio` interceptor dùng mutex lock để khi 5 request song song đều gặp `401`, chỉ gọi `/refresh` **1 lần**.
- Mọi query backend bắt buộc filter theo `user_id == principal.userId` (chống IDOR). Nếu client gửi `id` UUID đã thuộc về user khác → từ chối ngay (`403` / `rejected`).

---

## 3. Hợp đồng API Sync

### 3.1 `POST /api/sync/push`
Client gom các bản ghi có `sync_status = 'pending'` theo **thứ tự phụ thuộc khóa ngoại**:
1. `categories`, `tags`, `goals`
2. `tasks` (cha trước, subtask sau nếu có `parent_task_id`)
3. `task_tags`, `time_entries`, `habits`, `habit_entries`, `daily_reviews`, `reminders`

Request (rút gọn):
```json
{
  "deviceId": "01950000-0000-7000-8000-000000000001",
  "changes": [
    {
      "entityType": "task",
      "id": "01950000-0000-7000-8000-000000000099",
      "baseSyncSeq": 42,
      "clientUpdatedAt": "2026-12-21T07:10:00.000Z",
      "deletedAt": null,
      "payload": {
        "title": "Hoàn thành Spike Drift",
        "status": "todo",
        "priority": "high",
        "categoryId": "01950000-0000-7000-8000-000000000010",
        "estimatedSeconds": 3600
      }
    }
  ]
}
```

Response:
```json
{
  "accepted": [
    {
      "entityType": "task",
      "id": "01950000-0000-7000-8000-000000000099",
      "serverSyncSeq": 48,
      "serverUpdatedAt": "2026-12-21T07:10:01.120Z"
    }
  ],
  "conflicts": [
    {
      "entityType": "task",
      "id": "01950000-0000-7000-8000-000000000100",
      "reason": "SERVER_NEWER",
      "serverSyncSeq": 47,
      "serverRecord": { "...": "bản ghi hiện hành trên server" }
    }
  ],
  "rejected": []
}
```

Xử lý phía server (trong 1 transaction / batch):
1. Kiểm tra `id` có tồn tại không:
   - Chưa có → `INSERT` với `user_id = principal.userId`, trigger gán `sync_seq` mới.
   - Có rồi nhưng `existing.user_id != principal.userId` → đưa vào `rejected` (`FORBIDDEN_OWNERSHIP`).
   - Có rồi và cùng `user_id`:
     - Nếu `baseSyncSeq == null || existing.sync_seq <= baseSyncSeq` → áp dụng update, tăng `sync_seq`, trả vào `accepted`.
     - Nếu `existing.sync_seq > baseSyncSeq` → so `clientUpdatedAt` với `existing.updated_at` (chặn clock skew nếu `clientUpdatedAt` vượt tương lai > 5 phút thì kẹp về `serverNow`):
       - Client mới hơn → ghi đè + trả `accepted` (tùy chọn lưu audit).
       - Server mới hơn hoặc bằng → giữ server, trả `conflicts` kèm `serverRecord`.

### 3.2 `GET /api/sync/pull?cursor={lastSyncSeq}&limit=500`
Response:
```json
{
  "cursor": 42,
  "nextCursor": 120,
  "hasMore": false,
  "changes": [
    {
      "entityType": "task",
      "id": "01950000-0000-7000-8000-000000000100",
      "serverSyncSeq": 47,
      "updatedAt": "2026-12-21T07:09:50.000Z",
      "deletedAt": null,
      "payload": { "...": "..." }
    }
  ]
}
```

Lưu ý:
- Bao gồm cả bản ghi `deleted_at IS NOT NULL` (tombstones).
- Client lặp gọi cho tới khi `hasMore == false`, sau mỗi trang đều áp dụng vào SQLite trong **1 transaction** và chỉ cập nhật `local_state.last_sync_cursor = nextCursor` sau khi commit thành công.
- Khi ghi dữ liệu pull vào SQLite, **gán thẳng `sync_status = 'synced'`** và `server_sync_seq` (không để cơ chế outbox đẩy ngược lại lên server!).
- Nếu bản ghi local đang là `'pending'` mà server cũng trả bản ghi cùng `id` khi pull: giữ bản local để lượt push kế tiếp so sánh xung đột minh bạch, hoặc lưu snapshot vào `sync_conflicts` trước khi áp dụng theo LWW.

---

## 4. Quy trình Guest Local → Tài khoản Cloud lần đầu

Người dùng có thể xài offline hàng tháng trước khi đăng ký tài khoản:
1. Auto-backup file SQLite trước khi bắt đầu gộp.
2. Hiển thị xác nhận rõ: *"Gộp dữ liệu hiện có trên máy này vào tài khoản `<email>`?"*
3. Gọi `Pull` sơ bộ để tải dữ liệu có sẵn trên tài khoản (đặc biệt là `categories` theo `seed_key`).
4. Với 4 danh mục mặc định có cùng `seed_key` (`study`, `work`, `personal`, `entertainment`):
   - Ánh xạ các `tasks.category_id` cục bộ sang `id` danh mục tương ứng trên server, rồi đánh dấu danh mục trùng cục bộ là `deleted_at` (hoặc bỏ khỏi push) để không bị 2 danh mục "Học tập".
5. Gán `user_id = user.id`, `sync_status = 'pending'` cho toàn bộ bản ghi local có `user_id IS NULL`.
6. Chạy vòng lặp `Push` → `Pull` cho đến khi sạch.

**Khi đăng xuất:**
- Kiểm tra còn bản ghi `sync_status = 'pending'` hay không. Nếu còn, cảnh báo người dùng đồng bộ hoặc backup JSON trước khi đăng xuất / chuyển tài khoản.

---

## 5. Vận hành & dọn dẹp

- **Trigger sync**: khi mở app, khi có thay đổi cục bộ (debounce 2–5 giây), khi mạng khôi phục (`connectivity_plus`), định kỳ nền (mobile `workmanager`), và nút *Sync ngay* thủ công.
- **Backoff**: khi lỗi mạng / `5xx`, retry với exponential backoff + jitter (vd: 5s → 15s → 60s → 5m).
- **Dọn tombstones**: server giữ `deleted_at` ít nhất 90–180 ngày trước khi hard-delete bằng job định kỳ. Nếu thiết bị có `cursor` cũ hơn mốc `minRetainedSyncSeq`, server trả `410 Gone` (`FULL_RESYNC_REQUIRED`) để client chạy resync an toàn.
