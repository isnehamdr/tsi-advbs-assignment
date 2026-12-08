/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 3 : SHARED HELPERS + INDIVIDUAL DATABASE OBJECTS (constraint, stored procedure, trigger, optimization)
   Run after 01 and 02.
   Member 1: CK_CREDIT_expiry | sp_make_reservation     | trg_res_max_pax       | covering indexes
   Member 2: UX_RES_seat      | sp_cancel_reservation   | trg_res_child_meal    | composite indexes
   Member 3: UQ_CANC_res      | sp_reschedule_reservation | trg_res_unaccompanied | filtered indexes
   ===================================================================== */

/* ################ GROUP COMPONENT : schema alignment + shared helper objects ################ */
USE TSI_DB;
GO
/* ---------- GROUP: schema alignment ----------
   Your FLIGHT table keeps airline_code (denormalization D8: it saves the
   FLIGHT > AIRCRAFT > AIRLINE join in every airline report).
   A redundant column is only safe if it can never disagree with the original,
   so a composite foreign key forces (aircraft_code, airline_code) on FLIGHT
   to match an existing AIRCRAFT row, i.e. the aircraft's own airline.      */
IF NOT EXISTS (SELECT 1 FROM sys.key_constraints WHERE name = 'UQ_AIRCRAFT_code_airline')
    ALTER TABLE dbo.AIRCRAFT ADD CONSTRAINT UQ_AIRCRAFT_code_airline UNIQUE (aircraft_code, airline_code);
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_FLIGHT_AIRCRAFT_AIRLINE')
    ALTER TABLE dbo.FLIGHT ADD CONSTRAINT FK_FLIGHT_AIRCRAFT_AIRLINE
        FOREIGN KEY (aircraft_code, airline_code) REFERENCES dbo.AIRCRAFT (aircraft_code, airline_code);
GO
USE TSI_DB;
GO

/* ---------- GROUP helper 1: age on a given date ---------- */
CREATE OR ALTER FUNCTION dbo.fn_age_on (@dob DATE, @on_date DATETIME2)
RETURNS INT
AS
BEGIN
    DECLARE @d DATE = CAST(@on_date AS DATE);
    RETURN DATEDIFF(YEAR, @dob, @d)
         - CASE WHEN DATEADD(YEAR, DATEDIFF(YEAR, @dob, @d), @dob) > @d THEN 1 ELSE 0 END;
END;
GO

/* ---------- GROUP helper 2: base fare for age category / infant rule ----------
   Adult fare x age-category percent.
   Infant in LAP  : adult fare x airline.infant_lap_percent (10-15 percent)
   Infant in SEAT : child fare (age category 2)                              */
CREATE OR ALTER FUNCTION dbo.fn_base_fare
(   @flight_id INT, @class_code CHAR(1), @age_cat_id INT, @infant_seat_type VARCHAR(3) )
RETURNS DECIMAL(10,2)
AS
BEGIN
    RETURN (
        SELECT CAST(ROUND(
                 CASE
                   WHEN @age_cat_id = 1 AND @infant_seat_type = 'LAP'
                        THEN fc.adult_fare * al.infant_lap_percent / 100.0
                   WHEN @age_cat_id = 1 AND @infant_seat_type = 'SEA'
                        THEN fc.adult_fare * (SELECT fare_percent FROM dbo.AGE_CATEGORY WHERE age_cat_id = 2) / 100.0
                   ELSE fc.adult_fare * ag.fare_percent / 100.0
                 END, 2) AS DECIMAL(10,2))
        FROM   dbo.FLIGHT_CLASS_FARE fc
        JOIN   dbo.FLIGHT   f  ON f.flight_id = fc.flight_id
        JOIN   dbo.AIRCRAFT a  ON a.aircraft_code = f.aircraft_code
        JOIN   dbo.AIRLINE  al ON al.airline_code = a.airline_code
        JOIN   dbo.AGE_CATEGORY ag ON ag.age_cat_id = @age_cat_id
        WHERE  fc.flight_id = @flight_id AND fc.class_code = @class_code );
END;
GO

