/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 5 : REQUIRED QUERIES (Student 1, Student 2, Student 3 - 5 queries each)
   Run after 04. Change the DECLAREd parameters to demonstrate different inputs.
   ===================================================================== */
USE TSI_DB;
GO

/* =====================================================================
   INDIVIDUAL COMPONENT - STUDENT 1 QUERIES (5 queries)
   OWNER: Member 1  -  [Full name, TP number]
   ===================================================================== */

/* S1-Q1  Aircraft code, class code and expected revenue per class, with the total
          expected revenue of each aircraft (and a grand total) for a given airline in a
          single journey (all flights of the airline departing on the given date).
          Expected revenue = seat capacity of the class x adult fare (full-flight value). */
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

/* S1-Q3  Airline most frequently travelled by passengers for a given source and
          destination in a date range (ties are kept). */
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

/* S1-Q4  For each age category: number of infants, children, adults and seniors
          travelling in 2025 on the flights of a specified airline (optionally one
          flight number). Detailed breakup + summary per flight + overall summary. */
DECLARE @airline_code CHAR(2) = 'SQ', @flight_no VARCHAR(10) = NULL;     -- NULL = all flights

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
          share of the airline's revenue (CTE + window functions). Helps management
          decide which routes to add capacity on. */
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
   INDIVIDUAL COMPONENT - STUDENT 2 QUERIES (5 queries)
   OWNER: Member 2  -  [Full name, TP number]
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

/* S2-Q4  Total number of flights scheduled in 2025 for each airline:
          detailed breakup per flight number + airline summary + overall summary. */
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

/* S2-Q5  OWN QUERY - Load factor per flight and class (uses the maintained
          seats_available column). Flights above 70 percent full signal where to add
          capacity; flights below 20 percent are candidates for promotion. */
SELECT f.flight_no, CAST(f.departure_time AS DATE) AS journey_date, fc.class_code,
       ac.seat_capacity,
       ac.seat_capacity - fc.seats_available                      AS seats_sold,
       CAST(100.0 * (ac.seat_capacity - fc.seats_available) / ac.seat_capacity AS DECIMAL(5,2)) AS load_factor_pct
FROM   dbo.FLIGHT_CLASS_FARE fc
JOIN   dbo.FLIGHT f        ON f.flight_id = fc.flight_id
JOIN   dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = f.aircraft_code AND ac.class_code = fc.class_code
WHERE  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
  AND  ac.seat_capacity > fc.seats_available                      -- at least one seat sold
ORDER  BY load_factor_pct DESC, f.departure_time;
GO

/* =====================================================================
   INDIVIDUAL COMPONENT - STUDENT 3 QUERIES (5 queries)
   OWNER: Member 3  -  [Full name, TP number]
   ===================================================================== */

/* S3-Q1  Journey date, number of booked seats and class name for a given passenger
          (bookings made by that passenger; infants in lap do not take a seat). */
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

/* S3-Q3  Details of passengers booked through a specified airline on a given date
          for multi-city flights (booking date). */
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

/* S3-Q4  Unaccompanied passengers travelling in 2025 for each airline:
          detailed breakup per month + airline summary + overall summary. */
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

/* S3-Q5  OWN QUERY - Credit liability report: every credit account with its used
          amount, remaining balance, days to expiry and the holder's lifetime spend.
          Finance uses it to forecast liabilities and to remind customers before
          their credit expires (CTE + view + window function). */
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




/*s1*/


DECLARE @airline_code CHAR(2) = 'SQ', @journey_date DATE = '2025-03-10';

SELECT CASE WHEN GROUPING(f.aircraft_code) = 1 THEN 'ALL AIRCRAFT' ELSE f.aircraft_code END AS aircraft_code,
       CASE WHEN GROUPING(fc.class_code) = 1 AND GROUPING(f.aircraft_code) = 0 THEN 'AIRCRAFT TOTAL'
            WHEN GROUPING(fc.class_code) = 1 THEN 'GRAND TOTAL'
            ELSE fc.class_code END AS class_code,
       SUM(ac.seat_capacity * fc.adult_fare) AS expected_revenue
