# Dorm Kitchen — Backend API

Node.js + Express (MVC) · MySQL · argon2id · JWT (role-based)

```
Flutter app ──HTTP/JSON──▶ Route → requireAuth (JWT) → requireRole / requireRecipeOwner → Controller → Model → MySQL
```

## ติดตั้งและรัน

ต้องมี Node.js 18+ และ MySQL 8 (หรือ MariaDB 10.6+ / XAMPP)

```bash
cd backend
npm install
cp .env.example .env        # Windows: copy .env.example .env  แล้วแก้ DB_USER / DB_PASSWORD / JWT_SECRET
npm run db:setup            # สร้าง DB dorm_kitchen + ตาราง + ข้อมูลตัวอย่าง (ลบข้อมูลเดิมทิ้ง!)
npm run dev                 # http://localhost:3000/api  (ทุก request จะขึ้น log ใน terminal)
```

> คำสั่ง `npm` ทั้งหมดรันจากโฟลเดอร์ `project` ได้ด้วย (มี `package.json` ทางลัดอยู่ที่นั่น) เช่น `npm run dev`, `npm test` — ครั้งแรกใช้ `npm run setup` แทน `npm install`

> **หลัง `git pull` ที่มีการแก้ `schema.sql` ต้องรัน `npm run db:setup` ใหม่** — ถ้าลืม `npm run dev` จะเตือนว่า "ฐานข้อมูลเป็นโครงสร้างเวอร์ชันเก่า"

บัญชีตัวอย่าง (รหัสผ่านทุกบัญชี `Password123`)

| username | role | email | หมายเหตุ |
|---|---|---|---|
| Admin | admin | admin@lamduan.mfu.ac.th | admin คนเดียวในระบบ |
| chanan | user | chanan@lamduan.mfu.ac.th | เจ้าของ 3 สูตร, บันทึกไว้ 3 สูตร |
| meepooh | user | meepooh@lamduan.mfu.ac.th | เจ้าของ 2 สูตร |
| not | user | not@lamduan.mfu.ac.th | เจ้าของ 1 สูตร |
| flim, benz, pattie | user | …@lamduan.mfu.ac.th | ยังไม่มีสูตร |

(username ไม่สนตัวพิมพ์เล็ก/ใหญ่ — `Admin` กับ `admin` ล็อกอินได้เหมือนกัน)

> ถ้าใช้ phpMyAdmin: สร้าง DB `dorm_kitchen` (utf8mb4_unicode_ci) แล้ว import `database/schema.sql` ตามด้วย `database/seed.sql`

## ทดสอบ

```bash
npm test            # ทั้งหมด 253 เคส (unit + api)
npm run test:unit   # 115 unit tests — ทดสอบทีละชิ้น ใช้ mock แทนฐานข้อมูล ไม่ต้องเปิด XAMPP (~2 วินาที)
npm run test:api    # 138 API tests — Jest + Supertest ยิง API จริง ใช้ DB แยก dorm_kitchen_test (สร้างให้อัตโนมัติ)
```

| ชุด | ไฟล์ | ทดสอบอะไร |
|---|---|---|
| unit | `tests/unit/validators.test.js` | กฎการกรอกข้อมูล: username, email, รหัสผ่าน, ฟอร์มสูตร, ตัวช่วยแบ่งหน้า |
| unit | `tests/unit/middleware.test.js` | JWT / token ถูกยกเลิก / role / เจ้าของสูตร / รูปแบบ error |
| unit | `tests/unit/controllers.test.js` | logic ใน controller (login, เปลี่ยนรหัสผ่าน, สูตรโปรด, admin ลบ/เปลี่ยนบทบาท) โดย mock model |
| unit | `tests/unit/utils.test.js` | URL รูป, ซ่อนข้อมูลเจ้าของ, ตรวจไฟล์รูป, argon2id, ข้อความ error ตอน setup |
| unit | `tests/unit/social.test.js` | ต้นไม้ความคิดเห็น, ไลก์, ตอบกลับ/แก้/ลบความคิดเห็น, แจ้งปัญหา, สมัครโดยไม่มี username |
| api | `tests/api/*.test.js` | ทุก endpoint กับฐานข้อมูลจริง |

