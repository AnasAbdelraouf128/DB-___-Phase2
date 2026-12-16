-- Security Solutions Company Management System
-- Business-rule tests for orders, installations, devices, service and sites.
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

-- ---------------------------------------------------------------------------
-- 30. BR05  A site with order history cannot change owner.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SITE (SiteID, CustomerID, SiteName, Address, SiteType)
VALUES (3, 1, 'Test Site', 'Test address', 'Office');
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 3, 'Draft');
-- must be refused
UPDATE SITE SET CustomerID = 2 WHERE SiteID = 3;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 31. BR05  A site with service history cannot change owner.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE SITE SET CustomerID = 1 WHERE SiteID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 32. Control  A site with no history can change owner. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SITE (SiteID, CustomerID, SiteName, Address, SiteType)
VALUES (3, 1, 'Test Site', 'Test address', 'Office');
UPDATE SITE SET CustomerID = 2 WHERE SiteID = 3;
SELECT 'control 32: site 3 owner is now ' || CustomerID AS result FROM SITE WHERE SiteID = 3;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 33. BR33  An order's site cannot change after devices are installed.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE SALES_ORDER SET SiteID = 2 WHERE OrderID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 34. BR44  A new service request must start as Open.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO SERVICE_REQUEST (RequestID, SiteID, IssueDescription, Priority, RequestStatus)
VALUES (3, 1, 'test', 'Low', 'InProgress');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 35. BR44  A cancelled request cannot be reopened.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE SERVICE_REQUEST SET RequestStatus = 'Cancelled' WHERE RequestID = 2;
-- must be refused
UPDATE SERVICE_REQUEST SET RequestStatus = 'Open' WHERE RequestID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 36. BR44  A new visit must start as Scheduled.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO MAINTENANCE_VISIT (VisitID, RequestID, ScheduledAt, VisitStatus)
VALUES (2, 2, '2026-02-01 10:00:00', 'InProgress');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 37. BR35  A visit cannot be added to a cancelled request.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE SERVICE_REQUEST SET RequestStatus = 'Cancelled' WHERE RequestID = 2;
-- must be refused
INSERT INTO MAINTENANCE_VISIT (VisitID, RequestID, ScheduledAt, VisitStatus)
VALUES (2, 2, '2026-02-01 10:00:00', 'Scheduled');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 38. BR35  A visit of a cancelled request cannot be rescheduled.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE SERVICE_REQUEST SET RequestStatus = 'Cancelled' WHERE RequestID = 1;
-- must be refused
UPDATE MAINTENANCE_VISIT SET ScheduledAt = '2026-03-01 09:00:00' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 39. BR44  Visits follow Scheduled -> InProgress -> Completed.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00',
       WorkSummary = 'Fixed' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 40. BR36  Starting a visit requires an assigned team.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO MAINTENANCE_VISIT (VisitID, RequestID, ScheduledAt, VisitStatus)
VALUES (2, 2, '2026-02-01 10:00:00', 'Scheduled');
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 41. BR36  Starting a visit requires exactly one lead.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO EMPLOYEE (EmployeeID, EmployeeName, Phone, JobRole, IsActive)
VALUES (3, 'Tech Two', '01000000009', 'Technician', 1);
INSERT INTO VISIT_ASSIGNMENT (VisitID, EmployeeID, AssignmentRole) VALUES (1, 3, 'Lead');
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 42. BR36  An inactive technician does not count as a team.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE EMPLOYEE SET IsActive = 0 WHERE EmployeeID = 1;
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 43. Control  Starting a visit moves its request to InProgress. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
SELECT 'control 43: request 1 is now ' || RequestStatus AS result FROM SERVICE_REQUEST WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 44. BR38  A request cannot be resolved while its visit is unfinished.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
-- must be refused
UPDATE SERVICE_REQUEST SET RequestStatus = 'Resolved' WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 45. BR38  A request cannot be resolved while another visit is still Scheduled.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00',
       WorkSummary = 'Fixed' WHERE VisitID = 1;
INSERT INTO MAINTENANCE_VISIT (VisitID, RequestID, ScheduledAt, VisitStatus)
VALUES (2, 1, '2026-02-01 10:00:00', 'Scheduled');
-- must be refused
UPDATE SERVICE_REQUEST SET RequestStatus = 'Resolved' WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 46. BR39  A request cannot be cancelled during an InProgress visit.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
-- must be refused
UPDATE SERVICE_REQUEST SET RequestStatus = 'Cancelled' WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 47. Control  Cancelling a request cancels its Scheduled visits. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE SERVICE_REQUEST SET RequestStatus = 'Cancelled' WHERE RequestID = 1;
SELECT 'control 47: visit 1 is now ' || VisitStatus AS result FROM MAINTENANCE_VISIT WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 48. BR43  A visit completion time cannot be in the future.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = '2099-01-01 00:00:00',
       WorkSummary = 'Fixed' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 49. BR43  A visit completion time must be a real date/time.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = 'tomorrow',
       WorkSummary = 'Fixed' WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 50. Control  A request goes all the way to Resolved. No errors expected.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00',
       WorkSummary = 'Fixed' WHERE VisitID = 1;
