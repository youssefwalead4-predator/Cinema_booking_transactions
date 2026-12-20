/* =====================================================
   Cinema Booking System - Schema (SQL Server 2017+)
   شغّله الأول. بيمسح cinema_db القديمة ويبنيها من جديد.
   ===================================================== */
USE master;
GO
IF DB_ID('cinema_db') IS NOT NULL
BEGIN
    ALTER DATABASE cinema_db SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE cinema_db;
END
GO
CREATE DATABASE cinema_db;
GO
USE cinema_db;
GO

CREATE TABLE movies (
    movie_id     INT IDENTITY PRIMARY KEY,
    title        NVARCHAR(150) NOT NULL,
    duration_min INT NOT NULL CHECK (duration_min > 0)
);

CREATE TABLE halls (
    hall_id       INT IDENTITY PRIMARY KEY,
    hall_name     NVARCHAR(50) NOT NULL,
    total_rows    INT NOT NULL CHECK (total_rows BETWEEN 1 AND 26),
    seats_per_row INT NOT NULL CHECK (seats_per_row BETWEEN 1 AND 26)
);

CREATE TABLE showtimes (
    showtime_id  INT IDENTITY PRIMARY KEY,
    movie_id     INT NOT NULL REFERENCES movies(movie_id),
    hall_id      INT NOT NULL REFERENCES halls(hall_id),
    start_time   DATETIME2 NOT NULL,
    ticket_price DECIMAL(8,2) NOT NULL CHECK (ticket_price > 0)
);

CREATE TABLE customers (
    customer_id    INT IDENTITY PRIMARY KEY,
    full_name      NVARCHAR(100) NOT NULL,
    email          VARCHAR(100) NOT NULL UNIQUE,
    wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT chk_wallet CHECK (wallet_balance >= 0)
);

CREATE TABLE seats (                       -- كرسي لكل عرض
    seat_id     INT IDENTITY PRIMARY KEY,
    showtime_id INT NOT NULL REFERENCES showtimes(showtime_id),
    seat_label  VARCHAR(5) NOT NULL,       -- A1, B7
    status      VARCHAR(10) NOT NULL DEFAULT 'Available',
    CONSTRAINT chk_seat_status CHECK (status IN ('Available','Booked')),
    CONSTRAINT uq_seat UNIQUE (showtime_id, seat_label)
);

CREATE TABLE bookings (
    booking_id   INT IDENTITY PRIMARY KEY,
    customer_id  INT NOT NULL REFERENCES customers(customer_id),
    showtime_id  INT NOT NULL REFERENCES showtimes(showtime_id),
    total_amount DECIMAL(10,2) NOT NULL,
    status       VARCHAR(10) NOT NULL DEFAULT 'Confirmed',
    booking_date DATETIME2 NOT NULL DEFAULT GETDATE(),
    CONSTRAINT chk_booking_status CHECK (status IN ('Confirmed','Cancelled'))
);

CREATE TABLE booking_seats (
    booking_id INT NOT NULL REFERENCES bookings(booking_id),
    seat_id    INT NOT NULL REFERENCES seats(seat_id),
    PRIMARY KEY (booking_id, seat_id)
);

CREATE TABLE transaction_log (
    log_id           INT IDENTITY PRIMARY KEY,
    transaction_type VARCHAR(50),
    description      NVARCHAR(MAX),
    amount           DECIMAL(10,2),
    transaction_date DATETIME2 NOT NULL DEFAULT GETDATE()
);
GO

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

USE cinema_db;
GO

/* =====================================================
   1) sp_BookSeats  - الحجز الأساسي
   Variables + IF + TRY/CATCH + Transaction + Isolation + Locks
   @debug_delay: للديمو بس (بيوقف التنفيذ قبل الـ COMMIT)
   ===================================================== */
