/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 4 : TEST DATA (illustrative - airline names and fares are sample values)
   Run after 03. Every reservation is created through sp_make_reservation so all rules fire.
   ===================================================================== */


USE TSI_DB;
GO
SET NOCOUNT ON;

INSERT INTO dbo.COUNTRY (country_name) VALUES
('Singapore'),
('Nepal'),
('India'),
('Malaysia'),
('Thailand');

INSERT INTO dbo.CITY (city_code, city_name, country_id) VALUES
('SIN', 'Singapore', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'Singapore')),
('KTM', 'Kathmandu', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'Nepal')),
('PKR', 'Pokhara', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'Nepal')),
('DEL', 'Delhi', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'India')),
('KUL', 'Kuala Lumpur', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'Malaysia')),
('BKK', 'Bangkok', (SELECT country_id FROM dbo.COUNTRY WHERE country_name = 'Thailand'));

INSERT INTO dbo.AIRPORT (airport_code, airport_name, city_id) VALUES
('SIN', 'Singapore Changi Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'SIN')),
('KTM', 'Tribhuvan International Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'KTM')),
('PKR', 'Pokhara International Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'PKR')),
('DEL', 'Indira Gandhi International Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'DEL')),
('KUL', 'Kuala Lumpur International Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'KUL')),
('BKK', 'Suvarnabhumi Airport', (SELECT city_id FROM dbo.CITY WHERE city_code = 'BKK'));

INSERT INTO dbo.AIRLINE (airline_code, airline_name, max_pax_per_booking, unaccompanied_service, wheelchair_service, infant_lap_percent, unaccompanied_fee, extra_baggage_rate) VALUES
('SQ', 'Singapore Airlines', 10, 1, 1, 10, 100, 12),
('MH', 'Malaysia Airlines', 9, 1, 1, 12.5, 80, 10),
('TG', 'Thai Airways', NULL, 0, 1, 15, 0, 9),
('AI', 'Air India', NULL, 1, 1, 10, 60, 8),
('RA', 'Nepal Airlines', NULL, 0, 0, 10, 0, 5);

INSERT INTO dbo.AIRCRAFT (aircraft_code, airline_code, model) VALUES
('SQ-001', 'SQ', 'Airbus A350-900'),
('SQ-002', 'SQ', 'Boeing 787-10'),
('MH-001', 'MH', 'Airbus A330-300'),
('TG-001', 'TG', 'Boeing 777-300'),
('AI-001', 'AI', 'Airbus A320neo'),
('RA-001', 'RA', 'Airbus A320');

INSERT INTO dbo.AIRCRAFT_CLASS (aircraft_code, class_code, seat_capacity) VALUES
('SQ-001', 'F', 4),
('SQ-001', 'B', 30),
('SQ-001', 'E', 200),
('SQ-002', 'B', 36),
('SQ-002', 'E', 300),
('MH-001', 'B', 28),
('MH-001', 'E', 250),
('TG-001', 'B', 30),
('TG-001', 'E', 280),
('AI-001', 'B', 12),
('AI-001', 'E', 150),
('RA-001', 'E', 150);

INSERT INTO dbo.MEAL (meal_name, meal_type, child_meal) VALUES
('Veg Sandwich', 'Veg', 0),
('Chicken Rice', 'Non-Veg', 0),
('Vegetable Biryani', 'Veg', 0),
('Grilled Fish', 'Non-Veg', 0),
('Lamb Curry', 'Non-Veg', 0),
('Kids Pasta', 'Veg', 1),
('Kids Chicken Nuggets', 'Non-Veg', 1),
('Fruit Platter', 'Veg', 0),
('Paneer Wrap', 'Veg', 0);

INSERT INTO dbo.FLIGHT (flight_no, airline_code, aircraft_code, source_airport, dest_airport, departure_time, arrival_time, duration_min) VALUES
('SQ401', 'SQ', 'SQ-001', 'SIN', 'KTM', '2025-03-10 09:00', '2025-03-10 12:15', 330),
('SQ402', 'SQ', 'SQ-001', 'KTM', 'SIN', '2025-03-17 12:00', '2025-03-17 19:45', 330),
('SQ405', 'SQ', 'SQ-002', 'SIN', 'DEL', '2025-04-05 08:30', '2025-04-05 11:30', 330),
('AI215', 'AI', 'AI-001', 'DEL', 'KTM', '2025-04-06 14:00', '2025-04-06 15:55', 100),
('MH101', 'MH', 'MH-001', 'KUL', 'KTM', '2025-05-12 10:15', '2025-05-12 12:45', 285),
('MH102', 'MH', 'MH-001', 'KTM', 'KUL', '2025-05-20 07:00', '2025-05-20 14:00', 285),
('TG319', 'TG', 'TG-001', 'BKK', 'KTM', '2025-06-02 11:30', '2025-06-02 13:35', 200),
('TG320', 'TG', 'TG-001', 'KTM', 'BKK', '2025-06-09 15:00', '2025-06-09 19:35', 200),
('SQ411', 'SQ', 'SQ-001', 'SIN', 'BKK', '2025-07-14 07:45', '2025-07-14 09:15', 150),
('MH103', 'MH', 'MH-001', 'SIN', 'KUL', '2025-08-01 18:00', '2025-08-01 19:00', 60),
('RA101', 'RA', 'RA-001', 'KTM', 'PKR', '2025-09-03 08:00', '2025-09-03 08:25', 25),
('RA102', 'RA', 'RA-001', 'PKR', 'KTM', '2025-09-03 17:00', '2025-09-03 17:25', 25),
('SQ403', 'SQ', 'SQ-001', 'SIN', 'KTM', '2025-10-20 09:00', '2025-10-20 12:15', 330),
('AI216', 'AI', 'AI-001', 'KTM', 'DEL', '2025-11-15 13:00', '2025-11-15 14:30', 105),
('TG321', 'TG', 'TG-001', 'BKK', 'SIN', '2025-12-05 10:00', '2025-12-05 13:30', 150),
('SQ401', 'SQ', 'SQ-001', 'SIN', 'KTM', '2026-12-20 09:00', '2026-12-20 12:15', 330),
('SQ402', 'SQ', 'SQ-001', 'KTM', 'SIN', '2027-01-10 12:00', '2027-01-10 19:45', 330),
('SQ415', 'SQ', 'SQ-002', 'SIN', 'KTM', '2026-12-22 21:00', '2026-12-23 00:15', 330),
('MH105', 'MH', 'MH-001', 'SIN', 'KUL', '2027-02-01 09:00', '2027-02-01 10:00', 60),
('AI217', 'AI', 'AI-001', 'KTM', 'DEL', '2026-12-12 09:00', '2026-12-12 10:30', 105),
('SQ401', 'SQ', 'SQ-001', 'SIN', 'KTM', '2028-01-05 09:00', '2028-01-05 12:15', 330);

-- flight ids
DECLARE @f1 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2025-03-10 09:00');
DECLARE @f2 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ402' AND departure_time = '2025-03-17 12:00');
DECLARE @f3 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ405' AND departure_time = '2025-04-05 08:30');
DECLARE @f4 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'AI215' AND departure_time = '2025-04-06 14:00');
DECLARE @f5 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH101' AND departure_time = '2025-05-12 10:15');
DECLARE @f6 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH102' AND departure_time = '2025-05-20 07:00');
DECLARE @f7 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'TG319' AND departure_time = '2025-06-02 11:30');
DECLARE @f8 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'TG320' AND departure_time = '2025-06-09 15:00');
DECLARE @f9 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ411' AND departure_time = '2025-07-14 07:45');
DECLARE @f10 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH103' AND departure_time = '2025-08-01 18:00');
DECLARE @f11 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'RA101' AND departure_time = '2025-09-03 08:00');
DECLARE @f12 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'RA102' AND departure_time = '2025-09-03 17:00');
DECLARE @f13 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ403' AND departure_time = '2025-10-20 09:00');
DECLARE @f14 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'AI216' AND departure_time = '2025-11-15 13:00');
DECLARE @f15 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'TG321' AND departure_time = '2025-12-05 10:00');
DECLARE @f16 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2026-12-20 09:00');
DECLARE @f17 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ402' AND departure_time = '2027-01-10 12:00');
DECLARE @f18 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ415' AND departure_time = '2026-12-22 21:00');
DECLARE @f19 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'MH105' AND departure_time = '2027-02-01 09:00');
DECLARE @f20 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'AI217' AND departure_time = '2026-12-12 09:00');
DECLARE @f21 INT = (SELECT flight_id FROM dbo.FLIGHT WHERE flight_no = 'SQ401' AND departure_time = '2028-01-05 09:00');

