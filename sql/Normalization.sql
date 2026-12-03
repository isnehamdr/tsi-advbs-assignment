/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 1 : NORMALIZATION  (UNF → 1NF → 2NF → 3NF)  - SQL Server
   Run order: 01_normalization_3NF.sql  →  02_denormalization.sql
   ---------------------------------------------------------------------
   PART A  Normalization demonstration (schema [demo])
   PART B  Final 3NF schema (schema [dbo])
   PART C  Seed data for lookup tables
   PART D  Verification
   ===================================================================== */

IF DB_ID('TSI_DB') IS NULL CREATE DATABASE TSI_DB;
GO
USE TSI_DB;
GO


/* =====================================================================
   PART A - NORMALIZATION DEMONSTRATION
   ===================================================================== */
IF SCHEMA_ID('demo') IS NULL EXEC('CREATE SCHEMA demo');
GO

DROP TABLE IF EXISTS demo.NF2_Reservation, demo.NF2_Flight, demo.NF2_Passenger, demo.NF2_Booking;
DROP TABLE IF EXISTS demo.NF1_Ticket;
DROP TABLE IF EXISTS demo.UNF_Ticket;
GO

/* ---------------------------------------------------------------------
   STEP 1 - UNF (Unnormalized Form)
   Problems: repeating groups (passengers + flight segments) in single cells
   --------------------------------------------------------------------- */


CREATE TABLE demo.UNF_Ticket (
    booking_id      VARCHAR(10),
    booked_by_name  VARCHAR(100),
    booking_date    DATE,
    trip_type       VARCHAR(15),
    passengers      VARCHAR(400),   -- repeating group
    segments        VARCHAR(600)    -- repeating group
);

INSERT INTO demo.UNF_Ticket VALUES
('B1001','Ram Rai','2026-12-01','Multi-city',
 'P1:Ram Rai:1990-01-01:Adult; P2:Sita Rai:2018-05-05:Child',
 '1:SQ401:SQ:Singapore Airlines:SIN>KTM:E:Economy:12A:450.00; 2:SQ402:SQ:Singapore Airlines:KTM>DEL:E:Economy:12B:300.00');
GO

/* ---------------------------------------------------------------------
   STEP 2 - 1NF : Atomic values + Primary Key
   Key = (booking_id, passenger_id, segment_no)
   --------------------------------------------------------------------- */

   CREATE TABLE demo.NF1_Ticket (
    booking_id      VARCHAR(10)   NOT NULL,
    passenger_id    VARCHAR(10)   NOT NULL,
    segment_no      INT           NOT NULL,
    booked_by_name  VARCHAR(100)  NOT NULL,
    booking_date    DATE          NOT NULL,
    trip_type       VARCHAR(15)   NOT NULL,
    passenger_name  VARCHAR(100)  NOT NULL,
    dob             DATE          NOT NULL,
    age_category    VARCHAR(10)   NOT NULL,
    flight_no       VARCHAR(10)   NOT NULL,
    airline_code    CHAR(2)       NOT NULL,
    airline_name    VARCHAR(60)   NOT NULL,
    source_airport  CHAR(3)       NOT NULL,
    dest_airport    CHAR(3)       NOT NULL,
    class_code      CHAR(1)       NOT NULL,
    class_name      VARCHAR(20)   NOT NULL,
    seat_no         VARCHAR(5)    NULL,
    fare_amount     DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_NF1_Ticket PRIMARY KEY (booking_id, passenger_id, segment_no)
);

INSERT INTO demo.NF1_Ticket VALUES
('B1001','P1',1,'Ram Rai','2026-12-01','Multi-city','Ram Rai', '1990-01-01','Adult','SQ401','SQ','Singapore Airlines','SIN','KTM','E','Economy','12A',450.00),
('B1001','P1',2,'Ram Rai','2026-12-01','Multi-city','Ram Rai', '1990-01-01','Adult','SQ402','SQ','Singapore Airlines','KTM','DEL','E','Economy','12B',300.00),
('B1001','P2',1,'Ram Rai','2026-12-01','Multi-city','Sita Rai','2018-05-05','Child','SQ401','SQ','Singapore Airlines','SIN','KTM','E','Economy','12C',337.50),
('B1001','P2',2,'Ram Rai','2026-12-01','Multi-city','Sita Rai','2018-05-05','Child','SQ402','SQ','Singapore Airlines','KTM','DEL','E','Economy','12D',225.00);
GO

