/* =====================================================================
   FILE 2 : CONTROLLED DENORMALIZATION - SQL Server
   ===================================================================== */
   USE TSI_DB;
   GO

   /* ---------------------------------------------------------------------
   D1  FLIGHT.meal_service
   WHY  : Frequently filtered. Derived from duration_min.
   HOW  : PERSISTED computed column (always consistent)
   --------------------------------------------------------------------- */
ALTER TABLE dbo.FLIGHT ADD meal_service AS (
    CASE 
        WHEN duration_min < 120  THEN 'Refreshment'
        WHEN duration_min <= 300 THEN 'Single Meal'
        ELSE 'Multi Meal' 
    END
) PERSISTED;
GO


/* ---------------------------------------------------------------------
   D2  RESERVATION.age_cat_id
   WHY  : Must be frozen at booking time + performance
   --------------------------------------------------------------------- */
ALTER TABLE dbo.RESERVATION ADD age_cat_id INT NOT NULL
    CONSTRAINT FK_RES_AGE REFERENCES dbo.AGE_CATEGORY(age_cat_id);
GO

/* ---------------------------------------------------------------------
   D3  RESERVATION.fare_amount
   WHY  : Historical price paid (needed for cancellation & reports)
   --------------------------------------------------------------------- */
ALTER TABLE dbo.RESERVATION ADD fare_amount DECIMAL(10,2) NOT NULL
    CONSTRAINT DF_RES_fare DEFAULT 0
    CONSTRAINT CK_RES_fare CHECK (fare_amount >= 0);
GO

/* ---------------------------------------------------------------------
   D4  FLIGHT_CLASS_FARE.seats_available
   WHY  : Checked on every booking. Counting every time is slow.
   HOW  : Maintained by triggers
   --------------------------------------------------------------------- */
ALTER TABLE dbo.FLIGHT_CLASS_FARE ADD seats_available INT NOT NULL
    CONSTRAINT DF_FCF_seats DEFAULT 0
    CONSTRAINT CK_FCF_seats CHECK (seats_available >= 0);
GO

-- Initialize seats when a new fare row is inserted
CREATE OR ALTER TRIGGER dbo.trg_fcf_init_seats
ON dbo.FLIGHT_CLASS_FARE
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE f
    SET seats_available = ac.seat_capacity
    FROM dbo.FLIGHT_CLASS_FARE f
    JOIN inserted i ON i.flight_id = f.flight_id AND i.class_code = f.class_code
    JOIN dbo.FLIGHT fl ON fl.flight_id = f.flight_id
    JOIN dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = fl.aircraft_code 
                              AND ac.class_code = f.class_code;
END;
GO

-- Keep seats_available in sync
CREATE OR ALTER TRIGGER dbo.trg_reservation_seats
ON dbo.RESERVATION
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH affected AS (
        SELECT flight_id, class_code FROM inserted
        UNION
        SELECT flight_id, class_code FROM deleted
    )
    UPDATE f
    SET seats_available = ac.seat_capacity - ISNULL(u.used_seats, 0)
    FROM dbo.FLIGHT_CLASS_FARE f
    JOIN affected a ON a.flight_id = f.flight_id AND a.class_code = f.class_code
    JOIN dbo.FLIGHT fl ON fl.flight_id = f.flight_id
    JOIN dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = fl.aircraft_code 
                              AND ac.class_code = f.class_code
    OUTER APPLY (
        SELECT COUNT(*) AS used_seats
        FROM dbo.RESERVATION r
        WHERE r.flight_id = f.flight_id
          AND r.class_code = f.class_code
          AND r.status_code <> 'CN'
          AND ISNULL(r.infant_seat_type, 'SEA') <> 'LAP'   -- lap infants don't take a seat
    ) u;
END;
GO

/* ---------------------------------------------------------------------
   D5  BOOKING.total_amount
   WHY  : Frequently displayed. Avoids repeated aggregation.
   --------------------------------------------------------------------- */
ALTER TABLE dbo.BOOKING ADD total_amount DECIMAL(12,2) NOT NULL
    CONSTRAINT DF_BOOKING_total DEFAULT 0
    CONSTRAINT CK_BOOKING_total CHECK (total_amount >= 0);