/* ---------- GROUP helper 3: use a credit on a future booking ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_apply_credit
    @credit_id  INT,
    @booking_id INT,
    @amount     DECIMAL(10,2)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @owner INT, @expiry DATE, @credit DECIMAL(10,2), @used DECIMAL(10,2),
                @booker INT, @bdate DATETIME2, @btotal DECIMAL(10,2), @applied DECIMAL(10,2);

        SELECT @owner = passenger_id, @expiry = expiry_date, @credit = credit_amount
        FROM   dbo.CREDIT_ACCOUNT WITH (UPDLOCK, HOLDLOCK) WHERE credit_id = @credit_id;
        IF @owner IS NULL THROW 53001, 'Credit account not found.', 1;

        SELECT @booker = booked_by, @bdate = booking_date, @btotal = total_amount
        FROM   dbo.BOOKING WHERE booking_id = @booking_id;
        IF @booker IS NULL THROW 53002, 'Booking not found.', 1;
        IF @booker <> @owner THROW 53003, 'Credit belongs to a different passenger.', 1;
        IF CAST(@bdate AS DATE) > @expiry THROW 53004, 'Credit had expired when the booking was made (valid one year).', 1;
        IF @amount <= 0 THROW 53005, 'Amount must be positive.', 1;

        SELECT @used = ISNULL(SUM(amount_used), 0) FROM dbo.CREDIT_USAGE WHERE credit_id = @credit_id;
        IF @amount > @credit - @used THROW 53006, 'Amount exceeds the remaining credit balance.', 1;

        SELECT @applied = ISNULL(SUM(amount_used), 0) FROM dbo.CREDIT_USAGE WHERE booking_id = @booking_id;
        IF @applied + @amount > @btotal THROW 53007, 'Credit applied would exceed the booking total.', 1;

        INSERT INTO dbo.CREDIT_USAGE (credit_id, booking_id, amount_used) VALUES (@credit_id, @booking_id, @amount);
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ################ INDIVIDUAL COMPONENT : MEMBER 1 ################ */
/* =====================================================================
   INDIVIDUAL COMPONENT - MEMBER 1
   OWNER: Member 1  -  [Full name, TP number]  (design, code, test and presentation of this section)
   Contains: 1 constraint, 1 stored procedure, 1 trigger, 1 optimization strategy
   ===================================================================== */

/* ---- M1 CONSTRAINT : credit valid exactly one year (already in script 01) ----
   ALTER TABLE dbo.CREDIT_ACCOUNT ADD CONSTRAINT CK_CREDIT_expiry
       CHECK (expiry_date = DATEADD(YEAR, 1, issued_date));                      */