/* ---------------------------------------------------------------------
   STEP 3 - 2NF : Remove PARTIAL dependencies
   --------------------------------------------------------------------- */
CREATE TABLE demo.NF2_Booking (
    booking_id      VARCHAR(10) PRIMARY KEY,
    booked_by_name  VARCHAR(100) NOT NULL,
    booking_date    DATE NOT NULL,
    trip_type       VARCHAR(15) NOT NULL
);


CREATE TABLE demo.NF2_Passenger (
    passenger_id    VARCHAR(10) PRIMARY KEY,
    passenger_name  VARCHAR(100) NOT NULL,
    dob             DATE NOT NULL,
    age_category    VARCHAR(10) NOT NULL
);

CREATE TABLE demo.NF2_Flight (
    flight_no       VARCHAR(10) PRIMARY KEY,
    airline_code    CHAR(2) NOT NULL,
    airline_name    VARCHAR(60) NOT NULL,   -- still transitive
    source_airport  CHAR(3) NOT NULL,
    dest_airport    CHAR(3) NOT NULL
);

CREATE TABLE demo.NF2_Reservation (
    booking_id      VARCHAR(10) NOT NULL REFERENCES demo.NF2_Booking(booking_id),
    passenger_id    VARCHAR(10) NOT NULL REFERENCES demo.NF2_Passenger(passenger_id),
    segment_no      INT NOT NULL,
    flight_no       VARCHAR(10) NOT NULL REFERENCES demo.NF2_Flight(flight_no),
    class_code      CHAR(1) NOT NULL,
    class_name      VARCHAR(20) NOT NULL,   -- still transitive
    seat_no         VARCHAR(5) NULL,
    fare_amount     DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_NF2_Reservation PRIMARY KEY (booking_id, passenger_id, segment_no)
);


INSERT INTO demo.NF2_Booking
SELECT DISTINCT booking_id, booked_by_name, booking_date, trip_type FROM demo.NF1_Ticket;

INSERT INTO demo.NF2_Passenger
SELECT DISTINCT passenger_id, passenger_name, dob, age_category FROM demo.NF1_Ticket;

INSERT INTO demo.NF2_Flight
SELECT DISTINCT flight_no, airline_code, airline_name, source_airport, dest_airport FROM demo.NF1_Ticket;

INSERT INTO demo.NF2_Reservation
SELECT booking_id, passenger_id, segment_no, flight_no, class_code, class_name, seat_no, fare_amount
FROM demo.NF1_Ticket;
GO

/* ---------------------------------------------------------------------
   STEP 4 - 3NF : Remove TRANSITIVE dependencies
   Final schema is created in PART B
   --------------------------------------------------------------------- */
GO


/* =====================================================================
   PART B - FINAL 3NF SCHEMA (dbo)
   ===================================================================== */

-- Drop in reverse dependency order
DROP TABLE IF EXISTS dbo.CREDIT_USAGE, dbo.CREDIT_ACCOUNT, dbo.RESCHEDULE, dbo.CANCELLATION,
                     dbo.RESERVATION, dbo.BOOKING, dbo.PASSENGER, dbo.RESERVATION_STATUS,
                     dbo.AGE_CATEGORY, dbo.FLIGHT_MEAL, dbo.MEAL, dbo.FLIGHT_CLASS_FARE,
                     dbo.FLIGHT, dbo.AIRCRAFT_CLASS, dbo.TRAVEL_CLASS, dbo.AIRCRAFT,
                     dbo.AIRLINE, dbo.AIRPORT, dbo.CITY, dbo.COUNTRY;
GO


-- 1. COUNTRY
CREATE TABLE dbo.COUNTRY (
    country_id   INT IDENTITY(1,1) CONSTRAINT PK_COUNTRY PRIMARY KEY,
    country_name VARCHAR(60) NOT NULL CONSTRAINT UQ_COUNTRY_name UNIQUE
);

