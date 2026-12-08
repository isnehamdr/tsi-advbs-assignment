/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 7 : TEST CASES - Member 1 (all rolled back)
   Run after 03-05. Screenshot the Messages tab for the report.
   ===================================================================== */
USE TSI_DB;
GO
SET NOCOUNT ON;
-- NO "GO" below this line until the very end. Run the WHOLE script (nothing highlighted).

DECLARE @p1 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP100000269');
DECLARE @p2 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP100000271');
DECLARE @p3 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP100000279');
DECLARE @p4 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'REPLACE_SENIOR_PASSPORT'); -- senior
DECLARE @p5 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'REPLACE_INFANT_PASSPORT'); -- infant

DECLARE @f1  INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2025-03-10 09:00');
DECLARE @f11 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'RA101' AND departure_time = '2025-09-03 08:00');
DECLARE @f16 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2026-12-20 09:00');
DECLARE @f18 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ415' AND departure_time = '2026-12-22 21:00');
DECLARE @f19 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH105' AND departure_time = '2027-02-01 09:00');
DECLARE @f20 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'AI217' AND departure_time = '2026-12-12 09:00');
DECLARE @f21 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2028-01-05 09:00');
DECLARE @m_kids INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Kids Pasta');
DECLARE @rid INT, @bid INT, @charge DECIMAL(10,2), @credit DECIMAL(10,2);

-- Sanity check: any NULL here means the lookup row doesn't exist
PRINT 'p1=' + ISNULL(CAST(@p1 AS VARCHAR),'NULL') + ' p3=' + ISNULL(CAST(@p3 AS VARCHAR),'NULL')
    + ' p4=' + ISNULL(CAST(@p4 AS VARCHAR),'NULL') + ' p5=' + ISNULL(CAST(@p5 AS VARCHAR),'NULL')
    + ' f1=' + ISNULL(CAST(@f1 AS VARCHAR),'NULL') + ' f16=' + ISNULL(CAST(@f16 AS VARCHAR),'NULL')
    + ' f19=' + ISNULL(CAST(@f19 AS VARCHAR),'NULL');

PRINT '=== MEMBER 1 : [Isneha Manandhar, NPI000269] ==============================';

-- M1-T1 constraint: credit expiry must be issued_date + 1 year
BEGIN TRY
    BEGIN TRAN;
    DECLARE @canc INT = (SELECT TOP (1) cancellation_id FROM dbo.CANCELLATION WHERE forfeited_flag = 1);
    INSERT INTO dbo.CREDIT_ACCOUNT (passenger_id, cancellation_id, credit_amount, issued_date, expiry_date)
    VALUES (@p3, @canc, 100, '2026-01-01', '2026-06-30');
    PRINT 'M1-T1 FAIL: invalid expiry accepted'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M1-T1 PASS (CK_CREDIT_expiry): ' + ERROR_MESSAGE();
END CATCH

-- M1-T2 stored procedure success: senior fare, 5 kg extra baggage, wheelchair
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p4, '2026-11-30 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p4, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @extra_baggage_kg = 5, @wheelchair_flag = 1, @reservation_id = @rid OUTPUT;
    SELECT r.reservation_id, r.age_cat_id, r.fare_amount AS fare_incl_5kg_extra_baggage,
           b.total_amount AS booking_total, f.seats_available
    FROM dbo.RESERVATION r JOIN dbo.BOOKING b ON b.booking_id = r.booking_id
    JOIN dbo.FLIGHT_CLASS_FARE f ON f.flight_id = r.flight_id AND f.class_code = r.class_code
    WHERE r.reservation_id = @rid;
    PRINT 'M1-T2 PASS: reservation created (senior fare 90 percent of 450 = 405 + 5 kg x 12 = 465)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M1-T2 FAIL: ' + ERROR_MESSAGE();
END CATCH

-- M1-T3 stored procedure rule: class not offered on the flight
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2025-08-01 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p1, @flight_id = @f11,
         @class_code = 'B', @segment_no = 1, @reservation_id = @rid OUTPUT;
    PRINT 'M1-T3 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M1-T3 PASS: ' + ERROR_MESSAGE();
END CATCH

-- M1-T4 stored procedure rule: infant must state LAP or SEA
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2024-12-01 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p4, @flight_id = @f1,
         @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;   -- adult first
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p5, @flight_id = @f1,
         @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;   -- infant, no LAP/SEA
    PRINT 'M1-T4 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M1-T4 PASS: ' + ERROR_MESSAGE();
