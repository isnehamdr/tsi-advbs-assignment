/* =====================================================================
   SECTION 4.6 USER ACCESS CONTROL - SCREENSHOT QUERIES
   Run AFTER 06_security_users_roles.sql, connected as sa / admin.
   Run ONE block at a time (highlight to its GO, press F5) and screenshot
   the Results grid. Every test uses EXECUTE AS USER ... REVERT, and each
   error is caught and shown as a row, so the grid shows ALLOWED / DENIED
   together with the real SQL Server message.
   ===================================================================== */
USE TSI_DB;
GO

/* =====================================================================
   PART A - WHAT WAS CREATED  (screenshot A1 to A4)
   ===================================================================== */

-- A1  Logins (server level)
SELECT name AS login_name, type_desc, create_date, is_policy_checked, is_expiration_checked
FROM   sys.sql_logins
WHERE  name LIKE 'tsi[_]%'
ORDER  BY name;
GO

-- A2  Database users and roles
SELECT name, type_desc, authentication_type_desc, create_date
FROM   sys.database_principals
WHERE  name LIKE 'tsi[_]%' OR name LIKE 'role[_]tsi%'
ORDER  BY type_desc DESC, name;
GO

-- A3  Which user belongs to which role
SELECT r.name AS role_name, m.name AS member_user
FROM   sys.database_role_members rm
JOIN   sys.database_principals r ON r.principal_id = rm.role_principal_id
JOIN   sys.database_principals m ON m.principal_id = rm.member_principal_id
WHERE  r.name LIKE 'role[_]tsi%'
ORDER  BY r.name;
GO

-- A4  Every GRANT / DENY given to the three roles (incl. the column-level DENY)
SELECT pr.name AS role_name,
       dp.state_desc          AS grant_or_deny,
       dp.permission_name,
       CASE dp.class
            WHEN 0 THEN 'DATABASE::' + DB_NAME()
            WHEN 1 THEN 'dbo.' + OBJECT_NAME(dp.major_id) + ISNULL('(' + c.name + ')', '')
            WHEN 3 THEN 'SCHEMA::' + SCHEMA_NAME(dp.major_id)
       END                    AS securable
FROM   sys.database_permissions dp
JOIN   sys.database_principals pr ON pr.principal_id = dp.grantee_principal_id
LEFT   JOIN sys.columns c ON c.object_id = dp.major_id AND c.column_id = dp.minor_id
                          AND dp.class = 1 AND dp.minor_id > 0
WHERE  pr.name LIKE 'role[_]tsi%'
ORDER  BY pr.name, dp.state_desc, securable;
GO

/* =====================================================================
   PART B - tsi_analyst (read-only, no personal identifiers)
   ===================================================================== */

-- B1  ALLOWED : read flights
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, flight_no, source_airport, dest_airport, departure_time
    FROM   dbo.FLIGHT
    ORDER  BY departure_time;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- B2  ALLOWED : read passengers WITHOUT the protected columns
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, passenger_id, first_name, last_name
    FROM   dbo.PASSENGER;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- B3  DENIED : passport_no (column-level DENY)
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    SELECT passenger_id, passport_no FROM dbo.PASSENGER;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- B4  DENIED : SELECT * (includes the protected columns)
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    SELECT * FROM dbo.PASSENGER;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- B5  DENIED : INSERT / UPDATE / DELETE
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    INSERT INTO dbo.MEAL (meal_name, meal_type, child_meal) VALUES ('Test Meal', 'Veg', 0);
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'INSERT DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
BEGIN TRY
    UPDATE dbo.FLIGHT SET duration_min = 1 WHERE flight_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'UPDATE DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
BEGIN TRY
    DELETE FROM dbo.MEAL WHERE meal_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DELETE DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- B6  DENIED : run a booking procedure (no EXECUTE permission)
EXECUTE AS USER = 'tsi_analyst';
BEGIN TRY
    EXEC dbo.sp_cancel_reservation @reservation_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

/* =====================================================================
   PART C - tsi_agent (works only through the stored procedures)
   ===================================================================== */

-- C1  ALLOWED : read reservations with passenger details
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY
    SELECT TOP (5) USER_NAME() AS running_as, 'ALLOWED' AS outcome,
           r.reservation_id, p.first_name, p.last_name, p.passport_no, r.status_code
    FROM   dbo.RESERVATION r
    JOIN   dbo.PASSENGER p ON p.passenger_id = r.passenger_id
    ORDER  BY r.reservation_id;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- C2  ALLOWED : create a booking and a reservation through the procedure
