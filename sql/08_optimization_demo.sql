/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 8 : OPTIMIZATION DEMO - Member 1, Member 2, Member 3 (run on a COPY)
   Volume data + BEFORE / AFTER index tests.
   ===================================================================== */
USE TSI_DB;
GO
/* =====================================================================
   OPTIMIZATION DEMONSTRATION
   1. BACKUP the database first - the volume script adds ~20,000 flights.
        BACKUP DATABASE TSI_DB TO DISK = 'C:\Temp\TSI_DB_before_volume.bak';
   2. Run PART 1 (volume data) once.
   3. For each member run PART 2: BEFORE (index dropped) then AFTER (index created)
      with 'Include Actual Execution Plan' ON (Ctrl+M) and read the Messages tab.
      Record: logical reads, CPU time, elapsed time, and the plan operator
      (Table/Clustered Index Scan  ->  Index Seek).
   4. RESTORE the backup afterwards so the presentation data is clean.
   ===================================================================== */

/* ---------------- PART 1 : volume data (20,000 flights / passengers / reservations) ---------------- */
DECLARE @max_flight INT = (SELECT MAX(flight_id) FROM dbo.FLIGHT);

;WITH n AS (SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
            FROM sys.all_objects a CROSS JOIN sys.all_objects b)
INSERT INTO dbo.PASSENGER (first_name, last_name, dob, passport_no, email)
SELECT 'Bulk', CONCAT('P', i), DATEADD(DAY, -(9000 + i % 15000), '2026-01-01'),
       CONCAT('BK', RIGHT(CONCAT('0000000', i), 7)), NULL
FROM n;

;WITH n AS (SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
            FROM sys.all_objects a CROSS JOIN sys.all_objects b),
t AS (SELECT flight_no, aircraft_code, source_airport, dest_airport, duration_min,
             ROW_NUMBER() OVER (ORDER BY flight_id) - 1 AS rn
      FROM dbo.FLIGHT WHERE departure_time < '2026-01-01'),
cnt AS (SELECT COUNT(*) AS c FROM t)
INSERT INTO dbo.FLIGHT (flight_no, aircraft_code, source_airport, dest_airport, departure_time, arrival_time, duration_min)
SELECT t.flight_no, t.aircraft_code, t.source_airport, t.dest_airport,
       DATEADD(MINUTE, n.i * 30, '2025-01-01'),
       DATEADD(MINUTE, n.i * 30 + t.duration_min, '2025-01-01'), t.duration_min
FROM   n CROSS JOIN cnt JOIN t ON t.rn = n.i % cnt.c;

INSERT INTO dbo.FLIGHT_CLASS_FARE (flight_id, class_code, adult_fare)
SELECT flight_id, 'E', 300 FROM dbo.FLIGHT WHERE flight_id > @max_flight;      -- every aircraft offers Economy

INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type)
SELECT passenger_id, '2024-12-01', 'One-way' FROM dbo.PASSENGER WHERE first_name = 'Bulk';

DISABLE TRIGGER ALL ON dbo.RESERVATION;                                         -- bulk load, then re-sync
;WITH b AS (SELECT booking_id, booked_by, ROW_NUMBER() OVER (ORDER BY booking_id) AS rn
            FROM dbo.BOOKING WHERE booking_date = '2024-12-01'),
f AS (SELECT flight_id, ROW_NUMBER() OVER (ORDER BY flight_id) AS rn
      FROM dbo.FLIGHT WHERE flight_id > @max_flight)
INSERT INTO dbo.RESERVATION (booking_id, passenger_id, flight_id, class_code, meal_id, age_cat_id,
                             status_code, segment_no, fare_amount, unaccompanied_flag)
SELECT b.booking_id, b.booked_by, f.flight_id, 'E', NULL, 3,
       CASE WHEN b.rn % 10 = 0 THEN 'CN' ELSE 'CF' END, 1, 300,
       CASE WHEN b.rn % 50 = 0 THEN 1 ELSE 0 END