Postman / LiteClient: import `postman/DormKitchen.postman_collection.json` แล้วกด **Run collection** (60 request — รัน `npm run db:setup` ก่อนเพื่อให้ข้อมูลตรง) — token จะถูกเก็บให้อัตโนมัติหลัง Login

## โครงสร้างโฟลเดอร์

```
database/       schema.sql, seed.sql
scripts/        db-setup.js
src/
  config/       env.js, db.js (connection pool + transaction helper)
  models/       userModel, recipeModel, favoriteModel, lookupModel, deletionLogModel   ← SQL อยู่ที่นี่เท่านั้น
  controllers/  auth, recipe, favorite, profile, admin, lookup                        ← business logic
  routes/       แต่ละ resource + index.js
  middleware/   auth (JWT + role), ownership, upload (รูป), errorHandler,
                absoluteUrls (แปลง path รูปเป็น URL เต็ม), requestLogger (log ใน terminal)
  validators/   ตรวจข้อมูล input
  utils/        AppError, asyncHandler, serialize, password (argon2id)
tests/
  unit/         unit tests (mock model, ไม่ใช้ DB)
  api/          API tests (Jest + Supertest + DB จริง)
postman/        Postman collection
```

## รูปแบบ Response

สำเร็จ
```json
{ "data": { ... } }
{ "data": [ ... ], "pagination": { "page": 1, "limit": 20, "total": 24, "totalPages": 2 } }
```

ผิดพลาด — แอปควรเช็ก `code`, ส่วน `message` เป็นภาษาไทยแสดงได้เลย, `details` บอกว่าช่องไหนผิด
```json
{ "error": { "code": "VALIDATION_ERROR", "message": "กรุณาตรวจสอบข้อมูลที่กรอก",
             "details": { "email": "กรุณากรอกอีเมลให้ครบ เช่น chanan@lamduan.mfu.ac.th" } } }
```

| HTTP | code | เมื่อไหร่ |
|---|---|---|
| 400 | `VALIDATION_ERROR` | ข้อมูลไม่ครบ/ผิดรูปแบบ (ดู `details`) |
| 401 | `UNAUTHORIZED` / `INVALID_TOKEN` / `TOKEN_EXPIRED` / `TOKEN_REVOKED` | ไม่มี token / token ผิด / หมดอายุ / ออกจากระบบหรือเปลี่ยนรหัสผ่านไปแล้ว → พาไปหน้า Login |
| 401 | `INVALID_CREDENTIALS` | username หรือรหัสผ่านผิด (ข้อความเดียวกันทั้งสองกรณี) |
| 403 | `FORBIDDEN` | ไม่ใช่เจ้าของสูตร / ไม่ใช่ admin |
| 404 | `NOT_FOUND` | ไม่พบข้อมูล |
| 409 | `ACCOUNT_EXISTS`, `LAST_ADMIN`, `REPORT_RESOLVED` | username/email ซ้ำ, ถอด admin คนสุดท้าย, แก้รายงานที่ปิดแล้ว |
| 429 | `TOO_MANY_REQUESTS` | login/register เกิน 20 ครั้ง/15 นาที |

## Endpoints

ทุก endpoint ที่มี 🔒 ต้องส่ง header `Authorization: Bearer <token>`