UPDATE SERVICE_REQUEST SET RequestStatus = 'Resolved' WHERE RequestID = 1;
SELECT 'control 50: request 1 is now ' || RequestStatus AS result FROM SERVICE_REQUEST WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 51. BR10  An inactive product cannot be added to an order.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE PRODUCT SET IsActive = 0 WHERE ProductID = 2;
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Draft');
-- must be refused
INSERT INTO ORDER_ITEM (OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice)
VALUES (2, 2, 2, 1, 100);
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 52. BR10  An item cannot be switched to an inactive product.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE PRODUCT SET IsActive = 0 WHERE ProductID = 2;
-- must be refused
UPDATE ORDER_ITEM SET ProductID = 2 WHERE OrderItemID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 53. BR11  An empty order cannot be confirmed.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Draft');
-- must be refused
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 54. BR44  A new order must start as Draft.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Confirmed');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 55. BR17  The site is locked once an order is InProgress, even with no devices.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Draft');
INSERT INTO ORDER_ITEM (OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice)
VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
UPDATE SALES_ORDER SET OrderStatus = 'InProgress' WHERE OrderID = 2;
-- must be refused
UPDATE SALES_ORDER SET SiteID = 2 WHERE OrderID = 2;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 56. BR22  A sales employee cannot be assigned to an installation.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO INSTALLATION_ASSIGNMENT (InstallationID, EmployeeID, AssignmentRole)
VALUES (1, 2, 'Supporting');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 57. BR22  An installation assignment cannot be changed to a sales employee.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE INSTALLATION_ASSIGNMENT SET EmployeeID = 2 WHERE InstallationID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 58. BR22  A sales employee cannot be assigned to a visit.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO VISIT_ASSIGNMENT (VisitID, EmployeeID, AssignmentRole)
VALUES (1, 2, 'Supporting');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 59. BR22  A visit assignment cannot be changed to a sales employee.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE VISIT_ASSIGNMENT SET EmployeeID = 2 WHERE VisitID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 60. BR27  A device's item and installation must share an order.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Draft');
INSERT INTO ORDER_ITEM (OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice)
VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
-- must be refused
INSERT INTO INSTALLED_DEVICE (DeviceID, OrderItemID, InstallationID, SerialNumber,
       LocationDescription, DeviceStatus)
VALUES (2, 2, 1, 'SERIAL-002', 'Lobby', 'Operational');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 61. BR27  A device cannot be moved to an installation of another order.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO SALES_ORDER (OrderID, SiteID, OrderStatus) VALUES (2, 1, 'Draft');
INSERT INTO ORDER_ITEM (OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice)
VALUES (2, 2, 2, 1, 100);
UPDATE SALES_ORDER SET OrderStatus = 'Confirmed' WHERE OrderID = 2;
INSERT INTO INSTALLATION (InstallationID, OrderID, ScheduledAt, InstallationStatus)
VALUES (2, 2, '2026-02-01 10:00:00', 'Scheduled');
-- must be refused
UPDATE INSTALLED_DEVICE SET InstallationID = 2 WHERE DeviceID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 62. BR28  No more devices than the ordered quantity.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLED_DEVICE (DeviceID, OrderItemID, InstallationID, SerialNumber,
       LocationDescription, DeviceStatus)
VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
INSERT INTO INSTALLED_DEVICE (DeviceID, OrderItemID, InstallationID, SerialNumber,
       LocationDescription, DeviceStatus)
VALUES (3, 1, 1, 'SERIAL-003', 'Lobby', 'Operational');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 63. BR28  A device cannot be moved to an item that is already full.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO ORDER_ITEM (OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice)
VALUES (2, 1, 2, 1, 100);
INSERT INTO INSTALLED_DEVICE (DeviceID, OrderItemID, InstallationID, SerialNumber,
       LocationDescription, DeviceStatus)
VALUES (2, 2, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
UPDATE INSTALLED_DEVICE SET OrderItemID = 2 WHERE DeviceID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 64. BR28  Quantity cannot drop below the number of devices.
-- ---------------------------------------------------------------------------
BEGIN;
INSERT INTO INSTALLED_DEVICE (DeviceID, OrderItemID, InstallationID, SerialNumber,
       LocationDescription, DeviceStatus)
VALUES (2, 1, 1, 'SERIAL-002', 'Lobby', 'Operational');
-- must be refused
UPDATE ORDER_ITEM SET Quantity = 1 WHERE OrderItemID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 65. BR33  A device request must use the device's site.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
INSERT INTO SERVICE_REQUEST (RequestID, SiteID, DeviceID, IssueDescription,
       Priority, RequestStatus)
VALUES (3, 2, 1, 'test', 'Low', 'Open');
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 66. BR33  A device request cannot be moved to another site.
-- ---------------------------------------------------------------------------
BEGIN;
-- must be refused
UPDATE SERVICE_REQUEST SET SiteID = 2 WHERE RequestID = 1;
ROLLBACK;

-- ---------------------------------------------------------------------------
-- 67. BR37  A completed visit needs a work summary.
-- ---------------------------------------------------------------------------
BEGIN;
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'InProgress' WHERE VisitID = 1;
-- must be refused
UPDATE MAINTENANCE_VISIT SET VisitStatus = 'Completed', CompletedAt = '2026-01-20 12:00:00'
 WHERE VisitID = 1;
ROLLBACK;