CREATE PROCEDURE sp_BookSeats
    @customer_id INT,
    @showtime_id INT,
    @seat_labels NVARCHAR(200),          -- مثال: 'A1,A2,A3'
    @debug_delay VARCHAR(12) = NULL      -- مثال: '00:00:15'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

    DECLARE @price DECIMAL(8,2), @total DECIMAL(10,2), @count INT;
    DECLARE @booking_id INT, @wallet DECIMAL(10,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @price = ticket_price FROM showtimes WHERE showtime_id = @showtime_id;
        IF @price IS NULL
            THROW 50001, N'العرض غير موجود', 1;

        SELECT DISTINCT LTRIM(RTRIM(value)) AS seat_label
        INTO #wanted
        FROM STRING_SPLIT(@seat_labels, ',')
        WHERE LTRIM(RTRIM(value)) <> '';

        SET @count = (SELECT COUNT(*) FROM #wanted);
        IF @count = 0
            THROW 50004, N'لازم تختار كرسي واحد على الأقل', 1;

        -- اقفل الكراسي المطلوبة (UPDLOCK) وتأكد إنها كلها Available
        IF (SELECT COUNT(*)
            FROM seats s WITH (UPDLOCK, ROWLOCK)
            JOIN #wanted w ON s.seat_label = w.seat_label
            WHERE s.showtime_id = @showtime_id AND s.status = 'Available') <> @count
            THROW 50002, N'واحد أو أكتر من الكراسي محجوز أو غير موجود', 1;

        IF @debug_delay IS NOT NULL WAITFOR DELAY @debug_delay;   -- ديمو فقط

        SET @total = @price * @count;

        SELECT @wallet = wallet_balance
        FROM customers WITH (UPDLOCK)
        WHERE customer_id = @customer_id;

        IF @wallet IS NULL
            THROW 50005, N'العميل غير موجود', 1;
        IF @wallet < @total
            THROW 50003, N'رصيد المحفظة غير كافي', 1;

        UPDATE customers SET wallet_balance = wallet_balance - @total
        WHERE customer_id = @customer_id;

        INSERT INTO bookings (customer_id, showtime_id, total_amount)
        VALUES (@customer_id, @showtime_id, @total);
        SET @booking_id = SCOPE_IDENTITY();

        UPDATE s SET status = 'Booked'
        FROM seats s JOIN #wanted w ON s.seat_label = w.seat_label
        WHERE s.showtime_id = @showtime_id;

        INSERT INTO booking_seats (booking_id, seat_id)
        SELECT @booking_id, s.seat_id
        FROM seats s JOIN #wanted w ON s.seat_label = w.seat_label
        WHERE s.showtime_id = @showtime_id;

        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('Booking', CONCAT(N'Booking #', @booking_id, N' seats: ', @seat_labels), @total);

        COMMIT;
        SELECT @booking_id AS booking_id, @total AS total_paid, 'Success' AS result;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        -- اللوج بعد الـ ROLLBACK عشان ما يتلغيش
        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('Booking Failed', ERROR_MESSAGE(), NULL);
        THROW;
    END CATCH
END
GO

/* =====================================================
   2) sp_BookWithRetry - WHILE + BREAK + CONTINUE
   بيعيد المحاولة لحد 3 مرات لو حصل Deadlock (1205)
   ===================================================== */
CREATE PROCEDURE sp_BookWithRetry
    @customer_id INT, @showtime_id INT, @seat_labels NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @attempt INT = 1, @max INT = 3;

    WHILE @attempt <= @max
    BEGIN
        BEGIN TRY
            EXEC sp_BookSeats @customer_id, @showtime_id, @seat_labels;
            BREAK;                                   -- نجح
        END TRY
        BEGIN CATCH
            IF ERROR_NUMBER() = 1205 AND @attempt < @max
            BEGIN
                INSERT INTO transaction_log (transaction_type, description)
                VALUES ('Deadlock Retry', CONCAT(N'Attempt ', @attempt, N' failed, retrying'));
                SET @attempt += 1;
                WAITFOR DELAY '00:00:00.200';
                CONTINUE;                            -- deadlock: جرّب تاني
            END
            THROW;                                   -- أي خطأ تاني
        END CATCH
    END
END
GO

/* =====================================================
   3) sp_BookSeatsPartial - SAVE TRANSACTION
   كل كرسي له savepoint. الكرسي المحجوز أو اللي مفيش
   رصيد له بيتعمله rollback لوحده والباقي بيكمل.
   ===================================================== */
CREATE PROCEDURE sp_BookSeatsPartial
    @customer_id INT, @showtime_id INT, @seat_labels NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @price DECIMAL(8,2), @booking_id INT, @booked INT = 0;
    DECLARE @i INT = 1, @n INT, @label VARCHAR(5), @rc INT, @skipped NVARCHAR(300) = N'';
    DECLARE @wanted TABLE (id INT IDENTITY(1,1), seat_label VARCHAR(5));

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @price = ticket_price FROM showtimes WHERE showtime_id = @showtime_id;
        IF @price IS NULL THROW 50001, N'العرض غير موجود', 1;
        IF NOT EXISTS (SELECT 1 FROM customers WHERE customer_id = @customer_id)
            THROW 50005, N'العميل غير موجود', 1;

        INSERT INTO @wanted (seat_label)
        SELECT DISTINCT LTRIM(RTRIM(value)) FROM STRING_SPLIT(@seat_labels, ',')
        WHERE LTRIM(RTRIM(value)) <> '';
        SET @n = (SELECT COUNT(*) FROM @wanted);

        INSERT INTO bookings (customer_id, showtime_id, total_amount)
        VALUES (@customer_id, @showtime_id, 0);
        SET @booking_id = SCOPE_IDENTITY();

        WHILE @i <= @n
        BEGIN
            SELECT @label = seat_label FROM @wanted WHERE id = @i;
            SET @i += 1;

            SAVE TRANSACTION before_seat;            -- savepoint لكل كرسي

            UPDATE seats SET status = 'Booked'
            WHERE showtime_id = @showtime_id AND seat_label = @label AND status = 'Available';
            SET @rc = @@ROWCOUNT;
            IF @rc = 0
            BEGIN
                ROLLBACK TRANSACTION before_seat;
                SET @skipped += @label + N'(taken) ';
                CONTINUE;                            -- كمّل باقي الكراسي
            END

            UPDATE customers SET wallet_balance = wallet_balance - @price
            WHERE customer_id = @customer_id AND wallet_balance >= @price;
            SET @rc = @@ROWCOUNT;
            IF @rc = 0
            BEGIN
                ROLLBACK TRANSACTION before_seat;    -- بيلغي تحديث الكرسي كمان
                SET @skipped += @label + N'(no funds) ';
                BREAK;                               -- الفلوس خلصت: وقّف
            END

            INSERT INTO booking_seats (booking_id, seat_id)
            SELECT @booking_id, seat_id FROM seats
            WHERE showtime_id = @showtime_id AND seat_label = @label;
            SET @booked += 1;
        END

        IF @booked = 0
            THROW 50006, N'ماتحجزش أي كرسي (كلهم محجوزين أو الرصيد غير كافي)', 1;

        UPDATE bookings SET total_amount = @price * @booked WHERE booking_id = @booking_id;

        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('Partial Booking',
                CONCAT(N'Booking #', @booking_id, N' booked=', @booked, N' skipped=', @skipped),
                @price * @booked);

        COMMIT;
        SELECT @booking_id AS booking_id, @booked AS seats_booked,
               @skipped AS skipped_seats, @price * @booked AS total_paid;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END
GO

/* =====================================================
   4) sp_CancelBooking
   ===================================================== */
CREATE PROCEDURE sp_CancelBooking @booking_id INT, @customer_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @total DECIMAL(10,2), @start DATETIME2, @status VARCHAR(10);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @total = b.total_amount, @status = b.status, @start = st.start_time
        FROM bookings b WITH (UPDLOCK)
        JOIN showtimes st ON st.showtime_id = b.showtime_id
        WHERE b.booking_id = @booking_id AND b.customer_id = @customer_id;

        IF @total IS NULL THROW 50020, N'الحجز غير موجود', 1;
        IF @status = 'Cancelled' THROW 50021, N'الحجز ملغي بالفعل', 1;
        IF DATEDIFF(MINUTE, GETDATE(), @start) < 120
            THROW 50022, N'لا يمكن الإلغاء قبل العرض بأقل من ساعتين', 1;

        UPDATE bookings SET status = 'Cancelled' WHERE booking_id = @booking_id;

        UPDATE s SET status = 'Available'
        FROM seats s JOIN booking_seats bs ON bs.seat_id = s.seat_id
        WHERE bs.booking_id = @booking_id;

        UPDATE customers SET wallet_balance = wallet_balance + @total
        WHERE customer_id = @customer_id;

        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('Refund', CONCAT(N'Booking #', @booking_id), @total);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END
GO

/* =====================================================
   5) المحفظة: شحن + تحويل
   التحويل بيقفل الحسابين بترتيب الـ ID دايماً (منع Deadlock)
   ===================================================== */
CREATE PROCEDURE sp_TopUpWallet @customer_id INT, @amount DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        IF @amount <= 0 THROW 50010, N'المبلغ لازم يكون أكبر من صفر', 1;
        BEGIN TRANSACTION;
        UPDATE customers SET wallet_balance = wallet_balance + @amount
        WHERE customer_id = @customer_id;
        IF @@ROWCOUNT = 0 THROW 50005, N'العميل غير موجود', 1;
        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('TopUp', CONCAT(N'Customer ', @customer_id), @amount);
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END
GO

CREATE PROCEDURE sp_TransferWallet @from_id INT, @to_id INT, @amount DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @first INT = IIF(@from_id < @to_id, @from_id, @to_id);
    DECLARE @second INT = IIF(@from_id < @to_id, @to_id, @from_id);
    DECLARE @dummy DECIMAL(10,2), @bal DECIMAL(10,2);

    BEGIN TRY
        IF @amount <= 0 THROW 50010, N'المبلغ لازم يكون أكبر من صفر', 1;
        IF @from_id = @to_id THROW 50011, N'مينفعش تحوّل لنفس الحساب', 1;
        BEGIN TRANSACTION;

        SELECT @dummy = wallet_balance FROM customers WITH (UPDLOCK) WHERE customer_id = @first;
        SELECT @dummy = wallet_balance FROM customers WITH (UPDLOCK) WHERE customer_id = @second;

        SELECT @bal = wallet_balance FROM customers WHERE customer_id = @from_id;
        IF @bal IS NULL OR NOT EXISTS (SELECT 1 FROM customers WHERE customer_id = @to_id)
            THROW 50005, N'العميل غير موجود', 1;
        IF @bal < @amount THROW 50003, N'رصيد المحفظة غير كافي', 1;

        UPDATE customers SET wallet_balance = wallet_balance - @amount WHERE customer_id = @from_id;
        UPDATE customers SET wallet_balance = wallet_balance + @amount WHERE customer_id = @to_id;

        INSERT INTO transaction_log (transaction_type, description, amount)
        VALUES ('Transfer', CONCAT(N'Customer ', @from_id, N' -> ', @to_id), @amount);
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END
GO

/* =====================================================
   6) sp_ResetDemo - يرجّع كل حاجة لحالتها الأولى بين الديمو
   ===================================================== */
CREATE PROCEDURE sp_ResetDemo
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRANSACTION;
    DELETE FROM booking_seats;
    DELETE FROM bookings;
    DELETE FROM seats WHERE seat_label NOT LIKE '[A-F][0-9]%' OR seat_label = 'Z9';
    UPDATE seats SET status = 'Available';
    UPDATE customers SET wallet_balance = 1000;
    DELETE FROM transaction_log;
    COMMIT;
    SELECT 'Demo data reset' AS result;
END
GO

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

