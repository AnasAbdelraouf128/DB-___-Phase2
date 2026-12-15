-- Security Solutions Company Management System
-- Business-rule tests for orders, installations and devices.
--
-- How to run, from this folder, in the VS Code terminal:
--     sqlite3 :memory: ".read tests.sql"
--
-- The two .read lines below load the schema and the sample data into a fresh
-- in-memory database, so security_solutions.db is never touched.
--
-- Every block below is one rule, wrapped in BEGIN/ROLLBACK so the blocks do not
-- interfere with each other. The line marked "must be refused" is expected to
-- print a Runtime error; every other line in the block must run silently.
-- Compare your output with tests_expected.txt.

.read schema.sql
.read sample_data.sql

-- ---------------------------------------------------------------------------
-- 1. BR16  Installations may be scheduled only for Confirmed or InProgress orders.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
-- must be refused
INSERT INTO INSTALLATION VALUES (2, 2, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 2. BR16  An installation cannot be re-dated once its order is Completed.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
UPDATE SALES_ORDER SET OrderStatus = 'InProgress' WHERE OrderID = 1;
UPDATE SALES_ORDER SET OrderStatus = 'Completed' WHERE OrderID = 1;
-- must be refused
UPDATE INSTALLATION SET ScheduledAt = '2026-03-01 09:00:00' WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 3. BR17  Prices are locked once fulfilment starts.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
-- must be refused
UPDATE ORDER_ITEM SET UnitSellingPrice = 100 WHERE OrderItemID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 4. BR17  The order's site is locked once fulfilment starts.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
-- must be refused
UPDATE SALES_ORDER SET SiteID = 2 WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 5. BR17  An item cannot be added once fulfilment starts.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
-- must be refused
INSERT INTO ORDER_ITEM VALUES (2, 1, 2, 1, 100);
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 6. BR17  An item cannot be removed once fulfilment starts.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
-- must be refused
DELETE FROM ORDER_ITEM WHERE OrderItemID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 7. BR18  An order cannot be completed while an installation is still open.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Completed' WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 8. BR18  An order cannot be completed while an ordered unit has no device record.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
-- must be refused (the order asks for 2 units, only 1 device is recorded)
UPDATE SALES_ORDER SET OrderStatus = 'Completed' WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 9. BR19  An order cannot be cancelled while a Scheduled installation remains.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Cancelled' WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 10. BR19  An order cannot be cancelled once it has installed devices.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Cancelled' WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 11. BR21  Starting an installation requires an assigned team.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLATION VALUES (2, 1, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 12. BR21  Starting requires exactly one lead.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLATION VALUES (2, 1, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
INSERT INTO EMPLOYEE VALUES (3, 'Tech Two', '01000000009', 'Technician', 1);
INSERT INTO INSTALLATION_ASSIGNMENT VALUES (2, 1, 'Lead');
INSERT INTO INSTALLATION_ASSIGNMENT VALUES (2, 3, 'Lead');
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 13. BR24  A completed installation needs at least one installed device.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLATION VALUES (2, 1, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
INSERT INTO INSTALLATION_ASSIGNMENT VALUES (2, 1, 'Lead');
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 2;
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 14. BR25  An installation that holds device records cannot be cancelled.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'Cancelled' WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 15. BR27  An item that has device records cannot be moved to another order.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
INSERT INTO ORDER_ITEM VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
-- must be refused
UPDATE ORDER_ITEM SET OrderID = 2 WHERE OrderItemID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 16. BR27  An installation that holds devices cannot be moved to another order.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
INSERT INTO ORDER_ITEM VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
-- must be refused
UPDATE INSTALLATION SET OrderID = 2 WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 17. BR29  A device cannot be moved after its installation is completed.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
INSERT INTO INSTALLATION VALUES (2, 1, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
-- must be refused
UPDATE INSTALLED_DEVICE SET InstallationID = 2 WHERE DeviceID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 18. BR30  Devices are decommissioned by status, never deleted.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
DELETE FROM INSTALLED_DEVICE WHERE DeviceID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 19. BR43  A completion timestamp cannot be in the future.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2099-01-01 00:00:00'
 WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 20. BR43  A completion timestamp must be a real date/time.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = 'tomorrow'
 WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 21. BR44  Orders follow Draft -> Confirmed -> InProgress -> Completed.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Completed' WHERE OrderID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 22. BR44  A confirmed order cannot move backwards to Draft.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Draft' WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 23. BR44  Installations follow Scheduled -> InProgress -> Completed.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 24. BR44  A completed installation cannot be reopened.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
-- must be refused
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 25. BR16  An installation cannot be moved onto a Draft order.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
INSERT INTO INSTALLATION VALUES (2, 1, '2026-02-01 10:00:00', NULL, 'Scheduled', 'test');
-- must be refused
UPDATE INSTALLATION SET OrderID = 2 WHERE InstallationID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 26. BR44  A new installation cannot be created already Completed.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO INSTALLATION VALUES (3, 1, '2026-02-02 10:00:00', '2026-02-02 12:00:00', 'Completed', 'test');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 27. Control  A normal order still goes all the way to Completed.
--     This block must produce no errors.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLATION SET InstallationStatus = 'InProgress' WHERE InstallationID = 1;
INSERT INTO INSTALLED_DEVICE VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
UPDATE INSTALLATION SET InstallationStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE InstallationID = 1;
UPDATE SALES_ORDER SET OrderStatus = 'Completed' WHERE OrderID = 1;
SELECT 'control 27: order 1 is now ' || OrderStatus AS result FROM SALES_ORDER WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 28. Control  A Draft order can be filled and confirmed. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER VALUES (2, 1, 'Draft', 'test');
INSERT INTO ORDER_ITEM VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
SELECT 'control 28: order 2 is now ' || OrderStatus AS result FROM SALES_ORDER WHERE OrderID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 29. Control  Decommissioning a device is allowed. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE INSTALLED_DEVICE SET DeviceStatus = 'Decommissioned' WHERE DeviceID = 1;
SELECT 'control 29: device 1 is now ' || DeviceStatus AS result FROM INSTALLED_DEVICE WHERE DeviceID = 1;
ROLLBACK;
