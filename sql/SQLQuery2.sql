/* =====================================================================
   TSI - CT004-3-3-ADVBS  |  SECTION 4.4 SQL QUERIES (15 queries)
   Run order: Normalization -> Denormalization -> 03 -> 04 -> 04b -> this file
   Run ONE block at a time (highlight from the comment to its GO, press F5),
   then screenshot the Results grid for the report.
   ===================================================================== */
USE TSI_DB;
GO

/* =====================================================================
   STUDENT 1
   ===================================================================== */

/* S1-Q1  Aircraft code, class code, expected revenue per class + total per aircraft
          for a given airline in a single journey (all flights on the given date).
          Expected revenue = seat capacity x adult fare. */
DECLARE @airline_code CHAR(2) = 'SQ', @journey_date DATE = '2025-03-10';

SELECT CASE WHEN GROUPING(f.aircraft_code) = 1 THEN 'ALL AIRCRAFT' ELSE f.aircraft_code END AS aircraft_code,
       CASE WHEN GROUPING(fc.class_code) = 1 AND GROUPING(f.aircraft_code) = 0 THEN 'AIRCRAFT TOTAL'
            WHEN GROUPING(fc.class_code) = 1 THEN 'GRAND TOTAL'
            ELSE fc.class_code END                                                             AS class_code,
       SUM(ac.seat_capacity * fc.adult_fare)                                                   AS expected_revenue
FROM   dbo.FLIGHT f
JOIN   dbo.AIRCRAFT a            ON a.aircraft_code  = f.aircraft_code
JOIN   dbo.AIRCRAFT_CLASS ac     ON ac.aircraft_code = f.aircraft_code
JOIN   dbo.FLIGHT_CLASS_FARE fc  ON fc.flight_id = f.flight_id AND fc.class_code = ac.class_code
WHERE  a.airline_code = @airline_code
  AND  f.departure_time >= @journey_date
  AND  f.departure_time <  DATEADD(DAY, 1, @journey_date)
GROUP  BY ROLLUP (f.aircraft_code, fc.class_code)
ORDER  BY GROUPING(f.aircraft_code), f.aircraft_code, GROUPING(fc.class_code), fc.class_code;
GO

/* S1-Q2  All passenger numbers with the description of their reservation status
          for a specific airline. */
DECLARE @airline_code CHAR(2) = 'SQ';

SELECT p.passenger_id,
       p.first_name + ' ' + p.last_name AS passenger_name,
       r.reservation_id, f.flight_no, f.departure_time,
       rs.description                   AS reservation_status
FROM   dbo.RESERVATION r
JOIN   dbo.PASSENGER p           ON p.passenger_id = r.passenger_id
JOIN   dbo.RESERVATION_STATUS rs ON rs.status_code = r.status_code
JOIN   dbo.FLIGHT f              ON f.flight_id    = r.flight_id
JOIN   dbo.AIRCRAFT a            ON a.aircraft_code = f.aircraft_code
WHERE  a.airline_code = @airline_code
ORDER  BY p.passenger_id, f.departure_time;
GO

/* S1-Q3  Airline most frequently travelled for a given source / destination in a
          date range (ties kept). Needs 04b so SIN > KTM has two airlines (SQ, TG). */
DECLARE @src CHAR(3) = 'SIN', @dst CHAR(3) = 'KTM',
        @from DATE = '2025-01-01', @to DATE = '2025-12-31';

SELECT TOP (1) WITH TIES
       al.airline_code, al.airline_name, COUNT(*) AS passengers_travelled
FROM   dbo.RESERVATION r
JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
WHERE  f.source_airport = @src AND f.dest_airport = @dst
  AND  f.departure_time >= @from AND f.departure_time < DATEADD(DAY, 1, @to)
  AND  r.status_code <> 'CN'
GROUP  BY al.airline_code, al.airline_name
ORDER  BY COUNT(*) DESC;
GO

/* (optional screenshot - shows both airlines so the result can be justified) */
SELECT al.airline_name, COUNT(*) AS passengers_travelled
FROM   dbo.RESERVATION r
JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
WHERE  f.source_airport = 'SIN' AND f.dest_airport = 'KTM'
  AND  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
  AND  r.status_code <> 'CN'
GROUP  BY al.airline_name
ORDER  BY COUNT(*) DESC;
GO

/* S1-Q4  Passengers per age category on a specified flight of a specified airline
          in 2025: detailed breakup + flight total + overall total (ROLLUP).
          Set @flight_no = NULL to run it for all flights of the airline. */
DECLARE @airline_code CHAR(2) = 'SQ', @flight_no VARCHAR(10) = 'SQ401';

