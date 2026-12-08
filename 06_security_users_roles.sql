/* =====================================================================
   TSI (Travel Safe International) - CT004-3-3-ADVBS Group Assignment
   FILE 6 : USER ACCESS CONTROL (users, roles, permissions, tests)
   GROUP component
   ===================================================================== */
USE TSI_DB;
GO
/* =====================================================================
   USER ACCESS CONTROL - 3 users, 3 roles (least privilege)
   tsi_admin   : database administrator       -> role_tsi_admin
   tsi_agent   : booking / call-centre agent  -> role_tsi_agent
   tsi_analyst : business analyst (read only) -> role_tsi_analyst
   Change the passwords before use.
   ===================================================================== */
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'tsi_admin')
    CREATE LOGIN tsi_admin   WITH PASSWORD = 'Adm!n#TSI2026x', CHECK_POLICY = ON;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'tsi_agent')
    CREATE LOGIN tsi_agent   WITH PASSWORD = 'Ag3nt#TSI2026x', CHECK_POLICY = ON;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'tsi_analyst')
    CREATE LOGIN tsi_analyst WITH PASSWORD = 'Analy$t#TSI2026x', CHECK_POLICY = ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'tsi_admin')   CREATE USER tsi_admin   FOR LOGIN tsi_admin;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'tsi_agent')   CREATE USER tsi_agent   FOR LOGIN tsi_agent;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'tsi_analyst') CREATE USER tsi_analyst FOR LOGIN tsi_analyst;
GO

IF DATABASE_PRINCIPAL_ID('role_tsi_admin')   IS NULL CREATE ROLE role_tsi_admin;
IF DATABASE_PRINCIPAL_ID('role_tsi_agent')   IS NULL CREATE ROLE role_tsi_agent;
IF DATABASE_PRINCIPAL_ID('role_tsi_analyst') IS NULL CREATE ROLE role_tsi_analyst;
GO
ALTER ROLE role_tsi_admin   ADD MEMBER tsi_admin;
ALTER ROLE role_tsi_agent   ADD MEMBER tsi_agent;
ALTER ROLE role_tsi_analyst ADD MEMBER tsi_analyst;
GO

/* ---- ADMIN: full control of the database objects ---- */
GRANT CONTROL ON DATABASE::TSI_DB TO role_tsi_admin;

/* ---- AGENT: reads reference data, creates passengers/bookings,
        and changes reservations ONLY through the stored procedures
        (ownership chaining lets the procedures write RESERVATION,
        CANCELLATION, RESCHEDULE and CREDIT tables on the agent's behalf) ---- */
GRANT SELECT ON SCHEMA::dbo TO role_tsi_agent;
GRANT INSERT, UPDATE ON dbo.PASSENGER TO role_tsi_agent;
GRANT INSERT ON dbo.BOOKING TO role_tsi_agent;
GRANT EXECUTE ON dbo.sp_make_reservation       TO role_tsi_agent;
GRANT EXECUTE ON dbo.sp_cancel_reservation     TO role_tsi_agent;
GRANT EXECUTE ON dbo.sp_reschedule_reservation TO role_tsi_agent;
GRANT EXECUTE ON dbo.sp_apply_credit           TO role_tsi_agent;
DENY  DELETE ON dbo.RESERVATION TO role_tsi_agent;
DENY  DELETE ON dbo.BOOKING     TO role_tsi_agent;

/* ---- ANALYST: read-only, no personal identifiers ---- */
GRANT SELECT ON SCHEMA::dbo TO role_tsi_analyst;
DENY  SELECT ON dbo.PASSENGER (passport_no, email, dob) TO role_tsi_analyst;
DENY  INSERT, UPDATE, DELETE ON SCHEMA::dbo TO role_tsi_analyst;
GO

/* =====================================================================
   TESTS - run as sa/admin; each EXECUTE AS is undone with REVERT
   ===================================================================== */
-- 1. analyst can read flights ...
EXECUTE AS USER = 'tsi_analyst';
SELECT TOP (3) flight_no, departure_time FROM dbo.FLIGHT;
-- 2. ... but not passport numbers (expected: permission denied)
BEGIN TRY SELECT TOP (1) passport_no FROM dbo.PASSENGER; END TRY
BEGIN CATCH PRINT 'Analyst DENIED passport_no: ' + ERROR_MESSAGE(); END CATCH
-- 3. ... and cannot modify data (expected: permission denied)
BEGIN TRY DELETE FROM dbo.MEAL WHERE meal_id = -1; END TRY
BEGIN CATCH PRINT 'Analyst DENIED delete: ' + ERROR_MESSAGE(); END CATCH
REVERT;

-- 4. agent cannot update reservations directly (expected: permission denied) ...
EXECUTE AS USER = 'tsi_agent';
BEGIN TRY UPDATE dbo.RESERVATION SET fare_amount = 0 WHERE reservation_id = -1; END TRY
BEGIN CATCH PRINT 'Agent DENIED direct UPDATE on RESERVATION: ' + ERROR_MESSAGE(); END CATCH
-- 5. ... but can use the procedures (see test cases script for a successful call)
SELECT TOP (3) reservation_id, status_code FROM dbo.RESERVATION;
REVERT;
GO
