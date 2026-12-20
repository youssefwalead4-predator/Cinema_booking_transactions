USE cinema_db;

-- آخر العمليات (حجز، شحن، تحويل، إلغاء)
SELECT TOP 10 * FROM transaction_log ORDER BY log_id DESC;

-- أرصدة العملاء
SELECT * FROM customers;

-- آخر الحجوزات وكراسيها
SELECT TOP 10 b.booking_id, c.full_name, s.seat_label,
       b.total_amount, b.status, b.booking_date
FROM bookings b
JOIN customers c ON c.customer_id = b.customer_id
LEFT JOIN booking_seats bs ON bs.booking_id = b.booking_id
LEFT JOIN seats s ON s.seat_id = bs.seat_id
ORDER BY b.booking_id DESC;