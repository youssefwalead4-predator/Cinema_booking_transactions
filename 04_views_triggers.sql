USE cinema_db;
GO

-- الكراسي المتاحة لكل عرض
CREATE VIEW vw_AvailableSeats AS
SELECT st.showtime_id, m.title, h.hall_name, st.start_time,
       COUNT(CASE WHEN s.status = 'Available' THEN 1 END) AS available_seats,
       COUNT(*) AS total_seats
FROM showtimes st
JOIN movies m ON m.movie_id = st.movie_id
JOIN halls h  ON h.hall_id = st.hall_id
JOIN seats s  ON s.showtime_id = st.showtime_id
GROUP BY st.showtime_id, m.title, h.hall_name, st.start_time;
GO

-- تصنيف العملاء بـ CASE...WHEN
CREATE VIEW vw_CustomerReport AS
SELECT x.customer_id, x.full_name, x.wallet_balance, x.total_spent,
       CASE WHEN x.total_spent >= 500 THEN 'VIP'
            WHEN x.total_spent > 0    THEN 'Regular'
            ELSE 'New' END AS category
FROM (
    SELECT c.customer_id, c.full_name, c.wallet_balance,
           ISNULL(SUM(CASE WHEN b.status = 'Confirmed' THEN b.total_amount END), 0) AS total_spent
    FROM customers c
    LEFT JOIN bookings b ON b.customer_id = c.customer_id
    GROUP BY c.customer_id, c.full_name, c.wallet_balance
) x;
GO

-- Trigger: يسجل أي تغيير في حالة الحجز
CREATE TRIGGER trg_BookingStatus ON bookings AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO transaction_log (transaction_type, description, amount)
    SELECT 'Status Change',
           CONCAT(N'Booking #', i.booking_id, N': ', d.status, N' -> ', i.status),
           i.total_amount
    FROM inserted i JOIN deleted d ON d.booking_id = i.booking_id
    WHERE i.status <> d.status;
END
GO