GO

CREATE OR ALTER TRIGGER dbo.trg_reservation_total
ON dbo.RESERVATION
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE b
    SET total_amount = ISNULL((
        SELECT SUM(r.fare_amount)
        FROM dbo.RESERVATION r
        WHERE r.booking_id = b.booking_id
          AND r.status_code <> 'CN'
    ), 0)
    FROM dbo.BOOKING b
    WHERE b.booking_id IN (
        SELECT booking_id FROM inserted
        UNION
        SELECT booking_id FROM deleted
    );
END;
GO

/* ---------------------------------------------------------------------
   D6  CANCELLATION + RESCHEDULE forfeited flags and amount_paid
   --------------------------------------------------------------------- */
ALTER TABLE dbo.CANCELLATION ADD
    amount_paid    DECIMAL(10,2) NOT NULL CONSTRAINT DF_CANC_paid DEFAULT 0 
                   CONSTRAINT CK_CANC_paid CHECK (amount_paid >= 0),
    forfeited_flag BIT           NOT NULL CONSTRAINT DF_CANC_forf DEFAULT 0;
GO

ALTER TABLE dbo.RESCHEDULE ADD
    forfeited_flag BIT NOT NULL CONSTRAINT DF_RESCH_forf DEFAULT 0;
GO


/* ---------------------------------------------------------------------
   View for credit balance (kept normalized)
   --------------------------------------------------------------------- */
CREATE OR ALTER VIEW dbo.vw_credit_balance
AS
SELECT 
    c.credit_id,
    c.passenger_id,
    c.credit_amount,
    ISNULL(SUM(u.amount_used), 0) AS used_amount,
    c.credit_amount - ISNULL(SUM(u.amount_used), 0) AS balance,
    c.issued_date,
    c.expiry_date,
    CASE WHEN c.expiry_date >= CAST(GETDATE() AS DATE) THEN 1 ELSE 0 END AS is_valid
FROM dbo.CREDIT_ACCOUNT c
LEFT JOIN dbo.CREDIT_USAGE u ON u.credit_id = c.credit_id
GROUP BY c.credit_id, c.passenger_id, c.credit_amount, c.issued_date, c.expiry_date;
GO


/* =====================================================================
   RECONCILIATION QUERIES (should return 0 rows after data is loaded)
   ===================================================================== */

-- R1: seats_available consistency
SELECT f.flight_id, f.class_code, f.seats_available AS stored,
       ac.seat_capacity - (
           SELECT COUNT(*) FROM dbo.RESERVATION r
           WHERE r.flight_id = f.flight_id AND r.class_code = f.class_code
             AND r.status_code <> 'CN' AND ISNULL(r.infant_seat_type,'SEA') <> 'LAP'
       ) AS expected
FROM dbo.FLIGHT_CLASS_FARE f
JOIN dbo.FLIGHT fl ON fl.flight_id = f.flight_id
JOIN dbo.AIRCRAFT_CLASS ac ON ac.aircraft_code = fl.aircraft_code AND ac.class_code = f.class_code
WHERE f.seats_available <> ac.seat_capacity - (
           SELECT COUNT(*) FROM dbo.RESERVATION r
           WHERE r.flight_id = f.flight_id AND r.class_code = f.class_code
             AND r.status_code <> 'CN' AND ISNULL(r.infant_seat_type,'SEA') <> 'LAP'
       );

-- R2: booking total consistency
SELECT b.booking_id, b.total_amount AS stored,
       ISNULL(SUM(CASE WHEN r.status_code <> 'CN' THEN r.fare_amount END), 0) AS expected
FROM dbo.BOOKING b
LEFT JOIN dbo.RESERVATION r ON r.booking_id = b.booking_id
GROUP BY b.booking_id, b.total_amount
HAVING b.total_amount <> ISNULL(SUM(CASE WHEN r.status_code <> 'CN' THEN r.fare_amount END), 0);

PRINT 'Denormalization script completed successfully.';
GO