/* ---- M1 STORED PROCEDURE : sp_make_reservation ---- */
CREATE OR ALTER PROCEDURE dbo.sp_make_reservation
    @booking_id         INT,
    @passenger_id       INT,
    @flight_id          INT,
    @class_code         CHAR(1),
    @segment_no         INT,
    @meal_id            INT        = NULL,
    @seat_no            VARCHAR(5) = NULL,
    @infant_seat_type   VARCHAR(3) = NULL,     -- 'LAP' or 'SEA' (infants only)
    @extra_baggage_kg   INT        = 0,
    @wheelchair_flag    BIT        = 0,
    @unaccompanied_flag BIT        = 0,
    @reservation_id     INT        = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @booking_date DATETIME2, @dob DATE, @departure DATETIME2, @airline CHAR(2),
                @age INT, @age_cat INT, @unacc_service BIT, @wc_service BIT,
                @bag_rate DECIMAL(10,2), @unacc_fee DECIMAL(10,2),
                @seats INT, @fare DECIMAL(10,2);

        SELECT @booking_date = booking_date FROM dbo.BOOKING WHERE booking_id = @booking_id;
        IF @booking_date IS NULL THROW 50001, 'Booking not found.', 1;

        SELECT @dob = dob FROM dbo.PASSENGER WHERE passenger_id = @passenger_id;
        IF @dob IS NULL THROW 50002, 'Passenger not found.', 1;

        SELECT @departure = f.departure_time, @airline = al.airline_code,
               @unacc_service = al.unaccompanied_service, @wc_service = al.wheelchair_service,
               @bag_rate = al.extra_baggage_rate, @unacc_fee = al.unaccompanied_fee
        FROM   dbo.FLIGHT f
        JOIN   dbo.AIRCRAFT a  ON a.aircraft_code = f.aircraft_code
        JOIN   dbo.AIRLINE  al ON al.airline_code = a.airline_code
        WHERE  f.flight_id = @flight_id;
        IF @airline IS NULL THROW 50003, 'Flight not found.', 1;
        IF @departure <= @booking_date THROW 50004, 'Booking must be made before the flight departs.', 1;

        -- the class must be priced for this flight; lock the row while we check seats
        SELECT @seats = seats_available
        FROM   dbo.FLIGHT_CLASS_FARE WITH (UPDLOCK, HOLDLOCK)
        WHERE  flight_id = @flight_id AND class_code = @class_code;
        IF @seats IS NULL THROW 50005, 'This class is not offered on the selected flight.', 1;

        -- age category is frozen at booking time (denormalization D2)
        SET @age = dbo.fn_age_on(@dob, @departure);
        SELECT @age_cat = age_cat_id FROM dbo.AGE_CATEGORY
        WHERE  @age BETWEEN min_age AND ISNULL(max_age, 200);

        IF @age_cat = 1 AND @infant_seat_type IS NULL
            THROW 50006, 'Infant reservations must state LAP or SEA.', 1;
        IF @age_cat <> 1 AND @infant_seat_type IS NOT NULL
            THROW 50007, 'infant_seat_type applies to infants only.', 1;
        IF ISNULL(@infant_seat_type, 'SEA') <> 'LAP' AND @seats <= 0
            THROW 50008, 'No seats available in this class.', 1;
        IF @wheelchair_flag = 1 AND @wc_service = 0
            THROW 50009, 'This airline does not provide wheelchair service.', 1;
        IF @unaccompanied_flag = 1 AND @unacc_service = 0
            THROW 50010, 'This airline does not provide unaccompanied minor service.', 1;

        -- fare = base fare + extra baggage + unaccompanied minor fee (denormalization D3)
        SET @fare = dbo.fn_base_fare(@flight_id, @class_code, @age_cat, @infant_seat_type)
                  + @extra_baggage_kg * @bag_rate
                  + CASE WHEN @unaccompanied_flag = 1 THEN @unacc_fee ELSE 0 END;

        INSERT INTO dbo.RESERVATION
              (booking_id, passenger_id, flight_id, class_code, meal_id, age_cat_id, status_code,
               segment_no, seat_no, infant_seat_type, extra_baggage_kg,
               wheelchair_flag, unaccompanied_flag, fare_amount)
        VALUES(@booking_id, @passenger_id, @flight_id, @class_code, @meal_id, @age_cat, 'CF',
               @segment_no, @seat_no, @infant_seat_type, @extra_baggage_kg,
               @wheelchair_flag, @unaccompanied_flag, @fare);

        SET @reservation_id = SCOPE_IDENTITY();
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---- M1 TRIGGER : trg_res_max_pax (maximum passengers per booking per airline) ---- */
CREATE OR ALTER TRIGGER dbo.trg_res_max_pax
ON dbo.RESERVATION
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(booking_id) OR UPDATE(flight_id) OR UPDATE(status_code)) RETURN;

    DECLARE @bad TABLE (booking_id INT, airline_code CHAR(2), pax INT, max_pax INT);

    ;WITH touched AS (
        SELECT DISTINCT i.booking_id, a.airline_code
        FROM   inserted i
        JOIN   dbo.FLIGHT   f ON f.flight_id = i.flight_id
        JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
        WHERE  i.status_code <> 'CN'
    )
    INSERT INTO @bad
    SELECT t.booking_id, t.airline_code, COUNT(DISTINCT r.passenger_id), al.max_pax_per_booking
    FROM   touched t
    JOIN   dbo.AIRLINE al     ON al.airline_code = t.airline_code AND al.max_pax_per_booking IS NOT NULL
    JOIN   dbo.RESERVATION r  ON r.booking_id = t.booking_id AND r.status_code <> 'CN'
    JOIN   dbo.FLIGHT f2      ON f2.flight_id = r.flight_id
    JOIN   dbo.AIRCRAFT a2    ON a2.aircraft_code = f2.aircraft_code AND a2.airline_code = t.airline_code
    GROUP  BY t.booking_id, t.airline_code, al.max_pax_per_booking
    HAVING COUNT(DISTINCT r.passenger_id) > al.max_pax_per_booking;

    IF EXISTS (SELECT 1 FROM @bad)
    BEGIN
        DECLARE @msg NVARCHAR(200) = (SELECT TOP (1)
            CONCAT('Booking ', booking_id, ' has ', pax, ' passengers; airline ', airline_code,
                   ' allows a maximum of ', max_pax, ' per booking.') FROM @bad);
        ROLLBACK TRANSACTION;
        THROW 51001, @msg, 1;
    END
