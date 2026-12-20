/* =====================================================
   DEMO 1: Dirty Read  (READ UNCOMMITTED vs READ COMMITTED)
   افتح نافذتين Query في SSMS (Window 1 و Window 2)
   قبل البداية شغّل:  EXEC sp_ResetDemo;
   ===================================================== */

------------------------------------------------------
-- [Window 1] ابدأ transaction ومتعملش commit
------------------------------------------------------
USE cinema_db;
BEGIN TRAN;
UPDATE customers SET wallet_balance = wallet_balance + 5000 WHERE customer_id = 1;
SELECT customer_id, wallet_balance FROM customers WHERE customer_id = 1;  -- 6000 (لسه مش committed)
-- ⛔ متقفلش النافذة ومتعملش commit

------------------------------------------------------
-- [Window 2] جزء A: READ UNCOMMITTED  => Dirty Read
------------------------------------------------------
USE cinema_db;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT customer_id, wallet_balance FROM customers WHERE customer_id = 1; -- 6000 ❌ قيمة لم تتأكد!

------------------------------------------------------
-- [Window 1] ارجع في كلامك
------------------------------------------------------
ROLLBACK;

------------------------------------------------------
-- [Window 2] اقرأ تاني
------------------------------------------------------
SELECT customer_id, wallet_balance FROM customers WHERE customer_id = 1; -- 1000
-- النتيجة: Window 2 شاف رقم 6000 عمره ما اتسجل فعلاً = Dirty Read

/* =====================================================
   جزء B: READ COMMITTED (الـ default في SQL Server)
   كرر الخطوات: Window 1 يعمل UPDATE بدون commit
   ===================================================== */
-- [Window 1]
BEGIN TRAN;
UPDATE customers SET wallet_balance = wallet_balance + 5000 WHERE customer_id = 1;

-- [Window 2]
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT customer_id, wallet_balance FROM customers WHERE customer_id = 1;
-- ⏳ الـ Query هتفضل "Executing..." (متقفلة) لحد ما Window 1 تخلص.
-- ملاحظة مهمة: SQL Server بيمنع Dirty Read بالـ BLOCKING (locks)،
-- مش بإرجاع القيمة القديمة زي MySQL (اللي بيستخدم MVCC).

-- [Window 1]
ROLLBACK;
-- [Window 2] هتتحرر وتظهر 1000 فوراً.

/* =====================================================
   جزء C (اختياري): SNAPSHOT = قراءة القيمة القديمة من غير blocking
   زي سلوك MySQL المذكور في الملف
   ===================================================== */
-- [أي نافذة] مرة واحدة بس:
-- ALTER DATABASE cinema_db SET ALLOW_SNAPSHOT_ISOLATION ON;

-- [Window 1]
BEGIN TRAN;
UPDATE customers SET wallet_balance = wallet_balance + 5000 WHERE customer_id = 1;

-- [Window 2]
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRAN;
SELECT wallet_balance FROM customers WHERE customer_id = 1;  -- 1000 فوراً، من غير انتظار
COMMIT;

-- [Window 1]
ROLLBACK;
