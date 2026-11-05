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
npm run dev                 # http://localhost:3000/api
```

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

## ทดสอบ API

```bash
npm test     # Jest + Supertest 90 tests — ใช้ DB แยกชื่อ dorm_kitchen_test (สร้างให้อัตโนมัติ)
```

Postman: import `postman/DormKitchen.postman_collection.json` แล้วกด **Run collection** (รัน `npm run db:setup` ก่อนเพื่อให้ข้อมูลตรง) — token จะถูกเก็บให้อัตโนมัติหลัง Login

## โครงสร้างโฟลเดอร์

```
database/       schema.sql, seed.sql
scripts/        db-setup.js
src/
  config/       env.js, db.js (connection pool + transaction helper)
  models/       userModel, recipeModel, favoriteModel, lookupModel, deletionLogModel   ← SQL อยู่ที่นี่เท่านั้น
  controllers/  auth, recipe, favorite, profile, admin, lookup                        ← business logic
  routes/       แต่ละ resource + index.js
  middleware/   auth (JWT + role), ownership, upload (รูป), errorHandler
  validators/   ตรวจข้อมูล input
  utils/        AppError, asyncHandler, serialize
tests/          Jest + Supertest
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
| 401 | `UNAUTHORIZED` / `INVALID_TOKEN` / `TOKEN_EXPIRED` | ไม่มี token / token ผิด / หมดอายุ → พาไปหน้า Login |
| 401 | `INVALID_CREDENTIALS` | username หรือรหัสผ่านผิด (ข้อความเดียวกันทั้งสองกรณี) |
| 403 | `FORBIDDEN` | ไม่ใช่เจ้าของสูตร / ไม่ใช่ admin |
| 404 | `NOT_FOUND` | ไม่พบข้อมูล |
| 409 | `ACCOUNT_EXISTS`, `LAST_ADMIN` | username/email ซ้ำ, ถอด admin คนสุดท้าย |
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
| POST | `/api/auth/register` | 03 | `{ username, email, displayName, password, confirmPassword, acceptTerms: true }` → `201 { token, user }` · role = user เสมอ |
| POST | `/api/auth/login` | 02, 04 | `{ username, password }` → `{ token, user }` |
| POST | `/api/auth/logout` 🔒 | 19 | แอปลบ token ที่เก็บไว้ |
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
| `sort` | `latest` · `relevance` · `cost` · `time` | ค่าเริ่มต้น: `relevance` ถ้ามี `q`, ไม่งั้น `latest` |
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
บังคับ: `title` (≤80), `categoryId`, `equipmentIds` (≥1), `cookTimeMin` (1–600), `costBaht` (0–10000), `servings` (1–50), `ingredients` (≥1), `steps` (≥1)
แนะนำ flow ในแอป: `POST /recipes` (JSON) → ได้ `id` → ถ้ามีรูปค่อย `POST /recipes/:id/image`

ตัวอย่าง recipe ที่ได้กลับ
```json
{
  "id": 2, "title": "ข้าวไข่ข้นนมสด", "description": "...", "imageUrl": "/uploads/recipes/xxx.jpg",
  "cookTimeMin": 10, "costBaht": 35, "servings": 1,
  "category": { "id": 1, "code": "rice", "name": "จานข้าว" },
  "equipment": [ { "id": 1, "code": "microwave", "name": "ไมโครเวฟ" } ],
  "author": { "id": 2, "username": "chanan", "displayName": "Chanan", "avatarUrl": null },
  "isOwner": true, "isFavorite": false,
  "createdAt": "2026-10-30T05:00:00.000Z", "updatedAt": "...",
  "otherEquipment": "ชามทนความร้อน, ส้อม", "tip": "...",
  "ingredients": [ { "name": "ข้าวสวย", "amount": "1 ถ้วย" } ],
  "steps": [ { "stepNo": 1, "title": "ผสมไข่ให้เข้ากัน", "instruction": "..." } ]
}
```
(หน้า list จะไม่มี `otherEquipment`, `tip`, `ingredients`, `steps`) — รูปเปิดได้ที่ `http://<host>:3000` + `imageUrl`

