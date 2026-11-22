-- =====================================================================
-- อัปเดตตาราง reports ของฐานข้อมูลเดิม โดยไม่ต้องลบข้อมูล
-- (ถ้าไม่มีข้อมูลสำคัญ ใช้ `npm run db:setup` ได้เลย ง่ายกว่า)
--
-- แยกข้อมูลที่เคยปนกันในช่อง subject / reported_user_id ออกเป็น
--   ใครรายงาน (reporter_id) | รายงานอะไร (target_type, target_snapshot)
--   ของใคร (target_owner_id) | เรื่องอะไร (reason, detail)
--
-- วิธีรัน (phpMyAdmin → เลือก DB dorm_kitchen → แท็บ SQL → วางทั้งไฟล์ → Go)
-- =====================================================================

ALTER TABLE reports
  ADD COLUMN target_type ENUM('recipe','comment','user','app') NOT NULL DEFAULT 'app' AFTER reporter_id,
  ADD COLUMN target_snapshot VARCHAR(1000) NULL AFTER comment_id,
  ADD COLUMN target_owner_id INT UNSIGNED NULL AFTER target_snapshot,
  CHANGE COLUMN category reason ENUM('recipe','comment','user','bug','other') NOT NULL;

-- รายงานอะไร
UPDATE reports SET target_type = CASE
  WHEN comment_id IS NOT NULL THEN 'comment'
  WHEN recipe_id IS NOT NULL THEN 'recipe'
  WHEN reported_user_id IS NOT NULL THEN 'user'
  ELSE 'app' END;

-- ของใคร + สำเนาข้อความ ณ ตอนนี้
UPDATE reports r LEFT JOIN comments c ON c.id = r.comment_id
  SET r.target_owner_id = c.user_id, r.target_snapshot = c.body, r.recipe_id = COALESCE(r.recipe_id, c.recipe_id)
  WHERE r.target_type = 'comment';
UPDATE reports r LEFT JOIN recipes rc ON rc.id = r.recipe_id
  SET r.target_owner_id = rc.author_id, r.target_snapshot = rc.title
  WHERE r.target_type = 'recipe';
UPDATE reports r LEFT JOIN users u ON u.id = r.reported_user_id
  SET r.target_owner_id = r.reported_user_id, r.target_snapshot = u.display_name
  WHERE r.target_type = 'user';
-- ต้นฉบับถูกลบไปแล้ว → ใช้หัวข้อเดิมเป็นสำเนา
UPDATE reports SET target_snapshot = subject WHERE target_snapshot IS NULL AND subject IS NOT NULL AND target_type <> 'app';

ALTER TABLE reports
  DROP FOREIGN KEY fk_reports_user,
  DROP COLUMN reported_user_id,
  DROP COLUMN subject,
  MODIFY COLUMN reason ENUM('recipe','comment','user','bug','other') NOT NULL AFTER target_owner_id,
  MODIFY COLUMN detail VARCHAR(1000) NOT NULL AFTER reason,
  ADD KEY idx_reports_target (target_type, status),
  ADD KEY idx_reports_owner (target_owner_id),
  ADD CONSTRAINT fk_reports_owner FOREIGN KEY (target_owner_id) REFERENCES users(id) ON DELETE SET NULL;