-- fares (seats_available is initialised by trigger trg_fcf_init_seats)
INSERT INTO dbo.FLIGHT_CLASS_FARE (flight_id, class_code, adult_fare, baggage_limit_kg) VALUES
(@f1, 'F', 1800, 40),
(@f1, 'B', 1125.0, 30),
(@f1, 'E', 450, 20),
(@f2, 'F', 1840, 40),
(@f2, 'B', 1150.0, 30),
(@f2, 'E', 460, 20),
(@f3, 'B', 1000.0, 30),
(@f3, 'E', 400, 20),
(@f4, 'B', 375.0, 30),
(@f4, 'E', 150, 20),
(@f5, 'B', 950.0, 30),
(@f5, 'E', 380, 20),
(@f6, 'B', 975.0, 30),
(@f6, 'E', 390, 20),
(@f7, 'B', 650.0, 30),
(@f7, 'E', 260, 20),
(@f8, 'B', 675.0, 30),
(@f8, 'E', 270, 20),
(@f9, 'F', 720, 40),
(@f9, 'B', 450.0, 30),
(@f9, 'E', 180, 20),
(@f10, 'B', 225.0, 30),
(@f10, 'E', 90, 20),
(@f11, 'E', 40, 20),
(@f12, 'E', 40, 20),
(@f13, 'F', 1800, 40),
(@f13, 'B', 1125.0, 30),
(@f13, 'E', 450, 20),
(@f14, 'B', 400.0, 30),
(@f14, 'E', 160, 20),
(@f15, 'B', 462.5, 30),
(@f15, 'E', 185, 20),
(@f16, 'F', 1800, 40),
(@f16, 'B', 1125.0, 30),
(@f16, 'E', 450, 20),
(@f17, 'F', 1840, 40),
(@f17, 'B', 1150.0, 30),
(@f17, 'E', 460, 20),
(@f18, 'B', 1125.0, 30),
(@f18, 'E', 450, 20),
(@f19, 'B', 225.0, 30),
(@f19, 'E', 90, 20),
(@f20, 'B', 400.0, 30),
(@f20, 'E', 160, 20),
(@f21, 'F', 1800, 40),
(@f21, 'B', 1125.0, 30),
(@f21, 'E', 450, 20);