SELECT CASE WHEN GROUPING(f.flight_no) = 1 THEN 'ALL FLIGHTS' ELSE f.flight_no END           AS flight_no,
       CASE WHEN GROUPING(g.category_name) = 1 AND GROUPING(f.flight_no) = 0 THEN 'FLIGHT TOTAL'
            WHEN GROUPING(g.category_name) = 1 THEN 'OVERALL TOTAL'
            ELSE g.category_name END                                                          AS age_category,
       COUNT(r.reservation_id)                                                                AS passengers
FROM  (SELECT DISTINCT f1.flight_id, f1.flight_no
       FROM   dbo.FLIGHT f1
       JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f1.aircraft_code
       WHERE  a.airline_code = @airline_code
         AND  f1.departure_time >= '2025-01-01' AND f1.departure_time < '2026-01-01'
         AND  (@flight_no IS NULL OR f1.flight_no = @flight_no)) f
CROSS  JOIN dbo.AGE_CATEGORY g
LEFT   JOIN dbo.RESERVATION r ON r.flight_id = f.flight_id AND r.age_cat_id = g.age_cat_id
                              AND r.status_code <> 'CN'
GROUP  BY ROLLUP (f.flight_no, g.category_name)
ORDER  BY GROUPING(f.flight_no), f.flight_no, GROUPING(g.category_name), MIN(g.age_cat_id);
GO

/* S1-Q5  OWN QUERY - Route revenue ranking per airline in 2025 with each route's
          share of the airline's revenue (CTE + window functions). */
;WITH route_revenue AS (
    SELECT al.airline_code, al.airline_name, f.source_airport, f.dest_airport,
           COUNT(*)            AS tickets_sold,
           SUM(r.fare_amount)  AS revenue
    FROM   dbo.RESERVATION r
    JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
    JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
    JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
    WHERE  r.status_code <> 'CN'
      AND  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
    GROUP  BY al.airline_code, al.airline_name, f.source_airport, f.dest_airport
)
SELECT airline_name,
       source_airport + ' > ' + dest_airport                                   AS route,
       tickets_sold, revenue,
       RANK() OVER (PARTITION BY airline_code ORDER BY revenue DESC)           AS rank_in_airline,
       CAST(100.0 * revenue / SUM(revenue) OVER (PARTITION BY airline_code)
            AS DECIMAL(5,2))                                                   AS pct_of_airline_revenue
FROM   route_revenue
ORDER  BY airline_name, rank_in_airline;
GO

/* =====================================================================
   STUDENT 2
   ===================================================================== */

/* S2-Q1  Details of flights to a given city code, least duration first. */
DECLARE @city_code CHAR(3) = 'KTM';

SELECT f.flight_id, f.flight_no, al.airline_name,
       sc.city_name AS from_city, f.source_airport,
       dc.city_name AS to_city,   f.dest_airport,
       f.departure_time, f.arrival_time, f.duration_min, f.meal_service
FROM   dbo.FLIGHT f
JOIN   dbo.AIRPORT da ON da.airport_code = f.dest_airport
JOIN   dbo.CITY    dc ON dc.city_id = da.city_id AND dc.city_code = @city_code
JOIN   dbo.AIRPORT sa ON sa.airport_code = f.source_airport
JOIN   dbo.CITY    sc ON sc.city_id = sa.city_id
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
ORDER  BY f.duration_min ASC, f.departure_time;
GO

/* S2-Q2  Types of non-vegetarian meals offered on flights. */
SELECT m.meal_id, m.meal_name, COUNT(DISTINCT fm.flight_id) AS flights_offered_on
FROM   dbo.MEAL m
JOIN   dbo.FLIGHT_MEAL fm ON fm.meal_id = m.meal_id
WHERE  m.meal_type = 'Non-Veg'
GROUP  BY m.meal_id, m.meal_name
ORDER  BY m.meal_name;
GO

/* S2-Q3  Countries to which TSI provides flight reservations (no duplicates). */
SELECT DISTINCT co.country_name
FROM   dbo.FLIGHT f
JOIN   dbo.AIRPORT ap ON ap.airport_code = f.dest_airport
JOIN   dbo.CITY    c  ON c.city_id = ap.city_id
JOIN   dbo.COUNTRY co ON co.country_id = c.country_id
ORDER  BY co.country_name;
GO

/* S2-Q4  Flights scheduled in 2025 per airline: breakup per flight number
          + airline total + overall total (ROLLUP). */
SELECT CASE WHEN GROUPING(al.airline_name) = 1 THEN 'ALL AIRLINES' ELSE al.airline_name END AS airline_name,
       CASE WHEN GROUPING(f.flight_no) = 1 AND GROUPING(al.airline_name) = 0 THEN 'AIRLINE TOTAL'
            WHEN GROUPING(f.flight_no) = 1 THEN 'OVERALL TOTAL'
            ELSE f.flight_no END                                                            AS flight_no,
       COUNT(*)                                                                             AS flights_scheduled