-- 2. CITY
CREATE TABLE dbo.CITY (
    city_id     INT IDENTITY(1,1) CONSTRAINT PK_CITY PRIMARY KEY,
    city_code   CHAR(3)     NOT NULL CONSTRAINT UQ_CITY_code UNIQUE,
    city_name   VARCHAR(60) NOT NULL,
    country_id  INT         NOT NULL CONSTRAINT FK_CITY_COUNTRY REFERENCES dbo.COUNTRY(country_id)
);

-- 3. AIRPORT
CREATE TABLE dbo.AIRPORT (
    airport_code CHAR(3)      CONSTRAINT PK_AIRPORT PRIMARY KEY,
    airport_name VARCHAR(100) NOT NULL,
    city_id      INT          NOT NULL CONSTRAINT FK_AIRPORT_CITY REFERENCES dbo.CITY(city_id)
);

-- 4. AIRLINE
CREATE TABLE dbo.AIRLINE (
    airline_code          CHAR(2)       CONSTRAINT PK_AIRLINE PRIMARY KEY,
    airline_name          VARCHAR(60)   NOT NULL CONSTRAINT UQ_AIRLINE_name UNIQUE,
    max_pax_per_booking   INT           NULL CONSTRAINT CK_AIRLINE_maxpax CHECK (max_pax_per_booking IS NULL OR max_pax_per_booking > 0),
    unaccompanied_service BIT           NOT NULL CONSTRAINT DF_AIRLINE_unacc DEFAULT 0,
    wheelchair_service    BIT           NOT NULL CONSTRAINT DF_AIRLINE_wc DEFAULT 0,
    infant_lap_percent    DECIMAL(5,2)  NOT NULL CONSTRAINT DF_AIRLINE_lap DEFAULT 12.00
                          CONSTRAINT CK_AIRLINE_lap CHECK (infant_lap_percent BETWEEN 10 AND 15),
    unaccompanied_fee     DECIMAL(10,2) NOT NULL CONSTRAINT DF_AIRLINE_unfee DEFAULT 0
                          CONSTRAINT CK_AIRLINE_unfee CHECK (unaccompanied_fee >= 0),
    extra_baggage_rate    DECIMAL(10,2) NOT NULL CONSTRAINT DF_AIRLINE_bag DEFAULT 0
                          CONSTRAINT CK_AIRLINE_bag CHECK (extra_baggage_rate >= 0)
);

-- 5. AIRCRAFT
CREATE TABLE dbo.AIRCRAFT (
    aircraft_code VARCHAR(10) CONSTRAINT PK_AIRCRAFT PRIMARY KEY,
    airline_code  CHAR(2)     NOT NULL CONSTRAINT FK_AIRCRAFT_AIRLINE REFERENCES dbo.AIRLINE(airline_code),
    model         VARCHAR(50) NOT NULL
);

-- 6. TRAVEL_CLASS
CREATE TABLE dbo.TRAVEL_CLASS (
    class_code CHAR(1)     CONSTRAINT PK_TRAVEL_CLASS PRIMARY KEY
                           CONSTRAINT CK_CLASS_code CHECK (class_code IN ('F','B','E')),
    class_name VARCHAR(20) NOT NULL CONSTRAINT UQ_CLASS_name UNIQUE
);

-- 7. AIRCRAFT_CLASS
CREATE TABLE dbo.AIRCRAFT_CLASS (
    aircraft_code VARCHAR(10) NOT NULL CONSTRAINT FK_AC_AIRCRAFT REFERENCES dbo.AIRCRAFT(aircraft_code),
    class_code    CHAR(1)     NOT NULL CONSTRAINT FK_AC_CLASS REFERENCES dbo.TRAVEL_CLASS(class_code),
    seat_capacity INT         NOT NULL CONSTRAINT CK_AC_cap CHECK (seat_capacity > 0),
    CONSTRAINT PK_AIRCRAFT_CLASS PRIMARY KEY (aircraft_code, class_code)
);

