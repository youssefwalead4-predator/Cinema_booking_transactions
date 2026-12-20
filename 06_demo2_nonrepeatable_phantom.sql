/* =====================================================
   DEMO 2: Non-Repeatable Read + Phantom Read
   قبل البداية:  EXEC sp_ResetDemo;
   ===================================================== */

/* ---------- جزء A: Non-Repeatable Read تحت READ COMMITTED ---------- */
-- [Window 1]
USE cinema_db;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
BEGIN TRAN;
SELECT wallet_balance FROM customers WHERE customer_id = 1;   -- 1000

-- [Window 2] (autocommit)
USE cinema_db;
UPDATE customers SET wallet_balance = wallet_balance - 100 WHERE customer_id = 1;

-- [Window 1] نفس الـ SELECT
SELECT wallet_balance FROM customers WHERE customer_id = 1;   -- 900 ❌ نفس القراءة ادّت نتيجتين!
COMMIT;

EXEC sp_ResetDemo;   -- رجّع الرصيد

/* ---------- جزء B: REPEATABLE READ يمنعها ---------- */
-- [Window 1]
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRAN;
SELECT wallet_balance FROM customers WHERE customer_id = 1;   -- 1000

-- [Window 2]
UPDATE customers SET wallet_balance = wallet_balance - 100 WHERE customer_id = 1;
-- ⏳ بتتقفل! لأن Window 1 ماسكة shared lock على الصف لحد الـ COMMIT

-- [Window 1]
SELECT wallet_balance FROM customers WHERE customer_id = 1;   -- لسه 1000 ✓
COMMIT;
-- [Window 2] دلوقتي بس اتنفذ الـ UPDATE.

EXEC sp_ResetDemo;

/* ---------- جزء C: Phantom Read تحت REPEATABLE READ ---------- */
-- [Window 1]
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
BEGIN TRAN;
SELECT COUNT(*) AS free_seats FROM seats
WHERE showtime_id = 1 AND status = 'Available';               -- 40

-- [Window 2] أضف كرسي جديد
INSERT INTO seats (showtime_id, seat_label) VALUES (1, 'Z9');  -- نجح (مفيش قفل على الصفوف الجديدة)

-- [Window 1]
SELECT COUNT(*) AS free_seats FROM seats
WHERE showtime_id = 1 AND status = 'Available';               -- 41 ❌ صف "شبح" ظهر
COMMIT;

/* ---------- جزء D: SERIALIZABLE يمنع الـ Phantom ---------- */
DELETE FROM seats WHERE seat_label = 'Z9';

-- [Window 1]
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRAN;
SELECT COUNT(*) AS free_seats FROM seats
WHERE showtime_id = 1 AND status = 'Available';               -- 40

-- [Window 2]
INSERT INTO seats (showtime_id, seat_label) VALUES (1, 'Z9');
-- ⏳ بتتقفل (key-range lock) لحد ما Window 1 تعمل COMMIT

-- [Window 1]
COMMIT;
-- [Window 2] اتنفذ دلوقتي.

-- تنضيف
DELETE FROM seats WHERE seat_label = 'Z9';
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

/* ملخص للمعيدة:
   READ UNCOMMITTED : Dirty ✔  NonRepeatable ✔  Phantom ✔
   READ COMMITTED   : Dirty ✘  NonRepeatable ✔  Phantom ✔   (default SQL Server)
   REPEATABLE READ  : Dirty ✘  NonRepeatable ✘  Phantom ✔   (default MySQL InnoDB*)
   SERIALIZABLE     : Dirty ✘  NonRepeatable ✘  Phantom ✘
   (✔ = المشكلة ممكن تحصل)   *InnoDB بيمنع الـ phantom غالباً بـ next-key locks
*/