FROM   dbo.FLIGHT f
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
WHERE  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
GROUP  BY ROLLUP (al.airline_name, f.flight_no)
ORDER  BY GROUPING(al.airline_name), al.airline_name, GROUPING(f.flight_no), f.flight_no;
GO

/* S2-Q5  OWN QUERY - Load factor per flight and class (2025). Above 70 percent =
          add capacity; below 20 percent = promotion candidate. */
SELECT f.flight_no, CAST(f.departure_time AS DATE) AS journey_date, fc.class_code,
       ac.seat_capacity,
       ac.seat_capacity - fc.seats_available                      AS seats_sold,
       CAST(100.0 * (ac.seat_capacity - fc.seats_available) / ac.seat_capacity AS DECIMAL(5,2)) AS load_factor_pct
FROM   dbo.FLIGHT_CLASS_FARE fc
JOIN   dbo.FLIGHT f        ON f.flight_id = fc.flight_id
JOIN   dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = f.aircraft_code AND ac.class_code = fc.class_code
WHERE  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
  AND  ac.seat_capacity > fc.seats_available
ORDER  BY load_factor_pct DESC, f.departure_time;
GO

/* =====================================================================
   STUDENT 3
   ===================================================================== */

/* S3-Q1  Journey date, number of booked seats and class name for a given passenger
          (seats booked BY that passenger; lap infants take no seat).
          Ram Rai (NP1000001) booked seats for his family, so the count is > 1. */
DECLARE @passenger_id INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000001');

SELECT CAST(f.departure_time AS DATE) AS journey_date,
       tc.class_name,
       COUNT(*)                       AS booked_seats
FROM   dbo.BOOKING b
JOIN   dbo.RESERVATION r   ON r.booking_id = b.booking_id
JOIN   dbo.FLIGHT f        ON f.flight_id  = r.flight_id
JOIN   dbo.TRAVEL_CLASS tc ON tc.class_code = r.class_code
WHERE  b.booked_by = @passenger_id
  AND  r.status_code <> 'CN'
  AND  ISNULL(r.infant_seat_type, 'SEA') <> 'LAP'
GROUP  BY CAST(f.departure_time AS DATE), tc.class_name
ORDER  BY journey_date, tc.class_name;
GO

/* S3-Q2  Names of meals not requested by any passenger. */
SELECT m.meal_id, m.meal_name, m.meal_type
FROM   dbo.MEAL m
WHERE  NOT EXISTS (SELECT 1 FROM dbo.RESERVATION r WHERE r.meal_id = m.meal_id)
ORDER  BY m.meal_name;
GO

/* S3-Q3  Passengers booked through a specified airline on a given date for
          multi-city flights (booking date). */
DECLARE @airline_code CHAR(2) = 'SQ', @booking_date DATE = '2025-06-25';

SELECT DISTINCT p.passenger_id, p.first_name, p.last_name, p.passport_no, p.email,
       b.booking_id, b.trip_type, r.segment_no, f.flight_no, f.source_airport, f.dest_airport, f.departure_time
FROM   dbo.BOOKING b
JOIN   dbo.RESERVATION r ON r.booking_id = b.booking_id
JOIN   dbo.PASSENGER p   ON p.passenger_id = r.passenger_id
JOIN   dbo.FLIGHT f      ON f.flight_id = r.flight_id
JOIN   dbo.AIRCRAFT a    ON a.aircraft_code = f.aircraft_code
WHERE  b.trip_type = 'Multi-city'
  AND  b.booking_date >= @booking_date AND b.booking_date < DATEADD(DAY, 1, @booking_date)
  AND  a.airline_code = @airline_code
ORDER  BY b.booking_id, r.segment_no;
GO

/* S3-Q4  Unaccompanied passengers travelling in 2025 per airline: breakup per month
          + airline total + overall total (ROLLUP). */
SELECT CASE WHEN GROUPING(al.airline_name) = 1 THEN 'ALL AIRLINES' ELSE al.airline_name END AS airline_name,
       CASE WHEN GROUPING(m.ym) = 1 AND GROUPING(al.airline_name) = 0 THEN 'AIRLINE TOTAL'
            WHEN GROUPING(m.ym) = 1 THEN 'OVERALL TOTAL'
            ELSE m.ym END                                                                   AS travel_month,
       COUNT(*)                                                                             AS unaccompanied_passengers
FROM   dbo.RESERVATION r
JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
CROSS  APPLY (SELECT CONVERT(CHAR(7), f.departure_time, 126) AS ym) m
WHERE  r.unaccompanied_flag = 1
  AND  r.status_code <> 'CN'
  AND  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
GROUP  BY ROLLUP (al.airline_name, m.ym)
ORDER  BY GROUPING(al.airline_name), al.airline_name, GROUPING(m.ym), m.ym;
GO