-- meal ids
DECLARE @m1 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Veg Sandwich');
DECLARE @m2 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Chicken Rice');
DECLARE @m3 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Vegetable Biryani');
DECLARE @m4 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Grilled Fish');
DECLARE @m5 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Lamb Curry');
DECLARE @m6 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Kids Pasta');
DECLARE @m7 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Kids Chicken Nuggets');
DECLARE @m8 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Fruit Platter');
DECLARE @m9 INT = (SELECT meal_id FROM dbo.MEAL WHERE meal_name = 'Paneer Wrap');

INSERT INTO dbo.FLIGHT_MEAL (flight_id, meal_id) VALUES
(@f1, @m2),
(@f1, @m3),
(@f1, @m4),
(@f1, @m6),
(@f1, @m7),
(@f1, @m9),
(@f1, @m5),
(@f2, @m2),
(@f2, @m3),
(@f2, @m4),
(@f2, @m6),
(@f2, @m7),
(@f2, @m9),
(@f2, @m5),
(@f3, @m2),
(@f3, @m3),
(@f3, @m4),
(@f3, @m6),
(@f3, @m7),
(@f3, @m9),
(@f3, @m5),
(@f4, @m1),
(@f4, @m8),
(@f5, @m2),
(@f5, @m3),
(@f5, @m4),
(@f5, @m6),
(@f5, @m7),
(@f5, @m9),
(@f6, @m2),
(@f6, @m3),
(@f6, @m4),
(@f6, @m6),
(@f6, @m7),
(@f6, @m9),
(@f7, @m2),
(@f7, @m3),
(@f7, @m4),
(@f7, @m6),
(@f7, @m7),
(@f7, @m9),
(@f8, @m2),
(@f8, @m3),
(@f8, @m4),
(@f8, @m6),
(@f8, @m7),
(@f8, @m9),
(@f9, @m2),
(@f9, @m3),
(@f9, @m4),
(@f9, @m6),
(@f9, @m7),
(@f9, @m9),
(@f10, @m1),
(@f10, @m8),
(@f11, @m1),
(@f11, @m8),
(@f12, @m1),
(@f12, @m8),
(@f13, @m2),
(@f13, @m3),
(@f13, @m4),
(@f13, @m6),
(@f13, @m7),
(@f13, @m9),
(@f13, @m5),
(@f14, @m1),
(@f14, @m8),
(@f15, @m2),
(@f15, @m3),
(@f15, @m4),
(@f15, @m6),
(@f15, @m7),
(@f15, @m9),
(@f16, @m2),
(@f16, @m3),
(@f16, @m4),
(@f16, @m6),
(@f16, @m7),
(@f16, @m9),
(@f16, @m5),
(@f17, @m2),
(@f17, @m3),
(@f17, @m4),
(@f17, @m6),
(@f17, @m7),
(@f17, @m9),
(@f17, @m5),
(@f18, @m2),
(@f18, @m3),
(@f18, @m4),
(@f18, @m6),
(@f18, @m7),
(@f18, @m9),
(@f18, @m5),
(@f19, @m1),
(@f19, @m8),
(@f20, @m1),
(@f20, @m8),
(@f21, @m2),
(@f21, @m3),
(@f21, @m4),
(@f21, @m6),
(@f21, @m7),
(@f21, @m9),
(@f21, @m5);