### Public
| Method | Path | ใช้ในหน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/health` | – | เช็กว่า server ทำงาน |
| GET | `/api/lookups` | 05, 07, 10 | รายการ `categories` และ `equipment` สำหรับชิป |

### Auth
| Method | Path | หน้า | Body / หมายเหตุ |
|---|---|---|---|
| POST | `/api/auth/register` | 03 | `{ email, displayName, password, confirmPassword, username?, acceptTerms? }` (acceptTerms ไม่บังคับ ถ้าส่งต้องเป็น true) → `201 { token, user }` · role = user เสมอ · **ไม่ส่ง username ก็ได้** ระบบสร้างจากอีเมลให้ (chanan@… → `chanan`, ถ้าซ้ำเป็น `chanan2`) |
| POST | `/api/auth/login` | 02, 04 | `{ email, password }` **หรือ** `{ username, password }` → `{ token, user }` · ช่องเดียวพิมพ์ได้ทั้ง username และอีเมล |
| POST | `/api/auth/logout` 🔒 | 19 | ยกเลิก token ที่เซิร์ฟเวอร์ (token ทุกเครื่องของบัญชีนี้ใช้ไม่ได้อีก) — แอปลบ token ที่เก็บไว้ด้วย |
| GET | `/api/auth/me` 🔒 | เปิดแอป | คืน user ปัจจุบัน (ใช้เช็กว่า token ยังใช้ได้ + ดู role ว่าจะไปหน้า User หรือ Admin) |

กติกา: username `a-z 0-9 _ .` 3–30 ตัว (ไม่สนตัวพิมพ์เล็ก/ใหญ่) · รหัสผ่าน ≥ 8 ตัว มีทั้งตัวอักษรและตัวเลข

### Recipes 🔒
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/recipes` | 05, 06, 07 | ฟีด/ค้นหา/กรอง (query ด้านล่าง) |
| GET | `/api/recipes/:id` | 08, 09 | รายละเอียดเต็ม + `isOwner`, `isFavorite` |
| POST | `/api/recipes` | 10–12, 15 | สร้างสูตร → `201` |
| PUT | `/api/recipes/:id` | 13 | แก้ทั้งสูตร — **เจ้าของเท่านั้น** |
| DELETE | `/api/recipes/:id` | 14 | ลบ — **เจ้าของเท่านั้น** → `204` (favorites ของทุกคนถูกลบตาม) |
| POST | `/api/recipes/:id/image` | 10, 13 | multipart field `image` · JPG/PNG ≤ 5 MB — เจ้าของเท่านั้น |
| DELETE | `/api/recipes/:id/image` | 13 | ลบรูป |

Query ของ `GET /api/recipes`

| param | ตัวอย่าง | ความหมาย |
|---|---|---|
| `q` | `ไข่` | ค้นในชื่อสูตร **และ** ชื่อวัตถุดิบ |
| `equipment` | `1,2` | ใช้อุปกรณ์ id 1 **หรือ** 2 |
| `category` | `1` | ประเภทอาหาร |
| `maxCost` | `40` | งบ ≤ ฿40 |
| `maxTime` | `15` | เวลาทำ ≤ 15 นาที |
| `author` | `me` หรือ `3` | เฉพาะสูตรของคนนั้น |
| `easy` | `true` | เฉพาะสูตรที่ติดป้าย "ทำง่าย" |
| `sort` | `latest` · `relevance` · `cost` · `cost_desc` · `time` · `time_desc` · `popular` | `cost`/`time` = น้อย→มาก, `_desc` = มาก→น้อย, `popular` = ไลก์มากสุดก่อน · ค่าเริ่มต้น: `relevance` ถ้ามี `q`, ไม่งั้น `latest` |
| `page`, `limit` | `1`, `20` | limit สูงสุด 50 |

Body สร้าง/แก้สูตร (ลำดับใน `ingredients` / `steps` = ลำดับที่แสดง — แอปลากสลับแล้วส่ง array ใหม่มาได้เลย)
```json
{
  "title": "ข้าวไข่ข้นนมสด",
  "description": "ไข่นุ่ม ๆ ราดข้าวอุ่น ๆ",
  "categoryId": 1,
  "equipmentIds": [1],
  "otherEquipment": "ชามทนความร้อน, ส้อม",
  "cookTimeMin": 10,
  "costBaht": 35,
  "servings": 1,
  "tip": "ไม่ใส่ไข่ทั้งเปลือกในไมโครเวฟ",
  "ingredients": [ { "name": "ไข่ไก่", "amount": "2 ฟอง" } ],
  "steps": [ { "title": "ผสมไข่ให้เข้ากัน", "instruction": "ตอกไข่ใส่ชาม..." } ]
}
```
ไม่บังคับ: `isEasy` (true/false, ค่าเริ่มต้น false = ป้าย "ทำง่าย") · `categoryId` ดูได้จาก `/api/lookups` (1 จานข้าว, 2 เส้น, 3 ของว่าง, 4 เครื่องดื่ม) · อุปกรณ์ 1 ไมโครเวฟ, 2 หม้อหุงข้าว, 3 หม้อไฟฟ้า, 4 ไม่ใช้ความร้อน, 5 กระทะ
บังคับ: `title` (≤80), `categoryId`, `equipmentIds` (≥1), `cookTimeMin` (1–600), `costBaht` (0–10000), `servings` (1–50), `ingredients` (≥1), `steps` (≥1)
แนะนำ flow ในแอป: `POST /recipes` (JSON) → ได้ `id` → ถ้ามีรูปค่อย `POST /recipes/:id/image`