FROM   dbo.FLIGHT f
JOIN   dbo.AIRCRAFT a            ON a.aircraft_code  = f.aircraft_code
JOIN   dbo.AIRCRAFT_CLASS ac     ON ac.aircraft_code = f.aircraft_code
JOIN   dbo.FLIGHT_CLASS_FARE fc  ON fc.flight_id = f.flight_id AND fc.class_code = ac.class_code
WHERE  a.airline_code = @airline_code
  AND  f.departure_time >= @journey_date
  AND  f.departure_time <  DATEADD(DAY, 1, @journey_date)
GROUP  BY ROLLUP (f.aircraft_code, fc.class_code)
ORDER  BY GROUPING(f.aircraft_code), f.aircraft_code, GROUPING(fc.class_code), fc.class_code;





SELECT p.passenger_id,
       p.first_name + ' ' + p.last_name AS passenger_name,
       r.reservation_id, f.flight_no, f.departure_time,
       rs.description AS reservation_status
FROM   dbo.RESERVATION r
JOIN   dbo.PASSENGER p           ON p.passenger_id = r.passenger_id
JOIN   dbo.RESERVATION_STATUS rs ON rs.status_code = r.status_code
JOIN   dbo.FLIGHT f              ON f.flight_id    = r.flight_id
JOIN   dbo.AIRCRAFT a            ON a.aircraft_code = f.aircraft_code
WHERE  a.airline_code = @airline_code
ORDER  BY p.passenger_id, f.departure_time;

DECLARE @src CHAR(3) = 'SIN', @dst CHAR(3) = 'KTM',
        @from DATE = '2025-01-01', @to DATE = '2025-12-31';

SELECT TOP 1 WITH TIES al.airline_name, COUNT(*) AS trips
FROM   dbo.RESERVATION r
JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
WHERE  f.source_airport = @src AND f.dest_airport = @dst
  AND  f.departure_time >= @from AND f.departure_time < DATEADD(DAY, 1, @to)
  AND  r.status_code <> 'CN'
GROUP  BY al.airline_name
ORDER  BY trips DESC;


DECLARE @airline_code CHAR(2) = 'SQ', @flight_no VARCHAR(10) = NULL;  -- NULL = all flights

SELECT CASE WHEN GROUPING(f.flight_no) = 1 THEN 'ALL FLIGHTS' ELSE f.flight_no END AS flight_no,
       CASE WHEN GROUPING(g.category_name) = 1 AND GROUPING(f.flight_no) = 0 THEN 'FLIGHT TOTAL'
            WHEN GROUPING(g.category_name) = 1 THEN 'OVERALL TOTAL'
            ELSE g.category_name END AS age_category,
       COUNT(r.reservation_id) AS passengers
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



;WITH route_revenue AS (
    SELECT al.airline_code, al.airline_name, f.source_airport, f.dest_airport,
           COUNT(*) AS tickets_sold, SUM(r.fare_amount) AS revenue
    FROM   dbo.RESERVATION r
    JOIN   dbo.FLIGHT f   ON f.flight_id = r.flight_id
    JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
    JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
    WHERE  r.status_code <> 'CN'
      AND  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
    GROUP  BY al.airline_code, al.airline_name, f.source_airport, f.dest_airport
)
SELECT airline_name,
       source_airport + ' > ' + dest_airport AS route,
       tickets_sold, revenue,
       RANK() OVER (PARTITION BY airline_code ORDER BY revenue DESC) AS rank_in_airline,
       CAST(100.0 * revenue / SUM(revenue) OVER (PARTITION BY airline_code) AS DECIMAL(5,2)) AS pct_of_airline_revenue
FROM   route_revenue
ORDER  BY airline_name, rank_in_airline;


/*s2*/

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