INSERT INTO dbo.PASSENGER (first_name, last_name, dob, passport_no, email) VALUES
('Ram', 'Rai', '1985-03-12', 'NP1000001', 'ram.rai@example.com'),
('Sita', 'Rai', '2018-05-05', 'NP1000002', NULL),
('Anil', 'Thapa', '1992-07-21', 'NP1000003', 'anil.thapa@example.com'),
('Maya', 'Gurung', '1958-11-02', 'NP1000004', NULL),
('Aarav', 'Rai', '2024-06-10', 'NP1000005', NULL),
('Priya', 'Sharma', '2012-09-15', 'IN2000006', NULL),
('Rohan', 'Karki', '2010-02-10', 'NP1000007', NULL),
('Lee', 'Wei Jie', '1979-01-30', 'SG3000008', 'lee.wj@example.com'),
('Siti', 'Aminah', '2016-08-08', 'MY4000009', NULL),
('John', 'Smith', '1969-09-09', 'UK5000010', 'john.smith@example.com'),
('Kabita', 'Shrestha', '1999-04-18', 'NP1000011', 'kabita.s@example.com'),
('Arun', 'Basnet', '1950-12-01', 'NP1000012', NULL);

-- passenger ids
DECLARE @p1 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000001');
DECLARE @p2 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000002');
DECLARE @p3 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000003');
DECLARE @p4 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000004');
DECLARE @p5 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000005');
DECLARE @p6 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'IN2000006');
DECLARE @p7 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000007');
DECLARE @p8 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'SG3000008');
DECLARE @p9 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'MY4000009');
DECLARE @p10 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'UK5000010');
DECLARE @p11 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000011');
DECLARE @p12 INT = (SELECT passenger_id FROM dbo.PASSENGER WHERE passport_no = 'NP1000012');

-- bookings and reservations (adult is always inserted before the child on the same flight)
DECLARE @rid INT;

-- B1: Round-trip, booked by P1
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2025-02-20 10:00', 'Round-trip');
DECLARE @b_b1 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p1, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '12A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p2, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @meal_id = @m6, @seat_no = '12B', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p5, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @infant_seat_type = 'LAP', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p1, @flight_id = @f2, @class_code = 'E', @segment_no = 2, @meal_id = @m3, @seat_no = '14A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p2, @flight_id = @f2, @class_code = 'E', @segment_no = 2, @meal_id = @m6, @seat_no = '14B', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b1, @passenger_id = @p5, @flight_id = @f2, @class_code = 'E', @segment_no = 2, @infant_seat_type = 'LAP', @reservation_id = @rid OUTPUT;