ตัวอย่าง recipe ที่ได้กลับ
```json
{
  "id": 2, "title": "ข้าวไข่ข้นนมสด", "description": "...", "imageUrl": "http://10.0.2.2:3000/uploads/recipes/xxx.jpg",
  "cookTimeMin": 10, "costBaht": 35, "servings": 1,
  "category": { "id": 1, "code": "rice", "name": "จานข้าว" },
  "equipment": [ { "id": 1, "code": "microwave", "name": "ไมโครเวฟ" } ],
  "author": { "id": 2, "username": "chanan", "displayName": "Chanan", "avatarUrl": null },
  "isEasy": false, "isOwner": true, "isFavorite": false,
  "likeCount": 2, "isLiked": false, "commentCount": 1,
  "createdAt": "2026-10-30T05:00:00.000Z", "updatedAt": "...",
  "otherEquipment": "ชามทนความร้อน, ส้อม", "tip": "...",
  "ingredients": [ { "name": "ข้าวสวย", "amount": "1 ถ้วย" } ],
  "steps": [ { "stepNo": 1, "title": "ผสมไข่ให้เข้ากัน", "instruction": "..." } ]
}
```
(หน้า list จะไม่มี `otherEquipment`, `tip`, `ingredients`, `steps`)

**URL รูป (`imageUrl`, `avatarUrl`)** เป็น URL เต็ม ใช้กับ `Image.network(...)` ได้ทันที — host จะตรงกับที่แอปเรียกมา
(emulator เรียก `10.0.2.2:3000` ก็ได้ `http://10.0.2.2:3000/uploads/...`, มือถือจริงเรียก IP คอมก็ได้ IP นั้น)
ถ้าอยากกำหนดเอง ใส่ `PUBLIC_URL=http://192.168.1.10:3000` ใน `.env` · ในฐานข้อมูลเก็บแค่ path `/uploads/...`