END CATCH

-- M1-T5 trigger: MH105 allows at most 9 passengers per booking (10th is rejected)
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-30 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    DECLARE @pp TABLE (n INT IDENTITY(1,1), passport VARCHAR(20));
    INSERT INTO @pp (passport) VALUES ('NP1000001'),('NP1000003'),('NP1000004'),('SG3000008'),('UK5000010'),
                                       ('NP1000011'),('NP1000012'),('NP1000007'),('IN2000006'),('NP1000002');
    DECLARE @i INT = 1, @pid INT;
    WHILE @i <= 10
    BEGIN
        SELECT @pid = p.passenger_id FROM dbo.PASSENGER p JOIN @pp x ON x.passport = p.passport_no WHERE x.n = @i;
        EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @pid, @flight_id = @f19,
             @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
        SET @i += 1;
    END
    PRINT 'M1-T5 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M1-T5 PASS (trg_res_max_pax): ' + ERROR_MESSAGE();
END CATCH
GO

PRINT '=== MEMBER 2 : [Nabina Pudel, NPI000279] ==============================';
DECLARE @p3 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000003');
DECLARE @p4 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000004');
DECLARE @f1  INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2025-03-10 09:00');
DECLARE @f16 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2026-12-20 09:00');
DECLARE @f20 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'AI217' AND departure_time = '2026-12-12 09:00');
DECLARE @m_kids INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Kids Pasta');
DECLARE @rid INT, @bid INT, @credit DECIMAL(10,2);

-- M2-T1 constraint: seat 12A on SQ401 (10 Mar 2025) is already taken
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p4, '2025-02-01 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p4, @flight_id = @f1,
         @class_code = 'E', @segment_no = 1, @seat_no = '12A', @reservation_id = @rid OUTPUT;
    PRINT 'M2-T1 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M2-T1 PASS (UX_RES_seat): ' + ERROR_MESSAGE();
END CATCH

-- M2-T2 cancellation more than 24 h before departure -> credit = fare, valid 1 year
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2026-11-30 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p4, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
    EXEC dbo.sp_cancel_reservation @reservation_id = @rid, @cancel_datetime = '2026-12-01 09:00', @credit_amount = @credit OUTPUT;
    SELECT c.cancel_datetime, c.amount_paid, c.forfeited_flag, a.credit_amount, a.issued_date, a.expiry_date,
           (SELECT seats_available FROM dbo.FLIGHT_CLASS_FARE WHERE flight_id = @f16 AND class_code = 'E') AS seats_after_cancel
    FROM dbo.CANCELLATION c JOIN dbo.CREDIT_ACCOUNT a ON a.cancellation_id = c.cancellation_id
    WHERE c.reservation_id = @rid;
    PRINT 'M2-T2 PASS: credit issued = ' + CAST(@credit AS VARCHAR(20));
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M2-T2 FAIL: ' + ERROR_MESSAGE();
END CATCH

-- M2-T3 cancellation under 24 h before departure -> whole ticket value forfeited
BEGIN TRY
    BEGIN TRAN;
    DECLARE @r20 INT = (SELECT r.reservation_id FROM dbo.RESERVATION r WHERE r.flight_id = @f20);
    EXEC dbo.sp_cancel_reservation @reservation_id = @r20, @cancel_datetime = '2026-12-11 20:00', @credit_amount = @credit OUTPUT;
    SELECT forfeited_flag, amount_paid FROM dbo.CANCELLATION WHERE reservation_id = @r20;
    PRINT 'M2-T3 PASS: credit issued = ' + CAST(@credit AS VARCHAR(20)) + ' (forfeited)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M2-T3 FAIL: ' + ERROR_MESSAGE();
END CATCH

-- M2-T4 trigger: child meal for an adult is rejected
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p4, '2026-11-30 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p4, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @meal_id = @m_kids, @reservation_id = @rid OUTPUT;
    PRINT 'M2-T4 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M2-T4 PASS (trg_res_child_meal): ' + ERROR_MESSAGE();
END CATCH
GO



PRINT '=== MEMBER 3 : [Kalpana Rana, NPI000271] ==============================';
DECLARE @p1 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NPI000271');  -- Kalpana, adult, no reservations
DECLARE @p2 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000002');  -- Sita Rai, 8 yrs
DECLARE @f16 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2026-12-20 09:00');
DECLARE @f18 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ415' AND departure_time = '2026-12-22 21:00');
DECLARE @f19 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH105' AND departure_time = '2027-02-01 09:00');
DECLARE @f21 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2028-01-05 09:00');
DECLARE @rid INT, @bid INT, @r3 INT, @charge DECIMAL(10,2);