FROM   b JOIN f ON f.rn = b.rn;
ENABLE TRIGGER ALL ON dbo.RESERVATION;

UPDATE fc SET seats_available = ac.seat_capacity -
       (SELECT COUNT(*) FROM dbo.RESERVATION r
        WHERE r.flight_id = fc.flight_id AND r.class_code = fc.class_code
          AND r.status_code <> 'CN' AND ISNULL(r.infant_seat_type, 'SEA') <> 'LAP')
FROM dbo.FLIGHT_CLASS_FARE fc
JOIN dbo.FLIGHT f ON f.flight_id = fc.flight_id
JOIN dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = f.aircraft_code AND ac.class_code = fc.class_code
WHERE fc.flight_id > @max_flight;

UPDATE b SET total_amount = ISNULL((SELECT SUM(r.fare_amount) FROM dbo.RESERVATION r
                                    WHERE r.booking_id = b.booking_id AND r.status_code <> 'CN'), 0)
FROM dbo.BOOKING b WHERE b.booking_date = '2024-12-01';
GO

/* ---------------- PART 2 : BEFORE / AFTER per member ---------------- */
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

/* ======================== MEMBER 1 : IX_RES_flight_class_status ======================== */
-- BEFORE: index removed
DROP INDEX IF EXISTS IX_RES_flight_class_status ON dbo.RESERVATION;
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

-- AFTER: index created
CREATE NONCLUSTERED INDEX IX_RES_flight_class_status
    ON dbo.RESERVATION (flight_id, class_code, status_code)
    INCLUDE (fare_amount, age_cat_id, passenger_id, booking_id);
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


/* ======================== MEMBER 2 : IX_FLIGHT_dest_duration ======================== */
/* Member 2 (Nabina77) - Optimization strategy
   Purpose : speed up S2-Q1 (flights to a city code, shortest duration first).
   Index   : IX_FLIGHT_dest_duration on FLIGHT (dest_airport, duration_min).
   Why     : dest_airport is the filter and duration_min is the sort order, so SQL
             Server can seek to the destination instead of scanning all of FLIGHT.
   Test    : run BEFORE (index dropped) then AFTER (index created) on a copy of the DB.
   Results : BEFORE logical reads = ____ , AFTER logical reads = ____  (fill after testing)
*/
-- BEFORE: index removed
DROP INDEX IF EXISTS IX_FLIGHT_dest_duration ON dbo.FLIGHT;
GO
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

-- AFTER: index created
CREATE NONCLUSTERED INDEX IX_FLIGHT_dest_duration
    ON dbo.FLIGHT (dest_airport, duration_min)
    INCLUDE (flight_no, source_airport, departure_time, arrival_time, aircraft_code);
GO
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


/* ======================== MEMBER 3 : IX_RES_unaccompanied ======================== */
-- BEFORE: index removed
DROP INDEX IF EXISTS IX_RES_unaccompanied ON dbo.RESERVATION;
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

/* S3-Q2  Names of meals not requested by any passenger. */
SELECT m.meal_id, m.meal_name, m.meal_type
FROM   dbo.MEAL m
WHERE  NOT EXISTS (SELECT 1 FROM dbo.RESERVATION r WHERE r.meal_id = m.meal_id)
ORDER  BY m.meal_name;
GO

-- AFTER: index created
CREATE NONCLUSTERED INDEX IX_RES_unaccompanied
    ON dbo.RESERVATION (flight_id, passenger_id)
    INCLUDE (booking_id, status_code)
    WHERE unaccompanied_flag = 1;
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

/* S3-Q2  Names of meals not requested by any passenger. */
SELECT m.meal_id, m.meal_name, m.meal_type
FROM   dbo.MEAL m
WHERE  NOT EXISTS (SELECT 1 FROM dbo.RESERVATION r WHERE r.meal_id = m.meal_id)
ORDER  BY m.meal_name;
GO


SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