-- 8. FLIGHT   (CORRECTED: airline_code added)
CREATE TABLE dbo.FLIGHT (
    flight_id       INT IDENTITY(1,1) CONSTRAINT PK_FLIGHT PRIMARY KEY,
    flight_no       VARCHAR(10)  NOT NULL,
    airline_code    CHAR(2)      NOT NULL CONSTRAINT FK_FLIGHT_AIRLINE REFERENCES dbo.AIRLINE(airline_code),
    aircraft_code   VARCHAR(10)  NOT NULL CONSTRAINT FK_FLIGHT_AIRCRAFT REFERENCES dbo.AIRCRAFT(aircraft_code),
    source_airport  CHAR(3)      NOT NULL CONSTRAINT FK_FLIGHT_SRC REFERENCES dbo.AIRPORT(airport_code),
    dest_airport    CHAR(3)      NOT NULL CONSTRAINT FK_FLIGHT_DEST REFERENCES dbo.AIRPORT(airport_code),
    departure_time  DATETIME2(0) NOT NULL,
    arrival_time    DATETIME2(0) NOT NULL,
    duration_min    INT          NOT NULL CONSTRAINT CK_FLIGHT_dur CHECK (duration_min > 0),
    CONSTRAINT UQ_FLIGHT_no_dep UNIQUE (flight_no, departure_time),
    CONSTRAINT CK_FLIGHT_route CHECK (source_airport <> dest_airport),
    CONSTRAINT CK_FLIGHT_times CHECK (arrival_time > departure_time)
);

-- 9. FLIGHT_CLASS_FARE
CREATE TABLE dbo.FLIGHT_CLASS_FARE (
    flight_id        INT          NOT NULL CONSTRAINT FK_FCF_FLIGHT REFERENCES dbo.FLIGHT(flight_id),
    class_code       CHAR(1)      NOT NULL CONSTRAINT FK_FCF_CLASS REFERENCES dbo.TRAVEL_CLASS(class_code),
    adult_fare       DECIMAL(10,2) NOT NULL CONSTRAINT CK_FCF_fare CHECK (adult_fare > 0),
    baggage_limit_kg INT          NOT NULL CONSTRAINT DF_FCF_bag DEFAULT 20 
                                  CONSTRAINT CK_FCF_bag CHECK (baggage_limit_kg >= 0),
    CONSTRAINT PK_FLIGHT_CLASS_FARE PRIMARY KEY (flight_id, class_code)
);

-- 10. MEAL
CREATE TABLE dbo.MEAL (
    meal_id    INT IDENTITY(1,1) CONSTRAINT PK_MEAL PRIMARY KEY,
    meal_name  VARCHAR(60) NOT NULL CONSTRAINT UQ_MEAL_name UNIQUE,
    meal_type  VARCHAR(10) NOT NULL CONSTRAINT CK_MEAL_type CHECK (meal_type IN ('Veg','Non-Veg')),
    child_meal BIT         NOT NULL CONSTRAINT DF_MEAL_child DEFAULT 0
);

-- 11. FLIGHT_MEAL
CREATE TABLE dbo.FLIGHT_MEAL (
    flight_id INT NOT NULL CONSTRAINT FK_FM_FLIGHT REFERENCES dbo.FLIGHT(flight_id),
    meal_id   INT NOT NULL CONSTRAINT FK_FM_MEAL REFERENCES dbo.MEAL(meal_id),
    CONSTRAINT PK_FLIGHT_MEAL PRIMARY KEY (flight_id, meal_id)
);

-- 12. AGE_CATEGORY
CREATE TABLE dbo.AGE_CATEGORY (
    age_cat_id    INT          CONSTRAINT PK_AGE_CATEGORY PRIMARY KEY,
    category_name VARCHAR(10)  NOT NULL CONSTRAINT UQ_AGE_name UNIQUE,
    min_age       INT          NOT NULL CONSTRAINT CK_AGE_min CHECK (min_age >= 0),
    max_age       INT          NULL,
    fare_percent  DECIMAL(5,2) NOT NULL CONSTRAINT CK_AGE_pct CHECK (fare_percent BETWEEN 0 AND 100),
    CONSTRAINT CK_AGE_range CHECK (max_age IS NULL OR max_age >= min_age)
);

-- 13. RESERVATION_STATUS
CREATE TABLE dbo.RESERVATION_STATUS (
    status_code CHAR(2)     CONSTRAINT PK_RESERVATION_STATUS PRIMARY KEY,
    description VARCHAR(30) NOT NULL CONSTRAINT UQ_STATUS_desc UNIQUE
);