PRINT 'p1=' + ISNULL(CAST(@p1 AS VARCHAR),'NULL') + ' p2=' + ISNULL(CAST(@p2 AS VARCHAR),'NULL')
    + ' f16=' + ISNULL(CAST(@f16 AS VARCHAR),'NULL') + ' f18=' + ISNULL(CAST(@f18 AS VARCHAR),'NULL')
    + ' f19=' + ISNULL(CAST(@f19 AS VARCHAR),'NULL') + ' f21=' + ISNULL(CAST(@f21 AS VARCHAR),'NULL');

IF @p1 IS NULL OR @p2 IS NULL OR @f16 IS NULL OR @f18 IS NULL OR @f19 IS NULL OR @f21 IS NULL
BEGIN
    RAISERROR('Lookup returned NULL. Fix passports/flights before running tests.', 16, 1);
    SET NOEXEC ON;
END

-- M3-T1 reschedule success: same route, new date, fare difference 0 + 10 percent change fee
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-29 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p1, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @reservation_id = @r3 OUTPUT;
    IF @r3 IS NULL THROW 50001, 'Setup failed: reservation was not created.', 1;

    EXEC dbo.sp_reschedule_reservation @reservation_id = @r3, @new_flight_id = @f18,
         @change_datetime = '2026-11-30 12:00', @extra_charge = @charge OUTPUT;
    SELECT r.status_code, r.flight_id, r.meal_id, r.fare_amount, rs.extra_charge, rs.forfeited_flag
    FROM dbo.RESERVATION r JOIN dbo.RESCHEDULE rs ON rs.reservation_id = r.reservation_id
    WHERE r.reservation_id = @r3;
    PRINT 'M3-T1 PASS: extra charge = ' + CAST(@charge AS VARCHAR(20));
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M3-T1 FAIL: ' + ERROR_MESSAGE();
END CATCH

-- M3-T2 origin / destination cannot change
BEGIN TRY
    BEGIN TRAN;
    SET @r3 = NULL;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-29 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p1, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @reservation_id = @r3 OUTPUT;
    IF @r3 IS NULL THROW 50001, 'Setup failed: reservation was not created.', 1;

    EXEC dbo.sp_reschedule_reservation @reservation_id = @r3, @new_flight_id = @f19,
         @change_datetime = '2026-11-30 12:00', @extra_charge = @charge OUTPUT;
    PRINT 'M3-T2 FAIL: different route accepted'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M3-T2 RESULT: ' + ERROR_MESSAGE();
END CATCH

-- M3-T3 new date must be within one year of the original date
BEGIN TRY
    BEGIN TRAN;
    SET @r3 = NULL;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-29 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p1, @flight_id = @f16,
         @class_code = 'E', @segment_no = 1, @reservation_id = @r3 OUTPUT;
    IF @r3 IS NULL THROW 50001, 'Setup failed: reservation was not created.', 1;

    EXEC dbo.sp_reschedule_reservation @reservation_id = @r3, @new_flight_id = @f21,
         @change_datetime = '2026-11-30 12:00', @extra_charge = @charge OUTPUT;
    PRINT 'M3-T3 FAIL: date over 1 year accepted'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M3-T3 RESULT: ' + ERROR_MESSAGE();
END CATCH

-- M3-T4 trigger: an 8-year-old with no adult on the booking and no service flag is rejected
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-30 09:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p2, @flight_id = @f18,
         @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
    PRINT 'M3-T4 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M3-T4 PASS (trg_res_unaccompanied): ' + ERROR_MESSAGE();
END CATCH

-- M3-T5 constraint: a reservation can be cancelled only once
BEGIN TRY
    BEGIN TRAN;
    DECLARE @done INT = (SELECT TOP (1) reservation_id FROM dbo.CANCELLATION);
    INSERT INTO dbo.CANCELLATION (reservation_id, amount_paid, forfeited_flag) VALUES (@done, 10, 0);
    PRINT 'M3-T5 FAIL'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'M3-T5 PASS (UQ_CANC_res): ' + ERROR_MESSAGE();
END CATCH
GO
SET NOEXEC OFF;
GO