/* S3-Q5  OWN QUERY - Credit liability report: every credit with used amount, balance,
          days to expiry and the holder's lifetime spend (CTE + view + window function).
          Needs 04b so at least one credit is still VALID. */
;WITH spend AS (
    SELECT b.booked_by AS passenger_id, SUM(r.fare_amount) AS lifetime_spend
    FROM   dbo.BOOKING b
    JOIN   dbo.RESERVATION r ON r.booking_id = b.booking_id AND r.status_code <> 'CN'
    GROUP  BY b.booked_by
)
SELECT p.passenger_id, p.first_name + ' ' + p.last_name AS passenger_name,
       cb.credit_id, cb.credit_amount, cb.used_amount, cb.balance,
       cb.expiry_date,
       DATEDIFF(DAY, CAST(GETDATE() AS DATE), cb.expiry_date)                AS days_to_expiry,
       CASE WHEN cb.is_valid = 1 THEN 'VALID' ELSE 'EXPIRED' END             AS credit_status,
       ISNULL(s.lifetime_spend, 0)                                          AS lifetime_spend,
       SUM(CASE WHEN cb.is_valid = 1 THEN cb.balance ELSE 0 END) OVER ()    AS total_open_liability
FROM   dbo.vw_credit_balance cb
JOIN   dbo.PASSENGER p ON p.passenger_id = cb.passenger_id
LEFT   JOIN spend s    ON s.passenger_id = cb.passenger_id
ORDER  BY cb.is_valid DESC, cb.expiry_date;
GO





/* =====================================================================
   FILE 4b : EXTRA TEST DATA FOR THE REPORT QUERIES  (run ONCE, after 04)
   A) Second airline (TG) on SIN > KTM in 2025  -> S1-Q3 compares 2 airlines
   B) One valid (not expired) credit             -> S3-Q5 shows a VALID credit
   ===================================================================== */
USE TSI_DB;
GO
SET NOCOUNT ON;

/* ---------- A) TG501  SIN > KTM  15 May 2025 ---------- */
IF NOT EXISTS (SELECT 1 FROM dbo.FLIGHT WHERE flight_no = 'TG501' AND departure_time = '2025-05-15 09:00')
BEGIN
    INSERT INTO dbo.FLIGHT (flight_no, airline_code, aircraft_code, source_airport, dest_airport,
                            departure_time, arrival_time, duration_min)
    VALUES ('TG501', 'TG', 'TG-001', 'SIN', 'KTM', '2025-05-15 09:00', '2025-05-15 12:15', 330);

    DECLARE @tg INT = (SELECT flight_id FROM dbo.FLIGHT
                       WHERE flight_no = 'TG501' AND departure_time = '2025-05-15 09:00');

    INSERT INTO dbo.FLIGHT_CLASS_FARE (flight_id, class_code, adult_fare, baggage_limit_kg)
    VALUES (@tg, 'B', 700, 30), (@tg, 'E', 420, 20);          -- seats_available set by trigger

    DECLARE @p3 INT  = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000003'); -- Anil
    DECLARE @p10 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'UK5000010');  -- John
    DECLARE @p11 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000011');  -- Kabita
    DECLARE @p8 INT  = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'SG3000008');  -- Lee
    DECLARE @bid INT, @rid INT;

    INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p10, '2025-05-01 10:00', 'One-way');
    SET @bid = SCOPE_IDENTITY();
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p10, @flight_id = @tg, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p3,  @flight_id = @tg, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p11, @flight_id = @tg, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
    EXEC dbo.sp_make_reservation @booking_id = @bid, @passenger_id = @p8,  @flight_id = @tg, @class_code = 'B', @segment_no = 1, @reservation_id = @rid OUTPUT;
END
GO

/* ---------- B) Valid credit: cancel Anil's Dec-2026 SQ401 ticket 15 days early ---------- */
DECLARE @r INT = (SELECT r.reservation_id
                  FROM   dbo.RESERVATION r
                  JOIN   dbo.PASSENGER p ON p.passenger_id = r.passenger_id
                  JOIN   dbo.FLIGHT    f ON f.flight_id    = r.flight_id
                  WHERE  p.passport_no = 'NP1000003' AND f.flight_no = 'SQ401'
                    AND  f.departure_time = '2026-12-20 09:00' AND r.status_code <> 'CN');
IF @r IS NOT NULL
    EXEC dbo.sp_cancel_reservation @reservation_id = @r, @cancel_datetime = '2026-12-05 10:00';
GO

-- quick check
SELECT 'TG501 reservations' AS what, COUNT(*) AS n
FROM dbo.RESERVATION r JOIN dbo.FLIGHT f ON f.flight_id = r.flight_id WHERE f.flight_no = 'TG501'
UNION ALL
SELECT 'valid credits', COUNT(*) FROM dbo.vw_credit_balance WHERE is_valid = 1;
GO