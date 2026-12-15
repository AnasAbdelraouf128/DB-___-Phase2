-- Security Solutions Company Management System
-- SQLite implementation based on the Phase 1 attribute dictionary.
--
-- Run this file once against a new, empty database.
-- Foreign keys must be enabled on EVERY database connection.

PRAGMA foreign_keys = ON;

-- ============================================================
-- 1. CUSTOMER
-- ============================================================

CREATE TABLE CUSTOMER (
    CustomerID   INTEGER PRIMARY KEY,
    CustomerName TEXT NOT NULL
        CHECK (length(trim(CustomerName)) > 0),
    CustomerType TEXT NOT NULL
        CHECK (CustomerType IN ('Individual', 'Organization')),
    Phone        TEXT NOT NULL
        CHECK (length(trim(Phone)) > 0),
    Email        TEXT
);

-- ============================================================
-- 2. SITE
-- ============================================================

CREATE TABLE SITE (
    SiteID     INTEGER PRIMARY KEY,
    CustomerID INTEGER NOT NULL,
    SiteName   TEXT NOT NULL
        CHECK (length(trim(SiteName)) > 0),
    Address    TEXT NOT NULL
        CHECK (length(trim(Address)) > 0),
    SiteType   TEXT NOT NULL
        CHECK (
            SiteType IN (
                'Residential',
                'Office',
                'Retail',
                'Warehouse',
                'Other'
            )
        ),

    FOREIGN KEY (CustomerID)
        REFERENCES CUSTOMER(CustomerID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 3. PRODUCT
-- ============================================================

CREATE TABLE PRODUCT (
    ProductID   INTEGER PRIMARY KEY,
    ProductCode TEXT NOT NULL UNIQUE
        CHECK (length(trim(ProductCode)) > 0),
    ProductName TEXT NOT NULL
        CHECK (length(trim(ProductName)) > 0),
    Category    TEXT NOT NULL
        CHECK (
            Category IN (
                'Camera',
                'Recorder',
                'Alarm',
                'AccessControl',
                'Other'
            )
        ),
    Brand       TEXT NOT NULL
        CHECK (length(trim(Brand)) > 0),
    ModelNumber TEXT NOT NULL
        CHECK (length(trim(ModelNumber)) > 0),
    ListPrice   NUMERIC NOT NULL
        CHECK (
            typeof(ListPrice) IN ('integer', 'real')
            AND ListPrice >= 0
        ),
    IsActive    INTEGER NOT NULL
        CHECK (IsActive IN (0, 1))
);

-- ============================================================
-- 4. SUPPLIER
-- ============================================================

CREATE TABLE SUPPLIER (
    SupplierID   INTEGER PRIMARY KEY,
    SupplierName TEXT NOT NULL
        CHECK (length(trim(SupplierName)) > 0),
    Phone        TEXT NOT NULL
        CHECK (length(trim(Phone)) > 0),
    Email        TEXT,
    Address      TEXT NOT NULL
        CHECK (length(trim(Address)) > 0)
);

-- ============================================================
-- 5. SUPPLIER_PRODUCT
-- ============================================================

CREATE TABLE SUPPLIER_PRODUCT (
    SupplierID     INTEGER NOT NULL,
    ProductID      INTEGER NOT NULL,
    QuotedUnitCost NUMERIC NOT NULL
        CHECK (
            typeof(QuotedUnitCost) IN ('integer', 'real')
            AND QuotedUnitCost >= 0
        ),

    PRIMARY KEY (SupplierID, ProductID),

    FOREIGN KEY (SupplierID)
        REFERENCES SUPPLIER(SupplierID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (ProductID)
        REFERENCES PRODUCT(ProductID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 6. SALES_ORDER
-- ============================================================

CREATE TABLE SALES_ORDER (
    OrderID     INTEGER PRIMARY KEY,
    SiteID      INTEGER NOT NULL,
    OrderStatus TEXT NOT NULL
        CHECK (
            OrderStatus IN (
                'Draft',
                'Confirmed',
                'InProgress',
                'Completed',
                'Cancelled'
            )
        ),
    Notes       TEXT,

    FOREIGN KEY (SiteID)
        REFERENCES SITE(SiteID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 7. ORDER_ITEM
-- ============================================================

CREATE TABLE ORDER_ITEM (
    OrderItemID     INTEGER PRIMARY KEY,
    OrderID         INTEGER NOT NULL,
    ProductID       INTEGER NOT NULL,
    Quantity        INTEGER NOT NULL
        CHECK (
            typeof(Quantity) = 'integer'
            AND Quantity > 0
        ),
    UnitSellingPrice NUMERIC NOT NULL
        CHECK (
            typeof(UnitSellingPrice) IN ('integer', 'real')
            AND UnitSellingPrice >= 0
        ),

    UNIQUE (OrderID, ProductID),

    FOREIGN KEY (OrderID)
        REFERENCES SALES_ORDER(OrderID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (ProductID)
        REFERENCES PRODUCT(ProductID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 8. EMPLOYEE
-- ============================================================

CREATE TABLE EMPLOYEE (
    EmployeeID   INTEGER PRIMARY KEY,
    EmployeeName TEXT NOT NULL
        CHECK (length(trim(EmployeeName)) > 0),
    Phone        TEXT NOT NULL
        CHECK (length(trim(Phone)) > 0),
    JobRole      TEXT NOT NULL
        CHECK (JobRole IN ('Technician', 'Sales', 'Manager')),
    IsActive     INTEGER NOT NULL
        CHECK (IsActive IN (0, 1))
);

-- ============================================================
-- 9. INSTALLATION
-- ============================================================

CREATE TABLE INSTALLATION (
    InstallationID     INTEGER PRIMARY KEY,
    OrderID            INTEGER NOT NULL,
    ScheduledAt        TEXT NOT NULL,
    CompletedAt        TEXT,
    InstallationStatus TEXT NOT NULL
        CHECK (
            InstallationStatus IN (
                'Scheduled',
                'InProgress',
                'Completed',
                'Cancelled'
            )
        ),
    Notes              TEXT,

    CHECK (
        (InstallationStatus = 'Completed' AND CompletedAt IS NOT NULL)
        OR
        (InstallationStatus <> 'Completed' AND CompletedAt IS NULL)
    ),

    FOREIGN KEY (OrderID)
        REFERENCES SALES_ORDER(OrderID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 10. INSTALLATION_ASSIGNMENT
-- ============================================================

CREATE TABLE INSTALLATION_ASSIGNMENT (
    InstallationID INTEGER NOT NULL,
    EmployeeID     INTEGER NOT NULL,
    AssignmentRole TEXT NOT NULL
        CHECK (AssignmentRole IN ('Lead', 'Supporting')),

    PRIMARY KEY (InstallationID, EmployeeID),

    FOREIGN KEY (InstallationID)
        REFERENCES INSTALLATION(InstallationID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (EmployeeID)
        REFERENCES EMPLOYEE(EmployeeID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 11. INSTALLED_DEVICE
-- ============================================================

CREATE TABLE INSTALLED_DEVICE (
    DeviceID            INTEGER PRIMARY KEY,
    OrderItemID         INTEGER NOT NULL,
    InstallationID      INTEGER NOT NULL,
    SerialNumber        TEXT NOT NULL UNIQUE
        CHECK (length(trim(SerialNumber)) > 0),
    LocationDescription TEXT NOT NULL
        CHECK (length(trim(LocationDescription)) > 0),
    DeviceStatus        TEXT NOT NULL
        CHECK (
            DeviceStatus IN (
                'Operational',
                'Faulty',
                'Decommissioned'
            )
        ),

    FOREIGN KEY (OrderItemID)
        REFERENCES ORDER_ITEM(OrderItemID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (InstallationID)
        REFERENCES INSTALLATION(InstallationID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 12. SERVICE_REQUEST
-- ============================================================

CREATE TABLE SERVICE_REQUEST (
    RequestID        INTEGER PRIMARY KEY,
    SiteID           INTEGER NOT NULL,
    DeviceID         INTEGER,
    IssueDescription TEXT NOT NULL
        CHECK (length(trim(IssueDescription)) > 0),
    Priority         TEXT NOT NULL
        CHECK (Priority IN ('Low', 'Medium', 'High', 'Critical')),
    RequestStatus    TEXT NOT NULL
        CHECK (
            RequestStatus IN (
                'Open',
                'InProgress',
                'Resolved',
                'Cancelled'
            )
        ),

    FOREIGN KEY (SiteID)
        REFERENCES SITE(SiteID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (DeviceID)
        REFERENCES INSTALLED_DEVICE(DeviceID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 13. MAINTENANCE_VISIT
-- ============================================================

CREATE TABLE MAINTENANCE_VISIT (
    VisitID     INTEGER PRIMARY KEY,
    RequestID   INTEGER NOT NULL,
    ScheduledAt TEXT NOT NULL,
    CompletedAt TEXT,
    VisitStatus TEXT NOT NULL
        CHECK (
            VisitStatus IN (
                'Scheduled',
                'InProgress',
                'Completed',
                'Cancelled'
            )
        ),
    WorkSummary TEXT,

    CHECK (
        (VisitStatus = 'Completed' AND CompletedAt IS NOT NULL)
        OR
        (VisitStatus <> 'Completed' AND CompletedAt IS NULL)
    ),

    CHECK (
        VisitStatus <> 'Completed'
        OR (
            WorkSummary IS NOT NULL
            AND length(trim(WorkSummary)) > 0
        )
    ),

    FOREIGN KEY (RequestID)
        REFERENCES SERVICE_REQUEST(RequestID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- 14. VISIT_ASSIGNMENT
-- ============================================================

CREATE TABLE VISIT_ASSIGNMENT (
    VisitID        INTEGER NOT NULL,
    EmployeeID     INTEGER NOT NULL,
    AssignmentRole TEXT NOT NULL
        CHECK (AssignmentRole IN ('Lead', 'Supporting')),

    PRIMARY KEY (VisitID, EmployeeID),

    FOREIGN KEY (VisitID)
        REFERENCES MAINTENANCE_VISIT(VisitID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,

    FOREIGN KEY (EmployeeID)
        REFERENCES EMPLOYEE(EmployeeID)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
);

-- ============================================================
-- BUSINESS-RULE TRIGGERS
--
-- These cover selected important rules. See README.md for
-- Phase 1 rules that still need implementation and testing.
-- ============================================================

-- BR10: Do not add inactive products to order items.

CREATE TRIGGER order_item_active_product_insert
BEFORE INSERT ON ORDER_ITEM
WHEN EXISTS (
    SELECT 1
    FROM PRODUCT
    WHERE ProductID = NEW.ProductID
      AND IsActive = 0
)
BEGIN
    SELECT RAISE(ABORT, 'Cannot add an inactive product to an order');
END;

CREATE TRIGGER order_item_active_product_update
BEFORE UPDATE OF ProductID ON ORDER_ITEM
WHEN NEW.ProductID <> OLD.ProductID
 AND EXISTS (
    SELECT 1
    FROM PRODUCT
    WHERE ProductID = NEW.ProductID
      AND IsActive = 0
)
BEGIN
    SELECT RAISE(ABORT, 'Cannot add an inactive product to an order');
END;

-- BR11: An order cannot be confirmed without an item.
-- A new order must begin as Draft.

CREATE TRIGGER order_starts_as_draft
BEFORE INSERT ON SALES_ORDER
WHEN NEW.OrderStatus <> 'Draft'
BEGIN
    SELECT RAISE(ABORT, 'A new order must start as Draft');
END;

CREATE TRIGGER order_confirmation_requires_item
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN NEW.OrderStatus = 'Confirmed'
 AND NOT EXISTS (
    SELECT 1
    FROM ORDER_ITEM
    WHERE OrderID = NEW.OrderID
)
BEGIN
    SELECT RAISE(ABORT, 'An order must have an item before confirmation');
END;

-- BR22: New installation assignments require active technicians.

CREATE TRIGGER installation_assignment_technician_insert
BEFORE INSERT ON INSTALLATION_ASSIGNMENT
WHEN NOT EXISTS (
    SELECT 1
    FROM EMPLOYEE
    WHERE EmployeeID = NEW.EmployeeID
      AND JobRole = 'Technician'
      AND IsActive = 1
)
BEGIN
    SELECT RAISE(ABORT, 'Assignment requires an active technician');
END;

CREATE TRIGGER installation_assignment_technician_update
BEFORE UPDATE OF EmployeeID, InstallationID
ON INSTALLATION_ASSIGNMENT
WHEN NOT EXISTS (
    SELECT 1
    FROM EMPLOYEE
    WHERE EmployeeID = NEW.EmployeeID
      AND JobRole = 'Technician'
      AND IsActive = 1
)
BEGIN
    SELECT RAISE(ABORT, 'Assignment requires an active technician');
END;

-- BR22: New visit assignments require active technicians.

CREATE TRIGGER visit_assignment_technician_insert
BEFORE INSERT ON VISIT_ASSIGNMENT
WHEN NOT EXISTS (
    SELECT 1
    FROM EMPLOYEE
    WHERE EmployeeID = NEW.EmployeeID
      AND JobRole = 'Technician'
      AND IsActive = 1
)
BEGIN
    SELECT RAISE(ABORT, 'Assignment requires an active technician');
END;

CREATE TRIGGER visit_assignment_technician_update
BEFORE UPDATE OF EmployeeID, VisitID
ON VISIT_ASSIGNMENT
WHEN NOT EXISTS (
    SELECT 1
    FROM EMPLOYEE
    WHERE EmployeeID = NEW.EmployeeID
      AND JobRole = 'Technician'
      AND IsActive = 1
)
BEGIN
    SELECT RAISE(ABORT, 'Assignment requires an active technician');
END;

-- BR27: The order item and installation must refer to the same order.

CREATE TRIGGER device_same_order_insert
BEFORE INSERT ON INSTALLED_DEVICE
WHEN NOT EXISTS (
    SELECT 1
    FROM ORDER_ITEM AS oi
    JOIN INSTALLATION AS i
      ON i.OrderID = oi.OrderID
    WHERE oi.OrderItemID = NEW.OrderItemID
      AND i.InstallationID = NEW.InstallationID
)
BEGIN
    SELECT RAISE(ABORT, 'Device item and installation must share an order');
END;

CREATE TRIGGER device_same_order_update
BEFORE UPDATE OF OrderItemID, InstallationID ON INSTALLED_DEVICE
WHEN NOT EXISTS (
    SELECT 1
    FROM ORDER_ITEM AS oi
    JOIN INSTALLATION AS i
      ON i.OrderID = oi.OrderID
    WHERE oi.OrderItemID = NEW.OrderItemID
      AND i.InstallationID = NEW.InstallationID
)
BEGIN
    SELECT RAISE(ABORT, 'Device item and installation must share an order');
END;

-- BR28: The number of devices cannot exceed the item quantity.

CREATE TRIGGER device_quantity_insert
BEFORE INSERT ON INSTALLED_DEVICE
WHEN (
    SELECT COUNT(*)
    FROM INSTALLED_DEVICE
    WHERE OrderItemID = NEW.OrderItemID
) >= (
    SELECT Quantity
    FROM ORDER_ITEM
    WHERE OrderItemID = NEW.OrderItemID
)
BEGIN
    SELECT RAISE(ABORT, 'Device count would exceed ordered quantity');
END;

CREATE TRIGGER device_quantity_update
BEFORE UPDATE OF OrderItemID ON INSTALLED_DEVICE
WHEN NEW.OrderItemID <> OLD.OrderItemID
 AND (
    SELECT COUNT(*)
    FROM INSTALLED_DEVICE
    WHERE OrderItemID = NEW.OrderItemID
) >= (
    SELECT Quantity
    FROM ORDER_ITEM
    WHERE OrderItemID = NEW.OrderItemID
)
BEGIN
    SELECT RAISE(ABORT, 'Device count would exceed ordered quantity');
END;

CREATE TRIGGER order_item_quantity_update
BEFORE UPDATE OF Quantity ON ORDER_ITEM
WHEN NEW.Quantity < (
    SELECT COUNT(*)
    FROM INSTALLED_DEVICE
    WHERE OrderItemID = OLD.OrderItemID
)
BEGIN
    SELECT RAISE(ABORT, 'Quantity cannot be less than device count');
END;

-- BR33: A device-specific request must use the device's site.

CREATE TRIGGER request_device_site_insert
BEFORE INSERT ON SERVICE_REQUEST
WHEN NEW.DeviceID IS NOT NULL
 AND NOT EXISTS (
    SELECT 1
    FROM INSTALLED_DEVICE AS d
    JOIN INSTALLATION AS i
      ON i.InstallationID = d.InstallationID
    JOIN SALES_ORDER AS o
      ON o.OrderID = i.OrderID
    WHERE d.DeviceID = NEW.DeviceID
      AND o.SiteID = NEW.SiteID
)
BEGIN
    SELECT RAISE(ABORT, 'Request site must match the device site');
END;

CREATE TRIGGER request_device_site_update
BEFORE UPDATE OF DeviceID, SiteID ON SERVICE_REQUEST
WHEN NEW.DeviceID IS NOT NULL
 AND NOT EXISTS (
    SELECT 1
    FROM INSTALLED_DEVICE AS d
    JOIN INSTALLATION AS i
      ON i.InstallationID = d.InstallationID
    JOIN SALES_ORDER AS o
      ON o.OrderID = i.OrderID
    WHERE d.DeviceID = NEW.DeviceID
      AND o.SiteID = NEW.SiteID
)
BEGIN
    SELECT RAISE(ABORT, 'Request site must match the device site');
END;
