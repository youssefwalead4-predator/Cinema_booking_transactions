/* =====================================================
   DEMO 3: Double Booking (نفس الكرسي من شخصين)
   قبل البداية:  EXEC sp_ResetDemo;
   ===================================================== */

-- [Window 1]  أحمد بيحجز A1 و A2 (والـ procedure هتستنى 15 ثانية قبل ما تخلص)
USE cinema_db;
EXEC sp_BookSeats @customer_id = 1, @showtime_id = 1,
                  @seat_labels = N'A1,A2', @debug_delay = '00:00:15';

-- [Window 2]  شغّلها فوراً بعد Window 1: سارة عايزة A2 و A3
USE cinema_db;
EXEC sp_BookSeats @customer_id = 2, @showtime_id = 1,
                  @seat_labels = N'A2,A3';
-- ⏳ هتستنى (UPDLOCK على A2). لما Window 1 تخلص:
-- ❌ Msg 50002: واحد أو أكتر من الكراسي محجوز أو غير موجود
-- ومحدش اتخصم منه حاجة (ROLLBACK كامل) ومفيش Double Booking.

-- تحقق
SELECT * FROM seats WHERE showtime_id = 1 AND seat_label IN ('A1','A2','A3');
SELECT customer_id, wallet_balance FROM customers;        -- أحمد 840، سارة 1000
SELECT * FROM transaction_log ORDER BY log_id;            -- Booking + Booking Failed

/* ---------- جزء B: LOCK_TIMEOUT ---------- */
-- [Window 1]
EXEC sp_BookSeats 1, 1, N'B1,B2', @debug_delay = '00:00:20';

-- [Window 2]
SET LOCK_TIMEOUT 3000;        -- استنى 3 ثواني بس
EXEC sp_BookSeats 2, 1, N'B2';
-- ❌ Msg 1222: Lock request time out period exceeded
SET LOCK_TIMEOUT -1;          -- رجّعه للوضع الافتراضي (انتظار بلا حدود)

/* ---------- جزء C: اختبار الحجز من الـ Python مرتين في نفس اللحظة ---------- */
-- افتح الموقع في متصفحين بحسابين مختلفين، واختار نفس الكرسي، واضغط حجز.
-- واحد بس هينجح.
