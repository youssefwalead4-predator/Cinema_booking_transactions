# 🎬 Cinema Booking System (Flask + SQL Server)

مشروع Advanced Database: حجز تذاكر سينما بمحفظة إلكترونية.
كل منطق الـ transactions جوه الـ stored procedures، وبايثون بيستدعيها بس.

## 1) التشغيل

1. ثبّت **SQL Server (2017+)** و **SSMS** و **ODBC Driver 17 أو 18**.
2. في SSMS افتح `sql/00_full_setup.sql` وشغّله (أو الملفات 01 → 04 بالترتيب).
   بيعمل database اسمها `cinema_db` بالجداول والبيانات والـ procedures والـ views والـ trigger.
3. عدّل `SERVER` و `DRIVER` في `app/db.py` حسب جهازك.
4. من الـ terminal:
   ```
   cd app
   pip install -r requirements.txt
   python app.py
   ```
5. افتح http://127.0.0.1:5000 وادخل بأي إيميل: `ahmed@test.com` / `sara@test.com` / `omar@test.com` (كل واحد معاه 1000).

> لو ظهر `Data source name not found`: غيّر DRIVER لـ `ODBC Driver 18 for SQL Server`.
> لو الاتصال فشل مع SQLEXPRESS: `SERVER = r"localhost\SQLEXPRESS"`.

## 2) محتوى المشروع

| الملف | المحتوى |
|---|---|
| `sql/01_schema.sql` | الجداول + CHECK / UNIQUE / FK |
| `sql/02_seed.sql` | بيانات تجريبية + توليد الكراسي |
| `sql/03_procedures.sql` | `sp_BookSeats`, `sp_BookWithRetry`, `sp_BookSeatsPartial`, `sp_CancelBooking`, `sp_TopUpWallet`, `sp_TransferWallet`, `sp_ResetDemo` |
| `sql/04_views_triggers.sql` | `vw_AvailableSeats`, `vw_CustomerReport`, `trg_BookingStatus` |
| `demos/05..09` | سكربتات الديمو (نافذتين SSMS) |
| `demos/10_tsql_basics_exercises.sql` | حل تمارين Lab 1 |
| `app/` | تطبيق Flask |

## 3) المفاهيم اللي اتغطت وأماكنها

| المفهوم | المكان |
|---|---|
| Variables, IF…ELSE | كل الـ procedures (تحقق من الرصيد/الكراسي) |
| WHILE + BREAK + CONTINUE | `sp_BookWithRetry`, `sp_BookSeatsPartial` |
| CASE…WHEN | `vw_CustomerReport` |
| BEGIN TRAN / COMMIT / ROLLBACK | كل الـ procedures |
| SAVE TRAN / ROLLBACK TRAN name | `sp_BookSeatsPartial`, demo 5 |
| TRY…CATCH / THROW / XACT_ABORT | كل الـ procedures |
| Isolation levels | demos 1, 2 + `REPEATABLE READ` في `sp_BookSeats` |
| Locks (UPDLOCK) / Blocking | demo 3 |
| Deadlock + حله (ترتيب + retry) | demo 4, `sp_TransferWallet`, `sp_BookWithRetry` |
| Constraints (CHECK, UNIQUE, FK) | `01_schema.sql` |
| View / Trigger | `04_views_triggers.sql` |

## 4) ترتيب العرض المقترح (15-20 دقيقة)

1. **(2 د)** فكرة المشروع + الـ ERD + إن المنطق كله في الـ Database.
2. **(3 د)** الموقع: دخول، حجز كراسي، تحويل/شحن، إلغاء، التقرير، الـ Log.
3. **(3 د)** Demo 5: COMMIT / ROLLBACK / SAVEPOINT / CHECK + TRY…CATCH.
4. **(3 د)** Demo 1 + 2: Dirty / Non-repeatable / Phantom ومستويات العزل.
5. **(3 د)** Demo 3: Double booking (من نافذتين SSMS أو متصفحين).
6. **(3 د)** Demo 4: Deadlock + الحلين.
7. **(2 د)** T-SQL basics (demo 10) وأسئلة.

بين كل ديمو شغّل: `EXEC sp_ResetDemo;`

## 5) أسئلة متوقعة من المعيدة

- **إيه الـ default isolation في SQL Server؟** `READ COMMITTED` (بالـ locking). في MySQL InnoDB هو `REPEATABLE READ` (MVCC).
- **ليه READ COMMITTED في SQL Server بتعمل blocking؟** لأنه بيستخدم shared locks. لو عايزين قراءة من غير blocking: `READ_COMMITTED_SNAPSHOT` أو `SNAPSHOT` (demo 1 جزء C).
- **ليه UPDLOCK؟** عشان نقفل الكراسي أثناء الفحص، ونمنع اتنين يعدّوا الفحص مع بعض ويحجزوا نفس الكرسي.
- **ليه اللوج في الـ CATCH بعد الـ ROLLBACK؟** لو كتبناه قبل، الـ rollback كان هيلغيه.
- **ليه XACT_ABORT ON؟** عشان أي runtime error يلغي الـ transaction تلقائياً.
- **إيه الفرق بين Deadlock و Blocking؟** Blocking = واحد مستني التاني (بيخلص). Deadlock = الاتنين مستنيين بعض، فـ SQL Server بيختار ضحية (1205).
- **إزاي بتمنعوا الـ Deadlock؟** ترتيب القفل ثابت (`sp_TransferWallet`) + retry (`sp_BookWithRetry`) + transactions قصيرة.

## 6) تنبيهات

- تسجيل الدخول بالإيميل بس (للديمو). مفيش passwords أو hashing، ومش للـ production.
- الـ `sp_BookSeats` فيها `@debug_delay` للديمو فقط.
- تمرين الـ CASE في ورقة الـ lab فيه خطأ مطبعي (`< 400`) وصححناه لـ `< 4000`.
