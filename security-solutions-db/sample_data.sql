PRAGMA foreign_keys = ON;

BEGIN TRANSACTION;

INSERT INTO CUSTOMER (
    CustomerID, CustomerName, CustomerType, Phone, Email
)
VALUES
    (1, 'Example Customer', 'Individual', '01000000000', NULL),
    (2, 'Example Business', 'Organization', '01000000001', NULL);

INSERT INTO SITE (
    SiteID, CustomerID, SiteName, Address, SiteType
)
VALUES
    (1, 1, 'Example Home', 'Example address 1', 'Residential'),
    (2, 2, 'Example Office', 'Example address 2', 'Office');

INSERT INTO PRODUCT (
    ProductID, ProductCode, ProductName, Category,
    Brand, ModelNumber, ListPrice, IsActive
)
VALUES
    (1, 'CAM-001', 'Example Camera', 'Camera',
     'Example Brand', 'CAM-M1', 1000, 1),
    (2, 'REC-001', 'Example Recorder', 'Recorder',
     'Example Brand', 'REC-M1', 2000, 1);

INSERT INTO SUPPLIER (
    SupplierID, SupplierName, Phone, Email, Address
)
VALUES
    (1, 'Example Supplier', '01000000002', NULL, 'Example supplier address');

INSERT INTO SUPPLIER_PRODUCT (
    SupplierID, ProductID, QuotedUnitCost
)
VALUES
    (1, 1, 800),
    (1, 2, 1600);

INSERT INTO EMPLOYEE (
    EmployeeID, EmployeeName, Phone, JobRole, IsActive
)
VALUES
    (1, 'Example Technician', '01000000003', 'Technician', 1),
    (2, 'Example Sales Employee', '01000000004', 'Sales', 1);

-- New orders begin as Draft.
INSERT INTO SALES_ORDER (
    OrderID, SiteID, OrderStatus, Notes
)
VALUES
    (1, 1, 'Draft', 'Example order');

INSERT INTO ORDER_ITEM (
    OrderItemID, OrderID, ProductID, Quantity, UnitSellingPrice
)
VALUES
    (1, 1, 1, 2, 950);

-- Confirm after adding at least one item.
UPDATE SALES_ORDER
SET OrderStatus = 'Confirmed'
WHERE OrderID = 1;

INSERT INTO INSTALLATION (
    InstallationID, OrderID, ScheduledAt,
    CompletedAt, InstallationStatus, Notes
)
VALUES
    (1, 1, '2026-01-15 10:00:00',
     NULL, 'Scheduled', 'Example installation');

INSERT INTO INSTALLATION_ASSIGNMENT (
    InstallationID, EmployeeID, AssignmentRole
)
VALUES
    (1, 1, 'Lead');

INSERT INTO INSTALLED_DEVICE (
    DeviceID, OrderItemID, InstallationID,
    SerialNumber, LocationDescription, DeviceStatus
)
VALUES
    (1, 1, 1, 'EXAMPLE-SERIAL-001',
     'Front entrance', 'Operational');

INSERT INTO SERVICE_REQUEST (
    RequestID, SiteID, DeviceID,
    IssueDescription, Priority, RequestStatus
)
VALUES
    (1, 1, 1, 'Example device issue', 'Medium', 'Open'),
    (2, 2, NULL, 'Example site-wide issue', 'Low', 'Open');

INSERT INTO MAINTENANCE_VISIT (
    VisitID, RequestID, ScheduledAt,
    CompletedAt, VisitStatus, WorkSummary
)
VALUES
    (1, 1, '2026-01-16 10:00:00',
     NULL, 'Scheduled', NULL);

INSERT INTO VISIT_ASSIGNMENT (
    VisitID, EmployeeID, AssignmentRole
)
VALUES
    (1, 1, 'Lead');

COMMIT;