END;
GO

/* ---- M1 OPTIMIZATION : covering index for fare / revenue look-ups ---- */
CREATE NONCLUSTERED INDEX IX_RES_flight_class_status
    ON dbo.RESERVATION (flight_id, class_code, status_code)
    INCLUDE (fare_amount, age_cat_id, passenger_id, booking_id);
GO
CREATE NONCLUSTERED INDEX IX_AIRCRAFT_airline ON dbo.AIRCRAFT (airline_code) INCLUDE (model);
GO
CREATE NONCLUSTERED INDEX IX_FLIGHT_aircraft  ON dbo.FLIGHT (aircraft_code, departure_time)
    INCLUDE (flight_no, source_airport, dest_airport);
GO

/* ################ INDIVIDUAL COMPONENT : MEMBER 2 ################ */
/* =====================================================================
   INDIVIDUAL COMPONENT - MEMBER 2
   OWNER: Member 2  -  [Full name, TP number]  (design, code, test and presentation of this section)
   Contains: 1 constraint, 1 stored procedure, 1 trigger, 1 optimization strategy
   ===================================================================== */

/* ---- M2 CONSTRAINT : one seat per flight, one active reservation per passenger per flight
        (already created in script 01) ----
   CREATE UNIQUE INDEX UX_RES_seat ON dbo.RESERVATION (flight_id, seat_no)
       WHERE seat_no IS NOT NULL AND status_code <> 'CN';                         */

/* ---- M2 STORED PROCEDURE : sp_cancel_reservation ---- */
CREATE OR ALTER PROCEDURE dbo.sp_cancel_reservation
    @reservation_id  INT,
    @cancel_datetime DATETIME2     = NULL,          -- NULL = now (pass a value for test data)
    @credit_amount   DECIMAL(10,2) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @status CHAR(2), @fare DECIMAL(10,2), @departure DATETIME2, @booker INT,
                @forfeited BIT, @cancellation_id INT, @issued DATE;

        SET @cancel_datetime = ISNULL(@cancel_datetime, SYSDATETIME());

        SELECT @status = r.status_code, @fare = r.fare_amount,
               @departure = f.departure_time, @booker = b.booked_by
        FROM   dbo.RESERVATION r
        JOIN   dbo.FLIGHT  f ON f.flight_id  = r.flight_id
        JOIN   dbo.BOOKING b ON b.booking_id = r.booking_id
        WHERE  r.reservation_id = @reservation_id;

        IF @status IS NULL        THROW 52001, 'Reservation not found.', 1;
        IF @status = 'CN'         THROW 52002, 'Reservation is already cancelled.', 1;
        IF @cancel_datetime >= @departure THROW 52003, 'The flight has already departed.', 1;

        -- under 24 hours before departure: the entire ticket value is lost
        SET @forfeited     = CASE WHEN DATEDIFF(MINUTE, @cancel_datetime, @departure) < 1440 THEN 1 ELSE 0 END;
        SET @credit_amount = CASE WHEN @forfeited = 1 THEN 0 ELSE @fare END;      -- no refund, credit only

        INSERT INTO dbo.CANCELLATION (reservation_id, cancel_datetime, amount_paid, forfeited_flag)
        VALUES (@reservation_id, @cancel_datetime, @fare, @forfeited);
        SET @cancellation_id = SCOPE_IDENTITY();

        UPDATE dbo.RESERVATION SET status_code = 'CN' WHERE reservation_id = @reservation_id;

        IF @credit_amount > 0
        BEGIN
            SET @issued = CAST(@cancel_datetime AS DATE);
            INSERT INTO dbo.CREDIT_ACCOUNT (passenger_id, cancellation_id, credit_amount, issued_date, expiry_date)
            VALUES (@booker, @cancellation_id, @credit_amount, @issued, DATEADD(YEAR, 1, @issued));
        END

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---- M2 TRIGGER : trg_res_child_meal (child meals only for ages 2 to 11) ---- */
CREATE OR ALTER TRIGGER dbo.trg_res_child_meal
ON dbo.RESERVATION
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(meal_id) OR UPDATE(passenger_id) OR UPDATE(flight_id)) RETURN;

    DECLARE @bad TABLE (reservation_id INT, meal_name VARCHAR(60), age INT);

    INSERT INTO @bad
    SELECT i.reservation_id, m.meal_name, dbo.fn_age_on(p.dob, f.departure_time)
    FROM   inserted i
    JOIN   dbo.MEAL      m ON m.meal_id = i.meal_id AND m.child_meal = 1
    JOIN   dbo.PASSENGER p ON p.passenger_id = i.passenger_id
    JOIN   dbo.FLIGHT    f ON f.flight_id = i.flight_id
    WHERE  dbo.fn_age_on(p.dob, f.departure_time) NOT BETWEEN 2 AND 11;

    IF EXISTS (SELECT 1 FROM @bad)
    BEGIN
        DECLARE @msg NVARCHAR(200) = (SELECT TOP (1)
            CONCAT('Meal "', meal_name, '" is a child meal for ages 2 to 11; passenger age is ', age, '.') FROM @bad);
        ROLLBACK TRANSACTION;
        THROW 51002, @msg, 1;
    END