### Favorites 🔒
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/favorites` | 16, 30A | สูตรที่บันทึกไว้ (ใช้ `q`, `equipment` ได้เหมือนด้านบน) |
| PUT | `/api/favorites/:recipeId` | 08, 23 | บันทึก (กดซ้ำได้ ไม่ error) |
| DELETE | `/api/favorites/:recipeId` | 16 | เอาออก |

### Profile 🔒
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/profile` | 17 | `{ user, stats: { recipeCount, favoriteCount } }` |
| PATCH | `/api/profile` | 18 | `{ displayName?, bio? }` (bio ≤ 160) — แก้ username/email/role ไม่ได้ |
| POST | `/api/profile/avatar` | 18 | multipart field `image` |
| GET | `/api/profile/recipes` | 17 | สูตรของฉัน |

### Admin 🔒 (role = admin เท่านั้น ไม่งั้นได้ 403)
| Method | Path | หน้า | คำอธิบาย |
|---|---|---|---|
| GET | `/api/admin/overview` | 26 | `{ totalRecipes, users: { all, user, admin }, latestRecipes }` |
| GET | `/api/admin/recipes` | 27 | เหมือน `/recipes` + `author.email`, `author.role`, `pagination.totalAll` · `?author=<userId>` |
| GET | `/api/admin/recipes/:id` | 28 | รายละเอียด + ข้อมูลเจ้าของ |
| DELETE | `/api/admin/recipes/:id` | 28 | `{ reason: "duplicate" \| "not_food" \| "inappropriate" \| "other", note? }` → ลบ + บันทึก log |
| GET | `/api/admin/deletion-logs` | – | ประวัติการลบโดย admin |
| GET | `/api/admin/users` | 29 | `?q=&role=user\|admin` · มี `counts`, `recipeCount`, `isCurrentUser` |
| PATCH | `/api/admin/users/:id/role` | 29 | `{ role: "user" \| "admin" }` · เปลี่ยนบทบาทตัวเองไม่ได้ · ถอด admin คนสุดท้ายไม่ได้ |

## ความปลอดภัยที่ทำไว้

- รหัสผ่าน hash ด้วย **argon2id** (m=19 MiB, t=2, p=1 ตาม OWASP) — ไม่ส่ง hash ออกไปทาง API
- Login ผิดได้ข้อความเดียวกันไม่ว่า username หรือรหัสผ่านผิด และใช้เวลาใกล้เคียงกัน (กันการเดาว่ามี username นี้ไหม)
- JWT (HS256) — ทุก request โหลด user จาก DB ใหม่ ดังนั้นถ้า admin ถูกถอดสิทธิ์ token เก่าก็ใช้หน้า admin ไม่ได้ทันที
- สิทธิ์ตรวจที่ server ทุกครั้ง: เจ้าของสูตร (`requireRecipeOwner`), admin (`requireRole('admin')`) — ไม่พึ่งการซ่อนปุ่มในแอป
- role ตอนสมัครเป็น `user` เสมอ, `authorId`/`role` ที่แอปส่งมาจะถูกเมิน
- ตรวจไฟล์รูปจาก magic bytes จริง (JPG/PNG) ไม่ใช่แค่นามสกุล, จำกัด 5 MB
- SQL ใช้ placeholder ทั้งหมด (กัน SQL injection), escape `%` `_` ในคำค้น
- rate limit login/register, helmet, จำกัดขนาด JSON body

## หมายเหตุสำหรับทีม Frontend

- เก็บ token ด้วย `flutter_secure_storage` ไม่ใช่ SharedPreferences
- ถ้าได้ 401 จาก endpoint ไหนก็ตาม → ลบ token แล้วพาไปหน้า Login
- Android emulator เรียก server เครื่องตัวเองที่ `http://10.0.2.2:3000/api`, เครื่องจริงใช้ IP ของคอมในวง Wi-Fi เดียวกัน
- เปิดแอปครั้งแรก: เรียก `GET /api/auth/me` → ถ้า `role == "admin"` ไปหน้า 26, ไม่งั้นไปหน้า 05