-- 14. PASSENGER
CREATE TABLE dbo.PASSENGER (
    passenger_id INT IDENTITY(1,1) CONSTRAINT PK_PASSENGER PRIMARY KEY,
    first_name   VARCHAR(50)  NOT NULL,
    last_name    VARCHAR(50)  NOT NULL,
    dob          DATE         NOT NULL CONSTRAINT CK_PAX_dob CHECK (dob <= CAST(GETDATE() AS DATE)),
    passport_no  VARCHAR(20)  NOT NULL CONSTRAINT UQ_PAX_passport UNIQUE,
    email        VARCHAR(100) NULL
);

-- 15. BOOKING
CREATE TABLE dbo.BOOKING (
    booking_id   INT IDENTITY(1,1) CONSTRAINT PK_BOOKING PRIMARY KEY,
    booked_by    INT          NOT NULL CONSTRAINT FK_BOOKING_PAX REFERENCES dbo.PASSENGER(passenger_id),
    booking_date DATETIME2(0) NOT NULL CONSTRAINT DF_BOOKING_date DEFAULT SYSDATETIME(),
    trip_type    VARCHAR(15)  NOT NULL CONSTRAINT CK_BOOKING_trip 
                 CHECK (trip_type IN ('One-way','Round-trip','Multi-city'))
);

-- 16. RESERVATION
CREATE TABLE dbo.RESERVATION (
    reservation_id     INT IDENTITY(1,1) CONSTRAINT PK_RESERVATION PRIMARY KEY,
    booking_id         INT     NOT NULL CONSTRAINT FK_RES_BOOKING REFERENCES dbo.BOOKING(booking_id),
    passenger_id       INT     NOT NULL CONSTRAINT FK_RES_PAX REFERENCES dbo.PASSENGER(passenger_id),
    flight_id          INT     NOT NULL,
    class_code         CHAR(1) NOT NULL,
    meal_id            INT     NULL,
    status_code        CHAR(2) NOT NULL CONSTRAINT DF_RES_status DEFAULT 'CF'
                               CONSTRAINT FK_RES_STATUS REFERENCES dbo.RESERVATION_STATUS(status_code),
    segment_no         INT     NOT NULL CONSTRAINT CK_RES_seg CHECK (segment_no > 0),
    seat_no            VARCHAR(5) NULL,
    infant_seat_type   VARCHAR(3) NULL CONSTRAINT CK_RES_infant CHECK (infant_seat_type IN ('LAP','SEA')),
    extra_baggage_kg   INT     NOT NULL CONSTRAINT DF_RES_bag DEFAULT 0 CONSTRAINT CK_RES_bag CHECK (extra_baggage_kg >= 0),
    wheelchair_flag    BIT     NOT NULL CONSTRAINT DF_RES_wc DEFAULT 0,
    unaccompanied_flag BIT     NOT NULL CONSTRAINT DF_RES_un DEFAULT 0,

    CONSTRAINT FK_RES_FCF FOREIGN KEY (flight_id, class_code) 
               REFERENCES dbo.FLIGHT_CLASS_FARE(flight_id, class_code),
    CONSTRAINT FK_RES_FM  FOREIGN KEY (flight_id, meal_id)    
               REFERENCES dbo.FLIGHT_MEAL(flight_id, meal_id),
    CONSTRAINT UQ_RES_booking_seg UNIQUE (booking_id, passenger_id, segment_no)
);

-- Unique indexes for business rules
CREATE UNIQUE INDEX UX_RES_seat 
ON dbo.RESERVATION(flight_id, seat_no)
WHERE seat_no IS NOT NULL AND status_code <> 'CN';

CREATE UNIQUE INDEX UX_RES_pax_flight 
ON dbo.RESERVATION(passenger_id, flight_id)
WHERE status_code <> 'CN';
GO


-- 17. CANCELLATION
CREATE TABLE dbo.CANCELLATION (
    cancellation_id INT IDENTITY(1,1) CONSTRAINT PK_CANCELLATION PRIMARY KEY,
    reservation_id  INT NOT NULL CONSTRAINT FK_CANC_RES REFERENCES dbo.RESERVATION(reservation_id)
                             CONSTRAINT UQ_CANC_res UNIQUE,
    cancel_datetime DATETIME2(0) NOT NULL CONSTRAINT DF_CANC_dt DEFAULT SYSDATETIME()
);

