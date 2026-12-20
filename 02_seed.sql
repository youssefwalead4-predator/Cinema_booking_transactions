USE cinema_db;
GO
INSERT INTO movies (title, duration_min) VALUES
 (N'Inception',148),(N'Interstellar',169),(N'The Dark Knight',152);

INSERT INTO halls (hall_name, total_rows, seats_per_row) VALUES
 (N'Hall 1',5,8),(N'Hall 2',6,10);

INSERT INTO showtimes (movie_id, hall_id, start_time, ticket_price) VALUES
 (1,1,DATEADD(DAY,1,GETDATE()),80),
 (2,1,DATEADD(DAY,2,GETDATE()),90),
 (3,2,DATEADD(DAY,1,GETDATE()),100),
 (1,2,DATEADD(DAY,3,GETDATE()),70);

INSERT INTO customers (full_name, email, wallet_balance) VALUES
 (N'Ahmed','ahmed@test.com',1000),
 (N'Sara','sara@test.com',1000),
 (N'Omar','omar@test.com',1000);

-- توليد الكراسي (A1..) لكل عرض حسب مقاسات القاعة
;WITH n AS (
    SELECT 1 AS n UNION ALL SELECT n + 1 FROM n WHERE n < 26
)
INSERT INTO seats (showtime_id, seat_label)
SELECT st.showtime_id, CONCAT(CHAR(64 + r.n), c.n)
FROM showtimes st
JOIN halls h ON h.hall_id = st.hall_id
JOIN n r ON r.n <= h.total_rows
JOIN n c ON c.n <= h.seats_per_row;
GO
SELECT COUNT(*) AS total_seats FROM seats;
GO