END;
GO

/* ---- M2 OPTIMIZATION : composite indexes + sargable date ranges ---- */
CREATE NONCLUSTERED INDEX IX_FLIGHT_dest_duration
    ON dbo.FLIGHT (dest_airport, duration_min)
    INCLUDE (flight_no, source_airport, departure_time, arrival_time, aircraft_code);
GO
CREATE NONCLUSTERED INDEX IX_FLIGHT_departure
    ON dbo.FLIGHT (departure_time) INCLUDE (aircraft_code, flight_no);
GO
CREATE NONCLUSTERED INDEX IX_MEAL_type ON dbo.MEAL (meal_type) INCLUDE (meal_name);
GO
CREATE NONCLUSTERED INDEX IX_FLIGHT_MEAL_meal ON dbo.FLIGHT_MEAL (meal_id) INCLUDE (flight_id);
GO

/* ################ INDIVIDUAL COMPONENT : MEMBER 3 ################ */
/* =====================================================================
   INDIVIDUAL COMPONENT - MEMBER 3
   OWNER: Member 3  -  [Full name, TP number]  (design, code, test and presentation of this section)
   Contains: 1 constraint, 1 stored procedure, 1 trigger, 1 optimization strategy
   ===================================================================== */

/* ---- M3 CONSTRAINT : a reservation can be cancelled only once (already in script 01) ----
   ALTER TABLE dbo.CANCELLATION ADD CONSTRAINT UQ_CANC_res UNIQUE (reservation_id);        */