-- 18. RESCHEDULE
CREATE TABLE dbo.RESCHEDULE (
    reschedule_id   INT IDENTITY(1,1) CONSTRAINT PK_RESCHEDULE PRIMARY KEY,
    reservation_id  INT NOT NULL CONSTRAINT FK_RESCH_RES REFERENCES dbo.RESERVATION(reservation_id),
    old_flight_id   INT NOT NULL CONSTRAINT FK_RESCH_OLD REFERENCES dbo.FLIGHT(flight_id),
    new_flight_id   INT NOT NULL CONSTRAINT FK_RESCH_NEW REFERENCES dbo.FLIGHT(flight_id),
    change_datetime DATETIME2(0) NOT NULL CONSTRAINT DF_RESCH_dt DEFAULT SYSDATETIME(),
    extra_charge    DECIMAL(10,2) NOT NULL CONSTRAINT DF_RESCH_chg DEFAULT 0 
                    CONSTRAINT CK_RESCH_chg CHECK (extra_charge >= 0),
    CONSTRAINT CK_RESCH_diff CHECK (old_flight_id <> new_flight_id)
);

-- 19. CREDIT_ACCOUNT
CREATE TABLE dbo.CREDIT_ACCOUNT (
    credit_id       INT IDENTITY(1,1) CONSTRAINT PK_CREDIT_ACCOUNT PRIMARY KEY,
    passenger_id    INT  NOT NULL CONSTRAINT FK_CREDIT_PAX REFERENCES dbo.PASSENGER(passenger_id),
    cancellation_id INT  NOT NULL CONSTRAINT FK_CREDIT_CANC REFERENCES dbo.CANCELLATION(cancellation_id)
                                  CONSTRAINT UQ_CREDIT_canc UNIQUE,
    credit_amount   DECIMAL(10,2) NOT NULL CONSTRAINT CK_CREDIT_amt CHECK (credit_amount >= 0),
    issued_date     DATE NOT NULL CONSTRAINT DF_CREDIT_issued DEFAULT CAST(GETDATE() AS DATE),
    expiry_date     DATE NOT NULL,
    CONSTRAINT CK_CREDIT_expiry CHECK (expiry_date = DATEADD(YEAR, 1, issued_date))
);

-- 20. CREDIT_USAGE
CREATE TABLE dbo.CREDIT_USAGE (
    credit_id   INT NOT NULL CONSTRAINT FK_CU_CREDIT REFERENCES dbo.CREDIT_ACCOUNT(credit_id),
    booking_id  INT NOT NULL CONSTRAINT FK_CU_BOOKING REFERENCES dbo.BOOKING(booking_id),
    amount_used DECIMAL(10,2) NOT NULL CONSTRAINT CK_CU_amt CHECK (amount_used > 0),
    CONSTRAINT PK_CREDIT_USAGE PRIMARY KEY (credit_id, booking_id)
);
GO


/* =====================================================================
   PART C - SEED DATA
   ===================================================================== */
INSERT INTO dbo.TRAVEL_CLASS (class_code, class_name) VALUES
('F','First'), ('B','Business'), ('E','Economy');

INSERT INTO dbo.AGE_CATEGORY (age_cat_id, category_name, min_age, max_age, fare_percent) VALUES
(1, 'Infant',  0,  1,   10.00),
(2, 'Child',   2, 12,   75.00),
(3, 'Adult',  13, 64,  100.00),
(4, 'Senior', 65, NULL,  90.00);

INSERT INTO dbo.RESERVATION_STATUS (status_code, description) VALUES
('CF','Confirmed'), ('PN','Pending'), ('RS','Rescheduled'), ('CN','Cancelled');
GO

/* =====================================================================
   PART D - VERIFICATION
   ===================================================================== */
SELECT COUNT(*) AS total_tables FROM INFORMATION_SCHEMA.TABLES 
WHERE TABLE_SCHEMA = 'dbo' AND TABLE_TYPE = 'BASE TABLE';

SELECT COUNT(*) AS foreign_keys FROM sys.foreign_keys;
SELECT COUNT(*) AS check_constraints FROM sys.check_constraints;

PRINT 'Normalization script completed successfully.';
GO