### Favorites 🔒
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/favorites` | 16, 30A | สูตรที่บันทึกไว้ (ใช้ `q`, `equipment` ได้เหมือนด้านบน) |
| PUT | `/api/favorites/:recipeId` | 08, 23 | บันทึก (กดซ้ำได้ ไม่ error) |
| DELETE | `/api/favorites/:recipeId` | 16 | เอาออก |

### Likes & Comments 🔒
| Method | Path | คำอธิบาย |
|---|---|---|
| PUT | `/api/recipes/:id/like` | กดถูกใจ (กดซ้ำได้) → `{ recipeId, isLiked: true, likeCount }` |
| DELETE | `/api/recipes/:id/like` | ยกเลิกถูกใจ → `{ recipeId, isLiked: false, likeCount }` |
| GET | `/api/recipes/:id/comments` | ความคิดเห็นทั้งหมดเป็นต้นไม้ (เก่า→ใหม่ ทุกชั้น) → `{ data: [comment], total }` |
| POST | `/api/recipes/:id/comments` | `{ text, parentId? }` (≤ 500 ตัว) → `201 comment` · `parentId` = ความคิดเห็นที่ตอบกลับ (ซ้อนได้ทุกชั้น) |
| PATCH | `/api/comments/:id` | แก้ข้อความ — เจ้าของเท่านั้น → `isEdited: true` |
| DELETE | `/api/comments/:id` | ลบ (คำตอบกลับใต้มันหายตาม) — เจ้าของ **หรือ admin** · body (ไม่บังคับ) `{ reason }` ≤ 255 ตัว ใช้ตอน admin ลบของคนอื่น เจ้าของคอมเมนต์จะเห็นเหตุผลในการแจ้งเตือน → `{ deletedCommentId, deletedCount }` |
| PUT / DELETE | `/api/comments/:id/like` | ถูกใจ / ยกเลิกถูกใจความคิดเห็น → `{ commentId, isLiked, likeCount }` |

ตัวอย่าง comment
```json
{
  "id": 2, "recipeId": 1, "parentId": 1, "text": "ดีใจที่ชอบนะ",
  "author": { "id": 3, "username": "meepooh", "displayName": "Meepooh", "avatarUrl": null },
  "replyTo": { "id": 2, "displayName": "Chanan" },
  "likeCount": 1, "isLiked": true, "isMine": false, "isEdited": false,
  "createdAt": "...", "updatedAt": "...",
  "replies": [ ... ]
}
```
`replyTo` ใช้แสดง "ตอบกลับ @Chanan" · `isMine` ใช้ตัดสินว่าจะโชว์ปุ่มแก้/ลบไหม

### Reports — แจ้งปัญหาถึง Admin 🔒
| Method | Path | คำอธิบาย |
|---|---|---|
| GET | `/api/reports/categories` | 5 หมวด: `recipe` สูตรไม่เหมาะสม · `comment` ความคิดเห็นไม่เหมาะสม · `user` ผู้ใช้ไม่เหมาะสม · `bug` แอปมีปัญหา · `other` |
| POST | `/api/reports` | `{ category, detail (≥5), recipeId?, commentId?, reportedUserId? }` → `201 report` · รายงานสูตร/ความคิดเห็น/บัญชี**ของตัวเอง**ไม่ได้ (400) · backend หาเองว่ารายงานอะไรและของใคร (`subject` ที่แอปเก่าส่งมาจะถูกละไว้) |
| GET | `/api/reports/mine` | เรื่องที่ฉันแจ้ง พร้อม `status` (`open`/`resolved`) และ `adminReply` |

### Notifications — กระดิ่งแจ้งเตือน 🔒
| Method | Path | คำอธิบาย |
|---|---|---|
| GET | `/api/notifications` | ของฉัน ใหม่สุดก่อน · `?unread=true` เฉพาะที่ยังไม่อ่าน · `?page=&limit=` · มี `unreadCount` สำหรับตัวเลขบนกระดิ่ง |
| GET | `/api/notifications/unread-count` | `{ count }` — เรียกตอนเปิดหน้า Home |
| PATCH | `/api/notifications/:id/read` | อ่านแล้ว 1 รายการ |
| PATCH | `/api/notifications/read-all` | อ่านทั้งหมด → `{ updated, unreadCount: 0 }` |
| DELETE | `/api/notifications/:id` | ลบ 1 รายการ → 204 |

ระบบสร้างให้อัตโนมัติ (ไม่แจ้งเตือนเรื่องที่ตัวเองทำ):

| `type` | เกิดเมื่อ | `message` |
|---|---|---|
| `recipe_deleted` | admin ลบสูตรของเรา | `เหตุผล: …` ที่ admin เลือก/พิมพ์ |
| `report_resolved` | admin กดจัดการเรื่องที่เราแจ้งเสร็จ | คำตอบของ admin |
| `recipe_comment` | มีคนคอมเมนต์ในสูตรของเรา | ข้อความคอมเมนต์ |
| `comment_reply` | มีคนตอบกลับคอมเมนต์ของเรา | ข้อความตอบกลับ |
| `comment_deleted` | admin ลบคอมเมนต์ของเรา | ข้อความที่ถูกลบ |

```json
{ "id": 7, "type": "recipe_deleted", "title": "สูตร \"มาม่าต้มยำนมสด\" ถูกลบโดยผู้ดูแลระบบ",
  "message": "เหตุผล: รูปภาพไม่ตรงกับสูตร", "actor": { "id": 1, "username": "admin", "displayName": "Admin", "avatarUrl": null },
  "recipeId": 3, "commentId": null, "reportId": null, "isRead": false, "createdAt": "..." }