/* ---- M3 STORED PROCEDURE : sp_reschedule_reservation ---- */
CREATE OR ALTER PROCEDURE dbo.sp_reschedule_reservation
    @reservation_id  INT,
    @new_flight_id   INT,
    @change_datetime DATETIME2     = NULL,          -- NULL = now
    @extra_charge    DECIMAL(10,2) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRAN;
        DECLARE @change_fee_pct DECIMAL(5,2) = 10.00;          -- ASSUMPTION: change fee = 10 percent of old fare
        DECLARE @status CHAR(2), @old_flight INT, @class CHAR(1), @meal INT, @age_cat INT,
                @infant VARCHAR(3), @passenger INT,
                @old_dep DATETIME2, @old_src CHAR(3), @old_dst CHAR(3),
                @new_dep DATETIME2, @new_src CHAR(3), @new_dst CHAR(3),
                @orig_dep DATETIME2, @seats INT, @forfeited BIT,
                @old_base DECIMAL(10,2), @new_base DECIMAL(10,2), @new_meal INT;

        SET @change_datetime = ISNULL(@change_datetime, SYSDATETIME());

        SELECT @status = status_code, @old_flight = flight_id, @class = class_code, @meal = meal_id,
               @age_cat = age_cat_id, @infant = infant_seat_type, @passenger = passenger_id
        FROM   dbo.RESERVATION WHERE reservation_id = @reservation_id;
        IF @status IS NULL THROW 54001, 'Reservation not found.', 1;
        IF @status = 'CN'  THROW 54002, 'A cancelled reservation cannot be rescheduled.', 1;
        IF @old_flight = @new_flight_id THROW 54003, 'The new flight must be different from the current flight.', 1;

        SELECT @old_dep = departure_time, @old_src = source_airport, @old_dst = dest_airport
        FROM dbo.FLIGHT WHERE flight_id = @old_flight;
        SELECT @new_dep = departure_time, @new_src = source_airport, @new_dst = dest_airport
        FROM dbo.FLIGHT WHERE flight_id = @new_flight_id;
        IF @new_dep IS NULL THROW 54004, 'New flight not found.', 1;

        IF @new_src <> @old_src OR @new_dst <> @old_dst
            THROW 54005, 'Origin and destination cannot change when rescheduling.', 1;
        IF @change_datetime >= @old_dep THROW 54006, 'The original flight has already departed.', 1;
        IF @new_dep <= @change_datetime THROW 54007, 'The new flight must depart in the future.', 1;

        -- new date must be within one year of the ORIGINAL travel date (first flight booked)
        SELECT TOP (1) @orig_dep = f.departure_time
        FROM   dbo.RESCHEDULE rs JOIN dbo.FLIGHT f ON f.flight_id = rs.old_flight_id
        WHERE  rs.reservation_id = @reservation_id ORDER BY rs.reschedule_id;
        SET @orig_dep = ISNULL(@orig_dep, @old_dep);
        IF @new_dep > DATEADD(YEAR, 1, @orig_dep)
            THROW 54008, 'The new travel date must be within one year of the original date.', 1;

        -- subject to availability
        SELECT @seats = seats_available
        FROM   dbo.FLIGHT_CLASS_FARE WITH (UPDLOCK, HOLDLOCK)
        WHERE  flight_id = @new_flight_id AND class_code = @class;
        IF @seats IS NULL THROW 54009, 'This class is not offered on the new flight.', 1;
        IF ISNULL(@infant, 'SEA') <> 'LAP' AND @seats <= 0 THROW 54010, 'No seats available on the new flight.', 1;
        IF EXISTS (SELECT 1 FROM dbo.RESERVATION
                   WHERE passenger_id = @passenger AND flight_id = @new_flight_id AND status_code <> 'CN')
            THROW 54011, 'The passenger already holds a reservation on the new flight.', 1;

        -- additional charge
        SET @forfeited = CASE WHEN DATEDIFF(MINUTE, @change_datetime, @old_dep) < 1440 THEN 1 ELSE 0 END;
        SET @old_base  = dbo.fn_base_fare(@old_flight,    @class, @age_cat, @infant);
        SET @new_base  = dbo.fn_base_fare(@new_flight_id, @class, @age_cat, @infant);
        SET @extra_charge = CASE
              WHEN @forfeited = 1 THEN @new_base                          -- old ticket value lost: pay the new fare
              ELSE CASE WHEN @new_base > @old_base THEN @new_base - @old_base ELSE 0 END
                   + ROUND(@old_base * @change_fee_pct / 100.0, 2) END;   -- fare difference + change fee

        -- keep the meal only if the new flight serves it; seat is re-assigned later
        SET @new_meal = CASE WHEN EXISTS (SELECT 1 FROM dbo.FLIGHT_MEAL
                                          WHERE flight_id = @new_flight_id AND meal_id = @meal)
                             THEN @meal ELSE NULL END;

        INSERT INTO dbo.RESCHEDULE (reservation_id, old_flight_id, new_flight_id, change_datetime, extra_charge, forfeited_flag)
        VALUES (@reservation_id, @old_flight, @new_flight_id, @change_datetime, @extra_charge, @forfeited);

        UPDATE dbo.RESERVATION
        SET    flight_id = @new_flight_id, meal_id = @new_meal, seat_no = NULL,
               status_code = 'RS', fare_amount = fare_amount + @extra_charge
        WHERE  reservation_id = @reservation_id;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ---- M3 TRIGGER : trg_res_unaccompanied (unaccompanied minor rules) ----
   age < 7                 : must travel with an adult (18+) on the same booking and flight
   age 7-12, no adult      : unaccompanied service is MANDATORY (flag = 1)
   flag = 1                : only ages 7-16, only on airlines that offer the service,
                             and not when an adult is travelling with the child          */