--     (Kabita, SQ401 on 20 Dec 2026, Economy). Run only ONCE.
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY
    DECLARE @p INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000011');
    DECLARE @f INT = (SELECT flight_id FROM dbo.FLIGHT
                      WHERE flight_no = 'SQ401' AND departure_time = '2026-12-20 09:00');
    DECLARE @b INT, @r INT;

    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p, '2026-12-10 10:00', 'One-way');
    SET @b = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @b, @passenger_id = @p, @flight_id = @f,
                                 @class_code = 'E', @segment_no = 1, @reservation_id = @r OUTPUT;

    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, @b AS booking_id, @r AS reservation_id;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- C3  proof that C2 really wrote the row (run as admin)
SELECT TOP (1) r.reservation_id, r.booking_id, p.first_name, f.flight_no, f.departure_time,
       r.class_code, r.fare_amount, r.status_code
FROM   dbo.RESERVATION r
JOIN   dbo.PASSENGER p ON p.passenger_id = r.passenger_id
JOIN   dbo.FLIGHT f    ON f.flight_id    = r.flight_id
ORDER  BY r.reservation_id DESC;
GO

-- C4  DENIED : change a reservation directly (must use the procedures)
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY
    UPDATE dbo.RESERVATION SET fare_amount = 0 WHERE reservation_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'UPDATE DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- C5  DENIED : delete reservations / bookings (explicit DENY)
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY
    DELETE FROM dbo.RESERVATION WHERE reservation_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DELETE RESERVATION DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
BEGIN TRY
    DELETE FROM dbo.BOOKING WHERE booking_id = -1;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DELETE BOOKING DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- C6  DENIED : change the database structure
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY
    CREATE TABLE dbo.zz_agent_test (id INT);
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'unexpected' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'CREATE TABLE DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

/* =====================================================================
   PART D - tsi_admin (full control)
   ===================================================================== */

-- D1  ALLOWED : read the protected columns
EXECUTE AS USER = 'tsi_admin';
BEGIN TRY
    SELECT TOP (5) USER_NAME() AS running_as, 'ALLOWED' AS outcome,
           passenger_id, first_name, passport_no, email, dob
    FROM   dbo.PASSENGER;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

-- D2  ALLOWED : change the structure (create and drop a test table)
EXECUTE AS USER = 'tsi_admin';
BEGIN TRY
    CREATE TABLE dbo.zz_admin_test (id INT);
    DROP TABLE dbo.zz_admin_test;
    SELECT USER_NAME() AS running_as, 'ALLOWED' AS outcome, 'CREATE TABLE and DROP TABLE succeeded' AS message;
END TRY
BEGIN CATCH
    SELECT USER_NAME() AS running_as, 'DENIED' AS outcome, ERROR_MESSAGE() AS message;
END CATCH
REVERT;
GO

/* =====================================================================
   PART E - optional summary of every test (paste results into the report table)
   ===================================================================== */
SELECT * FROM (VALUES
 ('tsi_analyst','SELECT flights',                   'ALLOWED'),
 ('tsi_analyst','SELECT passenger name',            'ALLOWED'),
 ('tsi_analyst','SELECT passport_no / SELECT *',    'DENIED'),
 ('tsi_analyst','INSERT / UPDATE / DELETE',         'DENIED'),
 ('tsi_analyst','EXEC sp_cancel_reservation',       'DENIED'),
 ('tsi_agent',  'SELECT reservations + passengers', 'ALLOWED'),
 ('tsi_agent',  'INSERT BOOKING + EXEC sp_make_reservation', 'ALLOWED'),
 ('tsi_agent',  'UPDATE RESERVATION directly',      'DENIED'),
 ('tsi_agent',  'DELETE RESERVATION / BOOKING',     'DENIED'),
 ('tsi_agent',  'CREATE TABLE',                     'DENIED'),
 ('tsi_admin',  'SELECT passport_no',               'ALLOWED'),
 ('tsi_admin',  'CREATE / DROP TABLE',              'ALLOWED')
) t (db_user, action_tested, expected_result);
GO