```

### Profile 🔒
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/profile` | 17 | `{ user, stats: { recipeCount, favoriteCount } }` |
| PATCH | `/api/profile` | 18 | `{ displayName?, bio? }` (bio ≤ 160) — แก้ username/email/role ไม่ได้ |
| PATCH | `/api/profile/password` | 19 | `{ currentPassword, newPassword, confirmPassword }` → `{ token, user }` · รหัสเดิมผิดได้ **400** (ไม่ใช่ 401 แอปจะไม่เด้งออก) · สำเร็จแล้ว token เก่าทุกเครื่องใช้ไม่ได้ ให้แอปเก็บ token ใหม่ที่ได้กลับมา |
| POST | `/api/profile/avatar` | 18 | multipart field `image` |
| DELETE | `/api/profile/avatar` | 18 | ลบรูปโปรไฟล์ (กลับเป็นตัวอักษร) → `{ user }` |
| GET | `/api/profile/recipes` | 17 | สูตรของฉัน |

### Admin 🔒 (role = admin เท่านั้น ไม่งั้นได้ 403)
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/admin/overview` | 26 | `{ totalRecipes, users: { all, user, admin }, latestRecipes }` |
| GET | `/api/admin/recipes` | 27 | เหมือน `/recipes` + `author.email`, `author.role`, `pagination.totalAll` · `?author=<userId>` |
| GET | `/api/admin/recipes/:id` | 28 | รายละเอียด + ข้อมูลเจ้าของ |
| DELETE | `/api/admin/recipes/:id` | 28 | `{ note?, reason?: "duplicate" \| "not_food" \| "inappropriate" \| "other" }` → ลบ + บันทึก log + แจ้งเตือนเจ้าของสูตร |
| GET | `/api/admin/deletion-logs` | – | ประวัติการลบโดย admin |
| GET | `/api/admin/users` | 29 | `?q=&role=user\|admin` · มี `counts`, `recipeCount`, `isCurrentUser` |
| PATCH | `/api/admin/users/:id/role` | 29 | `{ role: "user" \| "admin" }` · เปลี่ยนบทบาทตัวเองไม่ได้ · ถอด admin คนสุดท้ายไม่ได้ |
| GET | `/api/admin/reports` | เรื่องที่ผู้ใช้แจ้ง | `?status=open\|resolved&category=` · รอดำเนินการขึ้นก่อน · มี `counts { all, open, resolved, byCategory: { recipe: {all,open,resolved}, comment, user, bug, other } }` และอีเมลผู้แจ้ง |
| GET | `/api/admin/reports/:id` | รายละเอียดเรื่อง | แยก 4 ส่วน: `reporter` (ใครรายงาน) · `target { type, typeLabel, snapshot, owner, deleted }` (รายงานอะไร + ของใคร) · `category`/`categoryLabel` + `detail` (เรื่องอะไร) · รวมสูตร / ความคิดเห็น / ผู้ใช้ที่ถูกแจ้ง · `comment` มี `{ id, text, recipeId, recipeTitle, parentId, author }` ใช้เปิดดูความคิดเห็นในสูตร (เป็น `null` ถ้าถูกลบแล้ว) |
| PATCH | `/api/admin/reports/:id` | ตอบกลับ / Complete | `{ adminReply?, status?: "resolved" }` · เรื่องที่ `resolved` แล้วแก้/เปิดใหม่ไม่ได้ → **409 `REPORT_RESOLVED`** · ตอน resolve ระบบแจ้งเตือนผู้แจ้ง |
| DELETE | `/api/admin/reports/:id` | ลบรายการ | → 204 |
| DELETE | `/api/comments/:id` | ลบความคิดเห็นที่ถูกแจ้ง | admin ลบความคิดเห็นของใครก็ได้ |

`/api/admin/overview` มี `reports: { all, open, resolved }` สำหรับการ์ด "เรื่องที่ผู้ใช้แจ้ง" ในหน้าภาพรวม
ลบสูตรของผู้อื่น**ต้องมีเหตุผล**: ส่ง `note` (ข้อความที่ admin พิมพ์ในช่องกรอกเหตุผล ≤ 255 ตัว) และ/หรือ `reason` ที่เลือก — ถ้าไม่ส่ง `reason` จะถือเป็น `other` และต้องมี `note` · เจ้าของสูตรจะเห็นเหตุผลนี้ในการแจ้งเตือน
ตาราง `reports` เก็บแยก 4 ส่วน: **ใครรายงาน** `reporter_id` · **รายงานอะไร** `target_type` (`recipe`/`comment`/`user`/`app`) + `recipe_id`/`comment_id` + `target_snapshot` (สำเนาชื่อสูตร/ข้อความคอมเมนต์ ณ ตอนรายงาน) · **ของใคร** `target_owner_id` · **เรื่องอะไร** `reason` + `detail` — ฐานข้อมูลเดิมอัปเดตด้วย `database/migrations/2026-11-22_reports_split_fields.sql` หรือ `npm run db:setup`

`PATCH /api/admin/users/:id/role` และ `DELETE /api/admin/reports/:id` ยังอยู่ แต่ UI ตัดปุ่มออกแล้ว ไม่ต้องเรียก

## ความปลอดภัยที่ทำไว้

- รหัสผ่าน hash ด้วย **argon2id** (m=19 MiB, t=2, p=1 ตาม OWASP) — ไม่ส่ง hash ออกไปทาง API
- Login ผิดได้ข้อความเดียวกันไม่ว่า username หรือรหัสผ่านผิด และใช้เวลาใกล้เคียงกัน (กันการเดาว่ามี username นี้ไหม)
- JWT (HS256) — ทุก request โหลด user จาก DB ใหม่ ดังนั้นถ้า admin ถูกถอดสิทธิ์ token เก่าก็ใช้หน้า admin ไม่ได้ทันที
- Logout / เปลี่ยนรหัสผ่าน จะเพิ่ม `users.token_version` — token ที่ออกก่อนหน้า (ซึ่งเก็บเลข version เก่าไว้) ใช้ไม่ได้ทันที (`TOKEN_REVOKED`)
- สิทธิ์ตรวจที่ server ทุกครั้ง: เจ้าของสูตร (`requireRecipeOwner`), admin (`requireRole('admin')`) — ไม่พึ่งการซ่อนปุ่มในแอป
- role ตอนสมัครเป็น `user` เสมอ, `authorId`/`role` ที่แอปส่งมาจะถูกเมิน
- ตรวจไฟล์รูปจาก magic bytes จริง (JPG/PNG) ไม่ใช่แค่นามสกุล, จำกัด 5 MB
- SQL ใช้ placeholder ทั้งหมด (กัน SQL injection), escape `%` `_` ในคำค้น
- rate limit login/register, helmet, จำกัดขนาด JSON body

## หมายเหตุสำหรับทีม Frontend

- เก็บ token ด้วย `flutter_secure_storage` ไม่ใช่ SharedPreferences
- ถ้าได้ 401 จาก endpoint ไหนก็ตาม → ลบ token แล้วพาไปหน้า Login
- หลังเปลี่ยนรหัสผ่านสำเร็จ → แทน token เดิมด้วย `data.token` ที่ได้กลับมา
- รูปใช้ `Image.network(recipe.imageUrl)` ได้เลย ไม่ต้องต่อ host เอง (ถ้าเป็น `null` ให้แสดงภาพ placeholder)
- ชื่อฟิลด์ใน Flutter ตอนนี้ต่างจาก API: `name`→`title`, `time`→`cookTimeMin`, `price`→`costBaht`, `easy`→`isEasy`, ขั้นตอน `description`→`instruction` — แปลงใน `fromJson`/`toJson` ของ model
- ใช้ `GET /api/lookups` สร้างชิปประเภท/อุปกรณ์ แทนการพิมพ์ชื่อเองในแต่ละหน้า (ตอนนี้บางหน้าใช้ "เส้น" บางหน้า "อาหารเส้น", "ไม่ใช้อุปกรณ์ร้อน" vs "ไม่ใช้ความร้อน")
- อ้างอิงสูตร / ความคิดเห็นด้วย `id` ไม่ใช่ชื่อ (ตอนนี้ like/comment ใน Flutter ผูกกับชื่อสูตร)
- Android emulator เรียก server เครื่องตัวเองที่ `http://10.0.2.2:3000/api`, เครื่องจริงใช้ IP ของคอมในวง Wi-Fi เดียวกัน
- เปิดแอปครั้งแรก: เรียก `GET /api/auth/me` → ถ้า `role == "admin"` ไปหน้า 26, ไม่งั้นไปหน้า 05