-- B2: One-way, booked by P3
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2025-03-01 11:30', 'One-way');
DECLARE @b_b2 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b2, @passenger_id = @p3, @flight_id = @f3, @class_code = 'B', @segment_no = 1, @meal_id = @m3, @seat_no = '3A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b2, @passenger_id = @p4, @flight_id = @f3, @class_code = 'B', @segment_no = 1, @meal_id = @m2, @seat_no = '3B', @wheelchair_flag = 1, @reservation_id = @rid OUTPUT;

-- B3: Multi-city, booked by P8
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p8, '2025-04-01 09:15', 'Multi-city');
DECLARE @b_b3 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b3, @passenger_id = @p8, @flight_id = @f3, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '22C', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b3, @passenger_id = @p8, @flight_id = @f4, @class_code = 'E', @segment_no = 2, @reservation_id = @rid OUTPUT;

-- B4: Round-trip, booked by P10
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p10, '2025-04-25 16:40', 'Round-trip');
DECLARE @b_b4 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b4, @passenger_id = @p9, @flight_id = @f5, @class_code = 'E', @segment_no = 1, @meal_id = @m7, @seat_no = '20C', @unaccompanied_flag = 1, @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b4, @passenger_id = @p9, @flight_id = @f6, @class_code = 'E', @segment_no = 2, @meal_id = @m6, @seat_no = '20D', @unaccompanied_flag = 1, @reservation_id = @rid OUTPUT;

-- B5: One-way, booked by P11
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p11, '2025-05-20 13:05', 'One-way');
DECLARE @b_b5 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b5, @passenger_id = @p7, @flight_id = @f7, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '31A', @reservation_id = @rid OUTPUT;

-- B6: Round-trip, booked by P11
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p11, '2025-08-20 08:50', 'Round-trip');
DECLARE @b_b6 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b6, @passenger_id = @p11, @flight_id = @f11, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b6, @passenger_id = @p6, @flight_id = @f11, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b6, @passenger_id = @p11, @flight_id = @f12, @class_code = 'E', @segment_no = 2, @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b6, @passenger_id = @p6, @flight_id = @f12, @class_code = 'E', @segment_no = 2, @reservation_id = @rid OUTPUT;

-- B7: One-way, booked by P12
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p12, '2025-09-10 15:20', 'One-way');
DECLARE @b_b7 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b7, @passenger_id = @p12, @flight_id = @f14, @class_code = 'B', @segment_no = 1, @meal_id = @m1, @seat_no = '2A', @wheelchair_flag = 1, @reservation_id = @rid OUTPUT;

-- B8: Multi-city, booked by P10
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p10, '2025-06-25 12:10', 'Multi-city');
DECLARE @b_b8 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b8, @passenger_id = @p10, @flight_id = @f9, @class_code = 'E', @segment_no = 1, @meal_id = @m4, @seat_no = '25A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b8, @passenger_id = @p10, @flight_id = @f15, @class_code = 'E', @segment_no = 2, @meal_id = @m2, @reservation_id = @rid OUTPUT;

-- B9: One-way, booked by P3
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2025-07-01 18:45', 'One-way');
DECLARE @b_b9 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b9, @passenger_id = @p3, @flight_id = @f10, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;
DECLARE @r_b9_0 INT = @rid;

-- B10: One-way, booked by P8
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p8, '2025-07-20 21:00', 'One-way');
DECLARE @b_b10 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b10, @passenger_id = @p8, @flight_id = @f13, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '18F', @extra_baggage_kg = 10, @reservation_id = @rid OUTPUT;
DECLARE @r_b10_0 INT = @rid;

-- B11: One-way, booked by P3
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2025-02-15 14:25', 'One-way');
DECLARE @b_b11 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b11, @passenger_id = @p3, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @meal_id = @m3, @seat_no = '30A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b11, @passenger_id = @p8, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '30B', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b11, @passenger_id = @p11, @flight_id = @f1, @class_code = 'E', @segment_no = 1, @seat_no = '30C', @reservation_id = @rid OUTPUT;

