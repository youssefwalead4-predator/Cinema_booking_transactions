/* =====================================================
   DEMO 5: COMMIT / ROLLBACK / SAVEPOINT / TRY...CATCH
   قبل البداية:  EXEC sp_ResetDemo;     (كل عميل 1000)
   ===================================================== */
USE cinema_db;

/* ---------- جزء A: COMMIT ---------- */
SELECT customer_id, full_name, wallet_balance FROM customers;
BEGIN TRAN;
    UPDATE customers SET wallet_balance = wallet_balance - 200 WHERE customer_id = 1;
    UPDATE customers SET wallet_balance = wallet_balance + 200 WHERE customer_id = 2;
    INSERT INTO transaction_log (transaction_type, description, amount)
    VALUES ('Transfer','Ahmed to Sara',200);
    SELECT customer_id, wallet_balance FROM customers;     -- 800 / 1200 (لسه مش نهائي)
COMMIT;

/* ---------- جزء B: ROLLBACK ---------- */
BEGIN TRAN;
    UPDATE customers SET wallet_balance = wallet_balance - 100 WHERE customer_id = 1;
    SELECT wallet_balance FROM customers WHERE customer_id = 1;   -- 700
ROLLBACK;
SELECT wallet_balance FROM customers WHERE customer_id = 1;       -- 800 رجع

/* ---------- جزء C: SAVEPOINT (SAVE TRAN / ROLLBACK TRAN name) ---------- */
SELECT customer_id, wallet_balance FROM customers;    -- 800 / 1200 / 1000
BEGIN TRAN;
    UPDATE customers SET wallet_balance = wallet_balance - 200 WHERE customer_id = 1;
    UPDATE customers SET wallet_balance = wallet_balance + 200 WHERE customer_id = 2;
    SAVE TRANSACTION Point1;

    UPDATE customers SET wallet_balance = wallet_balance - 500 WHERE customer_id = 2;
    UPDATE customers SET wallet_balance = wallet_balance + 500 WHERE customer_id = 3;
    SAVE TRANSACTION Point2;

    -- عملية غلط: عمر بيحول 1200 لأحمد
    UPDATE customers SET wallet_balance = wallet_balance - 1200 WHERE customer_id = 3;
    UPDATE customers SET wallet_balance = wallet_balance + 1200 WHERE customer_id = 1;
    SELECT customer_id, wallet_balance FROM customers;    -- شوف الغلط

    ROLLBACK TRANSACTION Point2;                          -- رجوع لـ Point2 بس
    SELECT customer_id, wallet_balance FROM customers;    -- أول عمليتين لسه موجودين
COMMIT;
SELECT customer_id, wallet_balance FROM customers;        -- 600 / 900 / 1500 (مجموع 3000: ثابت)

/* ---------- جزء D: الـ CHECK constraint + TRY...CATCH ---------- */
-- ملحوظة: في SQL Server الـ UPDATE اللي بيخلّي الرصيد سالب بيفشل فوراً
-- (مش بيدخل رصيد سالب وبعدين نعمل rollback زي ما MySQL guide بيشرح)
BEGIN TRY
    BEGIN TRAN;
        UPDATE customers SET wallet_balance = wallet_balance + 100 WHERE customer_id = 2;
        UPDATE customers SET wallet_balance = wallet_balance - 5000 WHERE customer_id = 1; -- ❌ CHECK
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT ERROR_NUMBER() AS err_no, ERROR_MESSAGE() AS err_msg;     -- 547
END CATCH
SELECT customer_id, wallet_balance FROM customers;   -- مفيش تغيير: الـ +100 اتلغى كمان (Atomicity)

/* ---------- جزء E: حجز بـ Savepoint لكل كرسي ---------- */
EXEC sp_ResetDemo;
EXEC sp_BookSeatsPartial 1, 1, N'A1,A2,A3';           -- 3 كراسي كلها تنجح
EXEC sp_BookSeatsPartial 2, 1, N'A2,A3,A4';           -- A2,A3 محجوزين: بيتعدوا، A4 بس بيتحجز
SELECT * FROM transaction_log ORDER BY log_id;

-- الرصيد ينتهي في النص:
UPDATE customers SET wallet_balance = 100 WHERE customer_id = 3;   -- 100 = كرسي واحد بس (80)
EXEC sp_BookSeatsPartial 3, 1, N'B1,B2,B3';
-- B1 اتحجز، B2 رصيد مش كفاية: rollback للـ savepoint بتاعه والحلقة بتقف
SELECT seat_label, status FROM seats WHERE showtime_id = 1 AND seat_label IN ('B1','B2','B3');
