-- =====================================================================
-- Dorm Kitchen — MySQL schema (MySQL 8.0+ / MariaDB 10.6+)
-- Run inside the target database, e.g.:
--   CREATE DATABASE dorm_kitchen CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
--   USE dorm_kitchen;
--   SOURCE database/schema.sql;
-- Or simply: npm run db:setup
-- =====================================================================

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS notifications;
DROP TABLE IF EXISTS reports;
DROP TABLE IF EXISTS comment_likes;
DROP TABLE IF EXISTS comments;
DROP TABLE IF EXISTS recipe_likes;
DROP TABLE IF EXISTS recipe_deletion_logs;
DROP TABLE IF EXISTS favorites;
DROP TABLE IF EXISTS recipe_steps;
DROP TABLE IF EXISTS recipe_ingredients;
DROP TABLE IF EXISTS recipe_equipment;
DROP TABLE IF EXISTS recipes;
DROP TABLE IF EXISTS equipment;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS users;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- users: login with username + password (argon2id hash)
-- role is always 'user' on register; only an admin can change it.
-- ---------------------------------------------------------------------
CREATE TABLE users (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  username       VARCHAR(30)  NOT NULL,
  email          VARCHAR(255) NOT NULL,
  password_hash  VARCHAR(255) NOT NULL,
  display_name   VARCHAR(50)  NOT NULL,
  bio            VARCHAR(160) NULL,
  avatar_url     VARCHAR(255) NULL,
  role           ENUM('user','admin') NOT NULL DEFAULT 'user',
  token_version  INT UNSIGNED NOT NULL DEFAULT 0,   -- +1 on logout / password change -> old JWTs stop working
  created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_users_username (username),
  UNIQUE KEY uq_users_email (email),
  KEY idx_users_role (role)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Lookup tables (fixed lists shown as chips in the UI)
-- ---------------------------------------------------------------------
CREATE TABLE categories (
  id    TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code  VARCHAR(30) NOT NULL,
  name  VARCHAR(50) NOT NULL,
  UNIQUE KEY uq_categories_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE equipment (
  id    TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code  VARCHAR(30) NOT NULL,
  name  VARCHAR(50) NOT NULL,
  UNIQUE KEY uq_equipment_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- recipes
-- ---------------------------------------------------------------------
CREATE TABLE recipes (
  id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  author_id        INT UNSIGNED NOT NULL,
  category_id      TINYINT UNSIGNED NOT NULL,
  title            VARCHAR(80)  NOT NULL,
  description      VARCHAR(255) NULL,
  image_url        VARCHAR(255) NULL,
  other_equipment  VARCHAR(255) NULL,          -- free text, e.g. "ชามทนความร้อน, ส้อม"
  cook_time_min    SMALLINT UNSIGNED NOT NULL,
  cost_baht        DECIMAL(7,2) UNSIGNED NOT NULL,
  servings         TINYINT UNSIGNED NOT NULL DEFAULT 1,
  tip              VARCHAR(255) NULL,
  is_easy          TINYINT(1) NOT NULL DEFAULT 0,  -- ป้าย "ทำง่าย"
  created_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_recipes_author (author_id),
  KEY idx_recipes_easy (is_easy),
  KEY idx_recipes_category (category_id),
  KEY idx_recipes_cost (cost_baht),
  KEY idx_recipes_time (cook_time_min),
  KEY idx_recipes_created (created_at),
  CONSTRAINT fk_recipes_author   FOREIGN KEY (author_id)   REFERENCES users(id)      ON DELETE CASCADE,
  CONSTRAINT fk_recipes_category FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT,
  CONSTRAINT chk_recipes_time     CHECK (cook_time_min BETWEEN 1 AND 600),
  CONSTRAINT chk_recipes_servings CHECK (servings BETWEEN 1 AND 50)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- many-to-many: a recipe can use several main appliances
CREATE TABLE recipe_equipment (
  recipe_id     INT UNSIGNED NOT NULL,
  equipment_id  TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (recipe_id, equipment_id),
  KEY idx_re_equipment (equipment_id),
  CONSTRAINT fk_re_recipe    FOREIGN KEY (recipe_id)    REFERENCES recipes(id)   ON DELETE CASCADE,
  CONSTRAINT fk_re_equipment FOREIGN KEY (equipment_id) REFERENCES equipment(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE recipe_ingredients (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  recipe_id   INT UNSIGNED NOT NULL,
  name        VARCHAR(80) NOT NULL,
  amount      VARCHAR(30) NOT NULL,          -- "2 ฟอง", "1 ช้อนโต๊ะ"
  sort_order  SMALLINT UNSIGNED NOT NULL,
  KEY idx_ri_recipe (recipe_id, sort_order),
  KEY idx_ri_name (name),
  CONSTRAINT fk_ri_recipe FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE recipe_steps (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  recipe_id    INT UNSIGNED NOT NULL,
  step_no      SMALLINT UNSIGNED NOT NULL,
  title        VARCHAR(80) NOT NULL,
  instruction  TEXT NOT NULL,
  UNIQUE KEY uq_rs_recipe_step (recipe_id, step_no),
  CONSTRAINT fk_rs_recipe FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- favorites: deleting a recipe or a user removes the favorite rows
-- ---------------------------------------------------------------------
CREATE TABLE favorites (
  user_id     INT UNSIGNED NOT NULL,
  recipe_id   INT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, recipe_id),
  KEY idx_fav_recipe (recipe_id),
  CONSTRAINT fk_fav_user   FOREIGN KEY (user_id)   REFERENCES users(id)   ON DELETE CASCADE,
  CONSTRAINT fk_fav_recipe FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Audit log when an admin deletes someone else's recipe (screen 28).
-- recipe_id has no FK on purpose: the recipe row no longer exists.
-- ---------------------------------------------------------------------
CREATE TABLE recipe_deletion_logs (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  recipe_id     INT UNSIGNED NOT NULL,
  recipe_title  VARCHAR(80)  NOT NULL,
  owner_id      INT UNSIGNED NULL,
  admin_id      INT UNSIGNED NULL,
  reason        ENUM('duplicate','not_food','inappropriate','other') NOT NULL,
  note          VARCHAR(255) NULL,
  deleted_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_rdl_deleted (deleted_at),
  CONSTRAINT fk_rdl_owner FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_rdl_admin FOREIGN KEY (admin_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Likes on recipes (one per user per recipe)
-- ---------------------------------------------------------------------
CREATE TABLE recipe_likes (
  user_id     INT UNSIGNED NOT NULL,
  recipe_id   INT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, recipe_id),
  KEY idx_rl_recipe (recipe_id),
  CONSTRAINT fk_rl_user   FOREIGN KEY (user_id)   REFERENCES users(id)   ON DELETE CASCADE,
  CONSTRAINT fk_rl_recipe FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Comments with nested replies (parent_id -> comments.id, any depth).
-- reply_to_user_id = whose comment this reply answers ("ตอบกลับ @ชื่อ").
-- Deleting a comment deletes its whole reply thread.
-- ---------------------------------------------------------------------
CREATE TABLE comments (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  recipe_id         INT UNSIGNED NOT NULL,
  user_id           INT UNSIGNED NOT NULL,
  parent_id         INT UNSIGNED NULL,
  reply_to_user_id  INT UNSIGNED NULL,
  body              VARCHAR(500) NOT NULL,
  is_edited         TINYINT(1) NOT NULL DEFAULT 0,
  created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_comments_recipe (recipe_id, created_at),
  KEY idx_comments_parent (parent_id),
  CONSTRAINT fk_comments_recipe   FOREIGN KEY (recipe_id)        REFERENCES recipes(id)  ON DELETE CASCADE,
  CONSTRAINT fk_comments_user     FOREIGN KEY (user_id)          REFERENCES users(id)    ON DELETE CASCADE,
  CONSTRAINT fk_comments_parent   FOREIGN KEY (parent_id)        REFERENCES comments(id) ON DELETE CASCADE,
  CONSTRAINT fk_comments_reply_to FOREIGN KEY (reply_to_user_id) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE comment_likes (
  user_id     INT UNSIGNED NOT NULL,
  comment_id  INT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, comment_id),
  KEY idx_cl_comment (comment_id),
  CONSTRAINT fk_cl_user    FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE,
  CONSTRAINT fk_cl_comment FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- Problem reports sent to admins ("แจ้งปัญหาถึง Admin").
-- แยกเก็บเป็น 4 ส่วนให้ชัดเจน:
--   1) ใครรายงาน        reporter_id
--   2) รายงานอะไร       target_type + recipe_id / comment_id + target_snapshot
--   3) ของใคร           target_owner_id (เจ้าของสูตร / คนเขียนคอมเมนต์ / ผู้ใช้ที่ถูกรายงาน)
--   4) รายงานเรื่องอะไร  reason + detail
-- backend เป็นคนหา target_type / target_owner_id / target_snapshot เอง (ไม่เชื่อค่าจากแอป)
-- ถ้าสูตร / คอมเมนต์ / ผู้ใช้ ถูกลบภายหลัง id จะเป็น NULL แต่ target_snapshot ยังอยู่
-- ---------------------------------------------------------------------
CREATE TABLE reports (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  -- 1) ใครรายงาน
  reporter_id       INT UNSIGNED NULL,
  -- 2) รายงานอะไร: recipe = สูตร, comment = ความคิดเห็น, user = ผู้ใช้, app = ปัญหาของแอป (ไม่ผูกกับอะไร)
  target_type       ENUM('recipe','comment','user','app') NOT NULL DEFAULT 'app',
  recipe_id         INT UNSIGNED NULL,
  comment_id        INT UNSIGNED NULL,
  target_snapshot   VARCHAR(1000) NULL,          -- ชื่อสูตร / ข้อความคอมเมนต์ / ชื่อผู้ใช้ ณ ตอนที่รายงาน
  -- 3) ของใคร
  target_owner_id   INT UNSIGNED NULL,
  -- 4) รายงานเรื่องอะไร (เหตุผล): recipe = สูตรไม่เหมาะสม, comment = ความคิดเห็นไม่เหมาะสม,
  --    user = ผู้ใช้มีพฤติกรรมไม่เหมาะสม, bug = แอปมีปัญหา, other = อื่น ๆ
  reason            ENUM('recipe','comment','user','bug','other') NOT NULL,
  detail            VARCHAR(1000) NOT NULL,      -- รายละเอียดที่ผู้รายงานพิมพ์
  -- การจัดการของ Admin
  status            ENUM('open','resolved') NOT NULL DEFAULT 'open',
  admin_reply       VARCHAR(500) NULL,
  handled_by        INT UNSIGNED NULL,
  resolved_at       TIMESTAMP NULL,
  created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_reports_status (status, created_at),
  KEY idx_reports_reporter (reporter_id),
  KEY idx_reports_target (target_type, status),
  KEY idx_reports_owner (target_owner_id),
  CONSTRAINT fk_reports_reporter FOREIGN KEY (reporter_id)     REFERENCES users(id)    ON DELETE SET NULL,
  CONSTRAINT fk_reports_recipe   FOREIGN KEY (recipe_id)       REFERENCES recipes(id)  ON DELETE SET NULL,
  CONSTRAINT fk_reports_comment  FOREIGN KEY (comment_id)      REFERENCES comments(id) ON DELETE SET NULL,
  CONSTRAINT fk_reports_owner    FOREIGN KEY (target_owner_id) REFERENCES users(id)    ON DELETE SET NULL,
  CONSTRAINT fk_reports_handler  FOREIGN KEY (handled_by)      REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- In-app notifications (กระดิ่งแจ้งเตือนหน้า Home)
-- type: recipe_deleted   = admin ลบสูตรของเรา (message มีเหตุผล)
--       report_resolved  = admin จัดการเรื่องที่เราแจ้งแล้ว (message = คำตอบ admin)
--       recipe_comment   = มีคนแสดงความคิดเห็นในสูตรของเรา
--       comment_reply    = มีคนตอบกลับความคิดเห็นของเรา
--       comment_deleted  = admin ลบความคิดเห็นของเรา
-- recipe_id / comment_id / report_id are plain ids (no FK) so the
-- notification stays even after that item is deleted.
-- ---------------------------------------------------------------------
CREATE TABLE notifications (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id     INT UNSIGNED NOT NULL,
  type        ENUM('recipe_deleted','report_resolved','recipe_comment','comment_reply','comment_deleted') NOT NULL,
  title       VARCHAR(120) NOT NULL,
  message     VARCHAR(500) NULL,
  actor_id    INT UNSIGNED NULL,
  recipe_id   INT UNSIGNED NULL,
  comment_id  INT UNSIGNED NULL,
  report_id   INT UNSIGNED NULL,
  is_read     TINYINT(1) NOT NULL DEFAULT 0,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_notif_user (user_id, is_read, created_at),
  CONSTRAINT fk_notif_user  FOREIGN KEY (user_id)  REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_notif_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