-- B12: One-way, booked by P12
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p12, '2025-02-18 10:10', 'One-way');
DECLARE @b_b12 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b12, @passenger_id = @p12, @flight_id = @f1, @class_code = 'B', @segment_no = 1, @meal_id = @m3, @seat_no = '2A', @wheelchair_flag = 1, @reservation_id = @rid OUTPUT;

-- B16: One-way, booked by P3
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2025-12-01 09:30', 'One-way');
DECLARE @b_b16 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b16, @passenger_id = @p3, @flight_id = @f15, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @reservation_id = @rid OUTPUT;

-- B17: One-way, booked by P10
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p10, '2025-03-25 17:00', 'One-way');
DECLARE @b_b17 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b17, @passenger_id = @p6, @flight_id = @f4, @class_code = 'E', @segment_no = 1, @unaccompanied_flag = 1, @reservation_id = @rid OUTPUT;

-- B13: One-way, booked by P1
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p1, '2026-11-25 19:10', 'One-way');
DECLARE @b_b13 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b13, @passenger_id = @p1, @flight_id = @f16, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '10A', @reservation_id = @rid OUTPUT;
EXEC dbo.sp_make_reservation @booking_id = @b_b13, @passenger_id = @p2, @flight_id = @f16, @class_code = 'E', @segment_no = 1, @meal_id = @m6, @seat_no = '10B', @reservation_id = @rid OUTPUT;

-- B14: One-way, booked by P3
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p3, '2026-11-26 08:00', 'One-way');
DECLARE @b_b14 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b14, @passenger_id = @p3, @flight_id = @f16, @class_code = 'E', @segment_no = 1, @meal_id = @m2, @seat_no = '11A', @reservation_id = @rid OUTPUT;

-- B15: One-way, booked by P8
INSERT INTO dbo.BOOKING (booked_by, booking_date, trip_type) VALUES (@p8, '2026-11-27 10:30', 'One-way');
DECLARE @b_b15 INT = SCOPE_IDENTITY();
EXEC dbo.sp_make_reservation @booking_id = @b_b15, @passenger_id = @p8, @flight_id = @f20, @class_code = 'E', @segment_no = 1, @reservation_id = @rid OUTPUT;

-- cancellations: more than 24 h before departure = credit, under 24 h = forfeited
EXEC dbo.sp_cancel_reservation @reservation_id = @r_b9_0, @cancel_datetime = '2025-07-25 10:00';
EXEC dbo.sp_cancel_reservation @reservation_id = @r_b10_0, @cancel_datetime = '2025-10-19 22:00';

-- use a credit on a later booking
DECLARE @credit_b9 INT = (SELECT c.credit_id FROM dbo.CREDIT_ACCOUNT c JOIN dbo.CANCELLATION x ON x.cancellation_id = c.cancellation_id WHERE x.reservation_id = @r_b9_0);
EXEC dbo.sp_apply_credit @credit_id = @credit_b9, @booking_id = @b_b16, @amount = 90.0;
GO

-- quick check
SELECT (SELECT COUNT(*) FROM dbo.FLIGHT) AS flights, (SELECT COUNT(*) FROM dbo.PASSENGER) AS passengers,
       (SELECT COUNT(*) FROM dbo.BOOKING) AS bookings, (SELECT COUNT(*) FROM dbo.RESERVATION) AS reservations,
       (SELECT COUNT(*) FROM dbo.CANCELLATION) AS cancellations, (SELECT COUNT(*) FROM dbo.CREDIT_ACCOUNT) AS credits;
GO


INSERT INTO dbo.PASSENGER (first_name, last_name, dob, passport_no, email)
VALUES ('Hari', 'Shrestha', '1990-08-15', 'NP1000099', 'hari.shrestha@example.com');


SELECT * FROM dbo.PASSENGER WHERE passport_no = 'NP1000099';




INSERT INTO dbo.FLIGHT (flight_no, airline_code, aircraft_code, source_airport, dest_airport, departure_time, arrival_time, duration_min)
VALUES ('TEST99', 'SQ', 'SQ-001', 'SIN', 'SIN', '2025-08-01 10:00', '2025-08-01 12:00', 120);