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
-- BR44: Starting the first installation moves its order to InProgress.
CREATE TRIGGER installation_start_advances_order
AFTER UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus = 'Scheduled'
 AND NEW.InstallationStatus = 'InProgress'
BEGIN
    UPDATE SALES_ORDER
    SET OrderStatus = 'InProgress'
    WHERE OrderID = NEW.OrderID
      AND OrderStatus = 'Confirmed';
END;
-- BR44: Allowed order status changes
CREATE TRIGGER order_status_transition_guard
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN OLD.OrderStatus <> NEW.OrderStatus
 AND NOT (
    (OLD.OrderStatus = 'Draft' AND NEW.OrderStatus IN ('Confirmed', 'Cancelled'))
 OR (OLD.OrderStatus = 'Confirmed' AND NEW.OrderStatus IN ('InProgress', 'Cancelled'))
 OR (OLD.OrderStatus = 'InProgress' AND NEW.OrderStatus = 'Completed')
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid order status change');
END;

-- BR16: Check the order before scheduling, moving, or rescheduling.
CREATE TRIGGER installation_requires_open_order
BEFORE INSERT ON INSTALLATION
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     NOT IN ('Confirmed', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'BR16: Installation requires a Confirmed or InProgress order');
END;

CREATE TRIGGER installation_move_requires_open_order
BEFORE UPDATE OF OrderID ON INSTALLATION
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     NOT IN ('Confirmed', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'BR16: Move requires a Confirmed or InProgress order');
END;

CREATE TRIGGER installation_reschedule_requires_open_order
BEFORE UPDATE OF ScheduledAt ON INSTALLATION
WHEN OLD.ScheduledAt <> NEW.ScheduledAt
 AND (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     NOT IN ('Confirmed', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'BR16: Rescheduling requires a Confirmed or InProgress order');
END;
-- BR44: Installation lifecycle
CREATE TRIGGER installation_starts_as_scheduled
BEFORE INSERT ON INSTALLATION
WHEN NEW.InstallationStatus <> 'Scheduled' OR NEW.CompletedAt IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'A new installation must begin as Scheduled');
END;

CREATE TRIGGER installation_status_guard
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus <> NEW.InstallationStatus
 AND NOT (
    (OLD.InstallationStatus = 'Scheduled' AND NEW.InstallationStatus IN ('InProgress', 'Cancelled'))
 OR (OLD.InstallationStatus = 'InProgress' AND NEW.InstallationStatus = 'Completed')
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid installation status change');
END;
-- BR21: Check the assigned team before starting an installation.
CREATE TRIGGER installation_start_requires_team
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus <> 'InProgress'
 AND NEW.InstallationStatus = 'InProgress'
 AND (
    NOT EXISTS (
        SELECT 1 FROM INSTALLATION_ASSIGNMENT AS a
        JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
        WHERE a.InstallationID = NEW.InstallationID
          AND e.JobRole = 'Technician' AND e.IsActive = 1
    )
    OR (SELECT COUNT(*) FROM INSTALLATION_ASSIGNMENT
        WHERE InstallationID = NEW.InstallationID AND AssignmentRole = 'Lead') <> 1
 )
BEGIN
    SELECT RAISE(ABORT, 'BR21: Starting requires an active technician and exactly one Lead');
END;

-- BR24: An installation must have a device before completion.
CREATE TRIGGER installation_completion_requires_device
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN NEW.InstallationStatus = 'Completed'
 AND NOT EXISTS (
    SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = NEW.InstallationID
 )
BEGIN
    SELECT RAISE(ABORT, 'BR24: Completion requires an installed device');
END;

-- BR25: An installation with device records cannot be cancelled.
CREATE TRIGGER installation_cancel_requires_no_devices
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus <> 'Cancelled'
 AND NEW.InstallationStatus = 'Cancelled'
 AND EXISTS (
    SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = NEW.InstallationID
 )
BEGIN
    SELECT RAISE(ABORT, 'BR25: Cannot cancel an installation with devices');
END;

-- BR43: Reject unreadable or future installation completion times.
CREATE TRIGGER installation_completed_at_must_be_valid
BEFORE UPDATE OF InstallationStatus, CompletedAt ON INSTALLATION
WHEN NEW.CompletedAt IS NOT NULL
 AND (datetime(NEW.CompletedAt) IS NULL
      OR datetime(NEW.CompletedAt) > datetime('now', 'localtime'))
BEGIN
    SELECT RAISE(ABORT, 'BR43: Completion time must be valid and not in the future');
END;
-- BR18: Complete an order only when delivery and installation are done.
CREATE TRIGGER order_completion_requires_full_delivery
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN OLD.OrderStatus <> 'Completed' AND NEW.OrderStatus = 'Completed'
 AND (
    EXISTS (
        SELECT 1 FROM ORDER_ITEM AS oi
        WHERE oi.OrderID = NEW.OrderID
          AND oi.Quantity > (
              SELECT COUNT(*) FROM INSTALLED_DEVICE AS d WHERE d.OrderItemID = oi.OrderItemID
          )
    )
    OR EXISTS (
        SELECT 1 FROM INSTALLATION AS i
        WHERE i.OrderID = NEW.OrderID AND i.InstallationStatus NOT IN ('Completed', 'Cancelled')
    )
 )
BEGIN
    SELECT RAISE(ABORT, 'BR18: Complete all non-cancelled installations and record a device for every unit');
END;

-- BR19: Cancel remaining scheduled installations before cancelling the order.
CREATE TRIGGER order_cancellation_requires_no_history
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN OLD.OrderStatus <> 'Cancelled' AND NEW.OrderStatus = 'Cancelled'
 AND (
    EXISTS (
        SELECT 1 FROM INSTALLED_DEVICE AS d
        JOIN ORDER_ITEM AS oi ON oi.OrderItemID = d.OrderItemID
        WHERE oi.OrderID = NEW.OrderID
    )
    OR EXISTS (
        SELECT 1 FROM INSTALLATION AS i
        WHERE i.OrderID = NEW.OrderID AND i.InstallationStatus <> 'Cancelled'
    )
 )
BEGIN
    SELECT RAISE(ABORT, 'BR19: Cancellation requires no device records and all installations cancelled');
END;
-- BR17: Freeze the order site and items after fulfilment starts.
CREATE TRIGGER order_site_locked_after_fulfilment
BEFORE UPDATE OF SiteID ON SALES_ORDER
WHEN OLD.SiteID <> NEW.SiteID AND OLD.OrderStatus IN ('InProgress', 'Completed')
BEGIN
    SELECT RAISE(ABORT, 'BR17: Order site is locked after fulfilment starts');
END;

CREATE TRIGGER order_item_update_locked_after_fulfilment
BEFORE UPDATE OF OrderID, ProductID, Quantity, UnitSellingPrice ON ORDER_ITEM
WHEN (NEW.OrderID <> OLD.OrderID OR NEW.ProductID <> OLD.ProductID
      OR NEW.Quantity <> OLD.Quantity OR NEW.UnitSellingPrice <> OLD.UnitSellingPrice)
 AND EXISTS (
    SELECT 1 FROM SALES_ORDER
    WHERE OrderID IN (OLD.OrderID, NEW.OrderID) AND OrderStatus IN ('InProgress', 'Completed')
 )
BEGIN
    SELECT RAISE(ABORT, 'BR17: Order item is locked after fulfilment starts');
END;

CREATE TRIGGER order_item_insert_locked_after_fulfilment
BEFORE INSERT ON ORDER_ITEM
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     IN ('InProgress', 'Completed')
BEGIN
    SELECT RAISE(ABORT, 'BR17: Cannot add items after fulfilment starts');
END;

CREATE TRIGGER order_item_delete_locked_after_fulfilment
BEFORE DELETE ON ORDER_ITEM
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID)
     IN ('InProgress', 'Completed')
BEGIN
    SELECT RAISE(ABORT, 'BR17: Cannot remove items after fulfilment starts');
END;

-- BR29: Keep a device linked to its original item and installation after completion.
CREATE TRIGGER device_locked_after_installation_completed
BEFORE UPDATE OF OrderItemID, InstallationID ON INSTALLED_DEVICE
WHEN (NEW.OrderItemID <> OLD.OrderItemID OR NEW.InstallationID <> OLD.InstallationID)
 AND (SELECT InstallationStatus FROM INSTALLATION WHERE InstallationID = OLD.InstallationID) = 'Completed'
BEGIN
    SELECT RAISE(ABORT, 'BR29: Cannot move a device after its installation is completed');
END;

-- BR27: Keep devices and their installation on the same order.
CREATE TRIGGER installation_move_blocked_with_devices
BEFORE UPDATE OF OrderID ON INSTALLATION
WHEN NEW.OrderID <> OLD.OrderID
 AND EXISTS (SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = OLD.InstallationID)
BEGIN
    SELECT RAISE(ABORT, 'BR27: Cannot move an installation that has device records');
END;

-- BR30: Decommission devices rather than deleting their records.
CREATE TRIGGER device_delete_blocked
BEFORE DELETE ON INSTALLED_DEVICE
BEGIN
    SELECT RAISE(ABORT, 'BR30: Change DeviceStatus to Decommissioned instead of deleting the device');
END;
-- BR27: Keep an item and its devices on the same order.
CREATE TRIGGER order_item_move_blocked_with_devices
BEFORE UPDATE OF OrderID ON ORDER_ITEM
WHEN OLD.OrderID <> NEW.OrderID
 AND EXISTS (SELECT 1 FROM INSTALLED_DEVICE WHERE OrderItemID = OLD.OrderItemID)
BEGIN
    SELECT RAISE(ABORT, 'BR27: Cannot move an order item that has device records');
END;