SELECT m.meal_id, m.meal_name, COUNT(DISTINCT fm.flight_id) AS flights_offered_on
FROM   dbo.MEAL m
JOIN   dbo.FLIGHT_MEAL fm ON fm.meal_id = m.meal_id
WHERE  m.meal_type = 'Non-Veg'
GROUP  BY m.meal_id, m.meal_name
ORDER  BY m.meal_name;


SELECT DISTINCT co.country_name
FROM   dbo.FLIGHT f
JOIN   dbo.AIRPORT ap ON ap.airport_code = f.dest_airport
JOIN   dbo.CITY    c  ON c.city_id = ap.city_id
JOIN   dbo.COUNTRY co ON co.country_id = c.country_id
ORDER  BY co.country_name;


SELECT CASE WHEN GROUPING(al.airline_name) = 1 THEN 'ALL AIRLINES' ELSE al.airline_name END AS airline_name,
       CASE WHEN GROUPING(f.flight_no) = 1 AND GROUPING(al.airline_name) = 0 THEN 'AIRLINE TOTAL'
            WHEN GROUPING(f.flight_no) = 1 THEN 'OVERALL TOTAL'
            ELSE f.flight_no END AS flight_no,
       COUNT(*) AS flights_scheduled
FROM   dbo.FLIGHT f
JOIN   dbo.AIRCRAFT a ON a.aircraft_code = f.aircraft_code
JOIN   dbo.AIRLINE al ON al.airline_code = a.airline_code
WHERE  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
GROUP  BY ROLLUP (al.airline_name, f.flight_no)
ORDER  BY GROUPING(al.airline_name), al.airline_name, GROUPING(f.flight_no), f.flight_no;


SELECT f.flight_no, CAST(f.departure_time AS DATE) AS journey_date, fc.class_code,
       ac.seat_capacity,
       ac.seat_capacity - fc.seats_available AS seats_sold,
       CAST(100.0 * (ac.seat_capacity - fc.seats_available) / ac.seat_capacity AS DECIMAL(5,2)) AS load_factor_pct
FROM   dbo.FLIGHT_CLASS_FARE fc
JOIN   dbo.FLIGHT f        ON f.flight_id = fc.flight_id
JOIN   dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = f.aircraft_code AND ac.class_code = fc.class_code
WHERE  f.departure_time >= '2025-01-01' AND f.departure_time < '2026-01-01'
  AND  ac.seat_capacity > fc.seats_available
ORDER  BY load_factor_pct DESC, f.departure_time;

/*s3*/

DECLARE @passenger_id INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000001');

SELECT CAST(f.departure_time AS DATE) AS journey_date,
       tc.class_name,
       COUNT(*) AS booked_seats
FROM   dbo.BOOKING b
JOIN   dbo.RESERVATION r   ON r.booking_id = b.booking_id
JOIN   dbo.FLIGHT f        ON f.flight_id  = r.flight_id
JOIN   dbo.TRAVEL_CLASS tc ON tc.class_code = r.class_code
WHERE  b.booked_by = @passenger_id
  AND  r.status_code <> 'CN'
  AND  ISNULL(r.infant_seat_type, 'SEA') <> 'LAP'
GROUP  BY CAST(f.departure_time AS DATE), tc.class_name
ORDER  BY journey_date, tc.class_name;


SELECT m.meal_id, m.meal_name, m.meal_type
FROM   dbo.MEAL m
WHERE  NOT EXISTS (SELECT 1 FROM dbo.RESERVATION r WHERE r.meal_id = m.meal_id)
ORDER  BY m.meal_name;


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


SELECT CASE WHEN GROUPING(al.airline_name) = 1 THEN 'ALL AIRLINES' ELSE al.airline_name END AS airline_name,
       CASE WHEN GROUPING(m.ym) = 1 AND GROUPING(al.airline_name) = 0 THEN 'AIRLINE TOTAL'
            WHEN GROUPING(m.ym) = 1 THEN 'OVERALL TOTAL'
            ELSE m.ym END AS travel_month,
       COUNT(*) AS unaccompanied_passengers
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