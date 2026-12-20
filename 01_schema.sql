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