CREATE OR ALTER TRIGGER dbo.trg_res_unaccompanied
ON dbo.RESERVATION
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(flight_id) OR UPDATE(unaccompanied_flag) OR UPDATE(passenger_id)) RETURN;

    DECLARE @bad TABLE (reservation_id INT, reason NVARCHAR(200));

    ;WITH r AS (
        SELECT i.reservation_id, i.booking_id, i.flight_id, i.unaccompanied_flag,
               dbo.fn_age_on(p.dob, f.departure_time) AS age,
               al.unaccompanied_service
        FROM   inserted i
        JOIN   dbo.PASSENGER p ON p.passenger_id = i.passenger_id
        JOIN   dbo.FLIGHT    f ON f.flight_id    = i.flight_id
        JOIN   dbo.AIRCRAFT  a ON a.aircraft_code = f.aircraft_code
        JOIN   dbo.AIRLINE  al ON al.airline_code = a.airline_code
        WHERE  i.status_code <> 'CN'
    ), x AS (
        SELECT r.*,
               CASE WHEN EXISTS (
                        SELECT 1
                        FROM   dbo.RESERVATION o
                        JOIN   dbo.PASSENGER op ON op.passenger_id = o.passenger_id
                        JOIN   dbo.FLIGHT    ofl ON ofl.flight_id  = o.flight_id
                        WHERE  o.booking_id = r.booking_id AND o.flight_id = r.flight_id
                          AND  o.reservation_id <> r.reservation_id AND o.status_code <> 'CN'
                          AND  dbo.fn_age_on(op.dob, ofl.departure_time) >= 18)
                    THEN 1 ELSE 0 END AS accompanied
        FROM r
    )
    INSERT INTO @bad
    SELECT reservation_id,
           CASE
             WHEN age < 7 AND accompanied = 0
                  THEN N'A passenger under 7 cannot travel without an adult (18+) on the same booking and flight.'
             WHEN age BETWEEN 7 AND 12 AND accompanied = 0 AND unaccompanied_flag = 0
                  THEN N'Unaccompanied minor service is mandatory for ages 7 to 12 travelling without an adult.'
             WHEN unaccompanied_flag = 1 AND (age NOT BETWEEN 7 AND 16)
                  THEN N'Unaccompanied minor service is only for passengers aged 7 to 16.'
             WHEN unaccompanied_flag = 1 AND unaccompanied_service = 0
                  THEN N'This airline does not offer unaccompanied minor service.'
             WHEN unaccompanied_flag = 1 AND age BETWEEN 7 AND 12 AND accompanied = 1
                  THEN N'Service is not required when the child travels with an adult.'
           END
    FROM x
    WHERE (age < 7 AND accompanied = 0)
       OR (age BETWEEN 7 AND 12 AND accompanied = 0 AND unaccompanied_flag = 0)
       OR (unaccompanied_flag = 1 AND (age NOT BETWEEN 7 AND 16 OR unaccompanied_service = 0
                                       OR (age BETWEEN 7 AND 12 AND accompanied = 1)));

    IF EXISTS (SELECT 1 FROM @bad)
    BEGIN
        DECLARE @msg NVARCHAR(200) = (SELECT TOP (1) reason FROM @bad);
        ROLLBACK TRANSACTION;
        THROW 51003, @msg, 1;
    END
END;
GO

/* ---- M3 OPTIMIZATION : filtered + covering indexes ---- */
CREATE NONCLUSTERED INDEX IX_RES_unaccompanied
    ON dbo.RESERVATION (flight_id, passenger_id)
    INCLUDE (booking_id, status_code)
    WHERE unaccompanied_flag = 1;
GO
CREATE NONCLUSTERED INDEX IX_RES_meal
    ON dbo.RESERVATION (meal_id) WHERE meal_id IS NOT NULL;
GO
CREATE NONCLUSTERED INDEX IX_RES_passenger
    ON dbo.RESERVATION (passenger_id) INCLUDE (flight_id, class_code, status_code, infant_seat_type);
GO
CREATE NONCLUSTERED INDEX IX_BOOKING_booker ON dbo.BOOKING (booked_by) INCLUDE (booking_date, trip_type);
GO
