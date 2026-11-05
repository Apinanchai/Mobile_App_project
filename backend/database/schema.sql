-- =====================================================================
-- Dorm Kitchen — MySQL schema (MySQL 8.0+ / MariaDB 10.6+)
-- Run inside the target database, e.g.:
--   CREATE DATABASE dorm_kitchen CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
--   USE dorm_kitchen;
--   SOURCE database/schema.sql;
-- Or simply: npm run db:setup
-- =====================================================================

SET FOREIGN_KEY_CHECKS = 0;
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
  created_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_recipes_author (author_id),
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
