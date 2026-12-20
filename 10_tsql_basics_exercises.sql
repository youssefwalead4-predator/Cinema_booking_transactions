/* =====================================================
   تمارين Lab 1 (T-SQL Basics) - إجاباتها
   ===================================================== */

/* ---------- 1) IF...ELSE: تحويل Letter grade لـ Number grade ---------- */
DECLARE @grade VARCHAR(2) = 'B+', @points DECIMAL(3,2);

IF @grade = 'A+' SET @points = 4.00
ELSE IF @grade = 'A'  SET @points = 4.00
ELSE IF @grade = 'A-' SET @points = 3.70
ELSE IF @grade = 'B+' SET @points = 3.30
ELSE IF @grade = 'B'  SET @points = 3.00
ELSE IF @grade = 'B-' SET @points = 2.70
ELSE IF @grade = 'C+' SET @points = 2.30
ELSE IF @grade = 'C'  SET @points = 2.00
ELSE IF @grade = 'D'  SET @points = 1.00
ELSE IF @grade = 'F'  SET @points = 0.00
ELSE
BEGIN
    PRINT 'Invalid grade';
    SET @points = NULL;
END

IF @points IS NOT NULL
    PRINT 'Grade ' + @grade + ' = ' + CAST(@points AS VARCHAR(5));
GO

/* ---------- 2) WHILE: Factorial ---------- */
DECLARE @n INT = 5, @i INT = 1, @fact BIGINT = 1;

WHILE @i <= @n
BEGIN
    IF @fact > 9223372036854775807 / @i      -- حماية من overflow
    BEGIN
        PRINT 'Overflow: number too large';
        BREAK;
    END
    SET @fact = @fact * @i;
    SET @i += 1;
END
PRINT CAST(@n AS VARCHAR(5)) + '! = ' + CAST(@fact AS VARCHAR(30));
GO

/* ---------- 3) CASE...WHEN: تصنيف المرتبات ---------- */
-- (تصحيح لخطأ في ورقة الـ lab: الشرط الأخير لازم يكون < 4000 مش < 400)
DECLARE @employee TABLE (fname VARCHAR(30), salary DECIMAL(10,2));
INSERT INTO @employee VALUES ('Abebe',9000),('Kebede',5000),('Almaz',3500),('Sara',8000),('Omar',4000);

SELECT fname, salary,
       CASE
           WHEN salary >= 8000 THEN 'High paid'
           WHEN salary >= 4000 THEN 'Medium paid'
           ELSE 'Low paid'
       END AS payment_category
FROM @employee
ORDER BY salary DESC;
GO

/* ---------- 4) WHILE + CONTINUE + BREAK ---------- */
DECLARE @k INT = 0;
WHILE @k < 10
BEGIN
    SET @k += 1;
    IF @k % 2 = 0 CONTINUE;      -- اتخطى الأرقام الزوجية
    IF @k > 7 BREAK;             -- اخرج بعد 7
    PRINT @k;                    -- 1 3 5 7
END
GO
