
-- Security Solutions Company Management System
-- Phase 2 relational schema: tables, constraints and business-rule triggers.
-- Target: SQLite 3.  Run schema.sql first, then sample_data.sql.
-- Every connection must enable foreign keys: PRAGMA foreign_keys = ON;

PRAGMA foreign_keys = ON;

-- =====================================================================
-- TABLES
-- =====================================================================

CREATE TABLE CUSTOMER (
    CustomerID   INTEGER PRIMARY KEY,
    CustomerName TEXT    NOT NULL,
    CustomerType TEXT    NOT NULL CHECK (CustomerType IN ('Individual', 'Organization')),
    Phone        TEXT    NOT NULL,
    Email        TEXT
);

CREATE TABLE SITE (
    SiteID     INTEGER PRIMARY KEY,
    CustomerID INTEGER NOT NULL REFERENCES CUSTOMER (CustomerID),
    SiteName   TEXT    NOT NULL,
    Address    TEXT    NOT NULL,
    SiteType   TEXT    NOT NULL CHECK (SiteType IN ('Residential', 'Office', 'Retail', 'Warehouse', 'Other'))
);

CREATE TABLE PRODUCT (
    ProductID   INTEGER PRIMARY KEY,
    ProductCode TEXT    NOT NULL UNIQUE,
    ProductName TEXT    NOT NULL,
    Category    TEXT    NOT NULL CHECK (Category IN ('Camera', 'Recorder', 'Alarm', 'AccessControl', 'Other')),
    Brand       TEXT    NOT NULL,
    ModelNumber TEXT    NOT NULL,
    ListPrice   REAL    NOT NULL CHECK (ListPrice >= 0),
    IsActive    INTEGER NOT NULL CHECK (IsActive IN (0, 1))
);

CREATE TABLE SUPPLIER (
    SupplierID   INTEGER PRIMARY KEY,
    SupplierName TEXT NOT NULL,
    Phone        TEXT NOT NULL,
    Email        TEXT,
    Address      TEXT NOT NULL
);

CREATE TABLE SUPPLIER_PRODUCT (
    SupplierID     INTEGER NOT NULL REFERENCES SUPPLIER (SupplierID),
    ProductID      INTEGER NOT NULL REFERENCES PRODUCT (ProductID),
    QuotedUnitCost REAL    NOT NULL CHECK (QuotedUnitCost >= 0),
    PRIMARY KEY (SupplierID, ProductID)
);

CREATE TABLE EMPLOYEE (
    EmployeeID   INTEGER PRIMARY KEY,
    EmployeeName TEXT    NOT NULL,
    Phone        TEXT    NOT NULL,
    JobRole      TEXT    NOT NULL CHECK (JobRole IN ('Technician', 'Sales', 'Manager')),
    IsActive     INTEGER NOT NULL CHECK (IsActive IN (0, 1))
);

CREATE TABLE SALES_ORDER (
    OrderID     INTEGER PRIMARY KEY,
    SiteID      INTEGER NOT NULL REFERENCES SITE (SiteID),
    OrderStatus TEXT    NOT NULL CHECK (OrderStatus IN ('Draft', 'Confirmed', 'InProgress', 'Completed', 'Cancelled')),
    Notes       TEXT
);

CREATE TABLE ORDER_ITEM (
    OrderItemID      INTEGER PRIMARY KEY,
    OrderID          INTEGER NOT NULL REFERENCES SALES_ORDER (OrderID),
    ProductID        INTEGER NOT NULL REFERENCES PRODUCT (ProductID),
    Quantity         INTEGER NOT NULL CHECK (Quantity > 0),
    UnitSellingPrice REAL    NOT NULL CHECK (UnitSellingPrice >= 0),
    UNIQUE (OrderID, ProductID)
);

CREATE TABLE INSTALLATION (
    InstallationID     INTEGER PRIMARY KEY,
    OrderID            INTEGER NOT NULL REFERENCES SALES_ORDER (OrderID),
    ScheduledAt        TEXT    NOT NULL,
    CompletedAt        TEXT,
    InstallationStatus TEXT    NOT NULL CHECK (InstallationStatus IN ('Scheduled', 'InProgress', 'Completed', 'Cancelled')),
    Notes              TEXT,
    CHECK (
        (InstallationStatus = 'Completed' AND CompletedAt IS NOT NULL)
        OR (InstallationStatus <> 'Completed' AND CompletedAt IS NULL)
    )
);

CREATE TABLE INSTALLATION_ASSIGNMENT (
    InstallationID INTEGER NOT NULL REFERENCES INSTALLATION (InstallationID),
    EmployeeID     INTEGER NOT NULL REFERENCES EMPLOYEE (EmployeeID),
    AssignmentRole TEXT    NOT NULL CHECK (AssignmentRole IN ('Lead', 'Supporting')),
    PRIMARY KEY (InstallationID, EmployeeID)
);

CREATE TABLE INSTALLED_DEVICE (
    DeviceID            INTEGER PRIMARY KEY,
    OrderItemID         INTEGER NOT NULL REFERENCES ORDER_ITEM (OrderItemID),
    InstallationID      INTEGER NOT NULL REFERENCES INSTALLATION (InstallationID),
    SerialNumber        TEXT    NOT NULL UNIQUE,
    LocationDescription TEXT    NOT NULL,
    DeviceStatus        TEXT    NOT NULL CHECK (DeviceStatus IN ('Operational', 'Faulty', 'Decommissioned'))
);

CREATE TABLE SERVICE_REQUEST (
    RequestID        INTEGER PRIMARY KEY,
    SiteID           INTEGER NOT NULL REFERENCES SITE (SiteID),
    DeviceID         INTEGER REFERENCES INSTALLED_DEVICE (DeviceID),
    IssueDescription TEXT    NOT NULL,
    Priority         TEXT    NOT NULL CHECK (Priority IN ('Low', 'Medium', 'High', 'Critical')),
    RequestStatus    TEXT    NOT NULL CHECK (RequestStatus IN ('Open', 'InProgress', 'Resolved', 'Cancelled'))
);

CREATE TABLE MAINTENANCE_VISIT (
    VisitID      INTEGER PRIMARY KEY,
    RequestID    INTEGER NOT NULL REFERENCES SERVICE_REQUEST (RequestID),
    ScheduledAt  TEXT    NOT NULL,
    CompletedAt  TEXT,
    VisitStatus  TEXT    NOT NULL CHECK (VisitStatus IN ('Scheduled', 'InProgress', 'Completed', 'Cancelled')),
    WorkSummary  TEXT,
    CHECK (
        (VisitStatus = 'Completed'
            AND CompletedAt IS NOT NULL
            AND WorkSummary IS NOT NULL
            AND length(trim(WorkSummary)) > 0)
        OR (VisitStatus <> 'Completed' AND CompletedAt IS NULL)
    )
);

CREATE TABLE VISIT_ASSIGNMENT (
    VisitID        INTEGER NOT NULL REFERENCES MAINTENANCE_VISIT (VisitID),
    EmployeeID     INTEGER NOT NULL REFERENCES EMPLOYEE (EmployeeID),
    AssignmentRole TEXT    NOT NULL CHECK (AssignmentRole IN ('Lead', 'Supporting')),
    PRIMARY KEY (VisitID, EmployeeID)
);

CREATE INDEX idx_site_customer        ON SITE (CustomerID);
CREATE INDEX idx_order_site           ON SALES_ORDER (SiteID);
CREATE INDEX idx_item_order           ON ORDER_ITEM (OrderID);
CREATE INDEX idx_item_product         ON ORDER_ITEM (ProductID);
CREATE INDEX idx_installation_order   ON INSTALLATION (OrderID);
CREATE INDEX idx_device_item          ON INSTALLED_DEVICE (OrderItemID);
CREATE INDEX idx_device_installation  ON INSTALLED_DEVICE (InstallationID);
CREATE INDEX idx_request_site         ON SERVICE_REQUEST (SiteID);
CREATE INDEX idx_request_device       ON SERVICE_REQUEST (DeviceID);
CREATE INDEX idx_visit_request        ON MAINTENANCE_VISIT (RequestID);

-- =====================================================================
-- BR05  A site's ownership cannot change once history exists.
-- =====================================================================

CREATE TRIGGER site_owner_locked_by_history
BEFORE UPDATE OF CustomerID ON SITE
WHEN NEW.CustomerID <> OLD.CustomerID
 AND (
     EXISTS (SELECT 1 FROM SALES_ORDER     WHERE SiteID = OLD.SiteID)
  OR EXISTS (SELECT 1 FROM SERVICE_REQUEST WHERE SiteID = OLD.SiteID)
 )
BEGIN
    SELECT RAISE(ABORT, 'A site with order or service history cannot change owner');
END;

-- =====================================================================
-- BR10  Inactive products cannot enter order items.
-- =====================================================================

CREATE TRIGGER order_item_product_must_be_active
BEFORE INSERT ON ORDER_ITEM
WHEN (SELECT IsActive FROM PRODUCT WHERE ProductID = NEW.ProductID) <> 1
BEGIN
    SELECT RAISE(ABORT, 'Inactive products cannot be added to an order');
END;

CREATE TRIGGER order_item_product_change_must_be_active
BEFORE UPDATE OF ProductID ON ORDER_ITEM
WHEN NEW.ProductID <> OLD.ProductID
 AND (SELECT IsActive FROM PRODUCT WHERE ProductID = NEW.ProductID) <> 1
BEGIN
    SELECT RAISE(ABORT, 'Inactive products cannot be added to an order');
END;

-- =====================================================================
-- BR11  Confirmation requires at least one item.
-- =====================================================================

CREATE TRIGGER order_confirmation_requires_items
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN NEW.OrderStatus = 'Confirmed'
 AND OLD.OrderStatus <> 'Confirmed'
 AND NOT EXISTS (SELECT 1 FROM ORDER_ITEM WHERE OrderID = NEW.OrderID)
BEGIN
    SELECT RAISE(ABORT, 'An order needs at least one item before it can be confirmed');
END;

-- =====================================================================
-- BR44  Order lifecycle: Draft -> Confirmed -> InProgress -> Completed,
--       with cancellation before completion. Terminal states are final.
-- =====================================================================

CREATE TRIGGER sales_order_starts_draft
BEFORE INSERT ON SALES_ORDER
WHEN NEW.OrderStatus <> 'Draft'
BEGIN
    SELECT RAISE(ABORT, 'A new order must start as Draft');
END;

CREATE TRIGGER sales_order_status_guard
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN OLD.OrderStatus <> NEW.OrderStatus
 AND NOT (
        (OLD.OrderStatus = 'Draft'      AND NEW.OrderStatus IN ('Confirmed', 'Cancelled'))
     OR (OLD.OrderStatus = 'Confirmed'  AND NEW.OrderStatus IN ('InProgress', 'Completed', 'Cancelled'))
     OR (OLD.OrderStatus = 'InProgress' AND NEW.OrderStatus IN ('Completed', 'Cancelled'))
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid order status change');
END;

-- =====================================================================
-- BR16  Installations only for Confirmed or InProgress orders.
-- =====================================================================

CREATE TRIGGER installation_requires_confirmed_order
BEFORE INSERT ON INSTALLATION
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     NOT IN ('Confirmed', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'Installations may only be scheduled for Confirmed or InProgress orders');
END;

CREATE TRIGGER installation_order_must_be_confirmed
BEFORE UPDATE OF OrderID ON INSTALLATION
WHEN NEW.OrderID <> OLD.OrderID
 AND (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID)
     NOT IN ('Confirmed', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'Installations may only be scheduled for Confirmed or InProgress orders');
END;

CREATE TRIGGER installation_schedule_locked_after_order_completion
BEFORE UPDATE OF ScheduledAt ON INSTALLATION
WHEN NEW.ScheduledAt <> OLD.ScheduledAt
 AND (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID) = 'Completed'
BEGIN
    SELECT RAISE(ABORT, 'An installation cannot be re-dated once its order is completed');
END;

-- =====================================================================
-- BR44  Installation lifecycle: Scheduled -> InProgress -> Completed,
--       with cancellation before completion.
-- =====================================================================

CREATE TRIGGER installation_starts_scheduled
BEFORE INSERT ON INSTALLATION
WHEN NEW.InstallationStatus <> 'Scheduled'
  OR NEW.CompletedAt IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'A new installation must start as Scheduled without a completion time');
END;

CREATE TRIGGER installation_status_guard
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus <> NEW.InstallationStatus
 AND NOT (
        (OLD.InstallationStatus = 'Scheduled'  AND NEW.InstallationStatus IN ('InProgress', 'Cancelled'))
     OR (OLD.InstallationStatus = 'InProgress' AND NEW.InstallationStatus IN ('Completed', 'Cancelled'))
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid installation status change');
END;

-- =====================================================================
-- BR21  Starting an installation needs an active technician and
--       exactly one active technician Lead.
-- =====================================================================

CREATE TRIGGER installation_start_requires_team
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN OLD.InstallationStatus <> 'InProgress'
 AND NEW.InstallationStatus = 'InProgress'
 AND (
     NOT EXISTS (
         SELECT 1
         FROM INSTALLATION_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.InstallationID = NEW.InstallationID
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     )
     OR (
         SELECT COUNT(*)
         FROM INSTALLATION_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.InstallationID = NEW.InstallationID
           AND a.AssignmentRole = 'Lead'
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     ) <> 1
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Starting an installation requires an active technician and exactly one active technician Lead'
    );
END;

-- =====================================================================
-- BR24  A completed installation needs at least one installed device.
-- =====================================================================

CREATE TRIGGER installation_completion_requires_device
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN NEW.InstallationStatus = 'Completed'
 AND OLD.InstallationStatus <> 'Completed'
 AND NOT EXISTS (
     SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = NEW.InstallationID
 )
BEGIN
    SELECT RAISE(ABORT, 'A completed installation needs at least one installed device');
END;

-- =====================================================================
-- BR25  An installation holding device records cannot be cancelled.
-- =====================================================================

CREATE TRIGGER installation_cancellation_blocked_by_devices
BEFORE UPDATE OF InstallationStatus ON INSTALLATION
WHEN NEW.InstallationStatus = 'Cancelled'
 AND OLD.InstallationStatus <> 'Cancelled'
 AND EXISTS (
     SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = NEW.InstallationID
 )
BEGIN
    SELECT RAISE(ABORT, 'An installation with device records cannot be cancelled');
END;

-- =====================================================================
-- BR43  Installation completion timestamps must be real and not future.
-- =====================================================================

CREATE TRIGGER installation_completed_at_must_be_valid
BEFORE UPDATE OF InstallationStatus, CompletedAt ON INSTALLATION
WHEN NEW.CompletedAt IS NOT NULL
 AND (
     datetime(NEW.CompletedAt) IS NULL
     OR datetime(NEW.CompletedAt) > datetime('now', 'localtime')
 )
BEGIN
    SELECT RAISE(ABORT, 'Completion time must be valid and not in the future');
END;

-- =====================================================================
-- BR17  Once fulfilment starts the site, products, quantities and
--       prices of an order are locked.
-- =====================================================================

CREATE TRIGGER order_site_locked_when_devices_exist
BEFORE UPDATE OF SiteID ON SALES_ORDER
WHEN NEW.SiteID <> OLD.SiteID
 AND EXISTS (
     SELECT 1
     FROM INSTALLATION AS i
     JOIN INSTALLED_DEVICE AS d
       ON d.InstallationID = i.InstallationID
     WHERE i.OrderID = OLD.OrderID
 )
BEGIN
    SELECT RAISE(ABORT, 'Cannot change an order site after devices are installed');
END;

CREATE TRIGGER order_site_locked_after_fulfilment_start
BEFORE UPDATE OF SiteID ON SALES_ORDER
WHEN NEW.SiteID <> OLD.SiteID
 AND (
     OLD.OrderStatus IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = OLD.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
 )
BEGIN
    SELECT RAISE(ABORT, 'Cannot change an order site after fulfilment starts');
END;

CREATE TRIGGER order_item_insert_locked_after_fulfilment_start
BEFORE INSERT ON ORDER_ITEM
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = NEW.OrderID) IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = NEW.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
BEGIN
    SELECT RAISE(ABORT, 'Items cannot be added once fulfilment starts');
END;

CREATE TRIGGER order_item_delete_locked_after_fulfilment_start
BEFORE DELETE ON ORDER_ITEM
WHEN (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID) IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = OLD.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
BEGIN
    SELECT RAISE(ABORT, 'Items cannot be removed once fulfilment starts');
END;

CREATE TRIGGER order_item_price_locked_after_fulfilment_start
BEFORE UPDATE OF UnitSellingPrice ON ORDER_ITEM
WHEN NEW.UnitSellingPrice <> OLD.UnitSellingPrice
 AND (
     (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID) IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = OLD.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
 )
BEGIN
    SELECT RAISE(ABORT, 'Prices are locked once fulfilment starts');
END;

CREATE TRIGGER order_item_quantity_locked_after_fulfilment_start
BEFORE UPDATE OF Quantity ON ORDER_ITEM
WHEN NEW.Quantity <> OLD.Quantity
 AND (
     (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID) IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = OLD.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
 )
BEGIN
    SELECT RAISE(ABORT, 'Quantities are locked once fulfilment starts');
END;

CREATE TRIGGER order_item_product_locked_after_fulfilment_start
BEFORE UPDATE OF ProductID ON ORDER_ITEM
WHEN NEW.ProductID <> OLD.ProductID
 AND (
     (SELECT OrderStatus FROM SALES_ORDER WHERE OrderID = OLD.OrderID) IN ('InProgress', 'Completed')
  OR EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = OLD.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
 )
BEGIN
    SELECT RAISE(ABORT, 'Order products are locked once fulfilment starts');
END;

-- =====================================================================
-- BR18  Completion needs every ordered unit recorded as a device and
--       every non-cancelled installation completed.
-- =====================================================================

CREATE TRIGGER order_completion_requires_finished_work
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN NEW.OrderStatus = 'Completed'
 AND OLD.OrderStatus <> 'Completed'
 AND (
     EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = NEW.OrderID
           AND InstallationStatus NOT IN ('Completed', 'Cancelled')
     )
  OR EXISTS (
         SELECT 1
         FROM ORDER_ITEM AS oi
         WHERE oi.OrderID = NEW.OrderID
           AND oi.Quantity > (
               SELECT COUNT(*)
               FROM INSTALLED_DEVICE AS d
               WHERE d.OrderItemID = oi.OrderItemID
           )
     )
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Completion requires every ordered unit to have a device and every installation to be completed'
    );
END;

-- =====================================================================
-- BR19  Cancellation needs no devices, no started or completed
--       installation and no remaining scheduled installation.
-- =====================================================================

CREATE TRIGGER order_cancellation_blocked_by_started_work
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN NEW.OrderStatus = 'Cancelled'
 AND OLD.OrderStatus <> 'Cancelled'
 AND (
     EXISTS (
         SELECT 1 FROM INSTALLATION
         WHERE OrderID = NEW.OrderID
           AND InstallationStatus IN ('InProgress', 'Completed')
     )
  OR EXISTS (
         SELECT 1
         FROM INSTALLED_DEVICE AS d
         JOIN INSTALLATION AS i ON i.InstallationID = d.InstallationID
         WHERE i.OrderID = NEW.OrderID
     )
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Cancellation requires no installed devices and no started or completed installation'
    );
END;

CREATE TRIGGER order_cancellation_blocked_by_scheduled_installations
BEFORE UPDATE OF OrderStatus ON SALES_ORDER
WHEN NEW.OrderStatus = 'Cancelled'
 AND OLD.OrderStatus <> 'Cancelled'
 AND EXISTS (
     SELECT 1 FROM INSTALLATION
     WHERE OrderID = NEW.OrderID
       AND InstallationStatus = 'Scheduled'
 )
BEGIN
    SELECT RAISE(ABORT, 'Cancel the remaining scheduled installations before cancelling the order');
END;

-- =====================================================================
-- BR27  A device's item and installation must share one order, and
--       records holding devices cannot move between orders.
-- =====================================================================

CREATE TRIGGER order_item_order_locked_by_devices
BEFORE UPDATE OF OrderID ON ORDER_ITEM
WHEN NEW.OrderID <> OLD.OrderID
 AND EXISTS (SELECT 1 FROM INSTALLED_DEVICE WHERE OrderItemID = OLD.OrderItemID)
BEGIN
    SELECT RAISE(ABORT, 'An item with device records cannot move to another order');
END;

CREATE TRIGGER installation_order_locked_by_devices
BEFORE UPDATE OF OrderID ON INSTALLATION
WHEN NEW.OrderID <> OLD.OrderID
 AND EXISTS (SELECT 1 FROM INSTALLED_DEVICE WHERE InstallationID = OLD.InstallationID)
BEGIN
    SELECT RAISE(ABORT, 'An installation with device records cannot move to another order');
END;

CREATE TRIGGER installed_device_must_match_order
BEFORE INSERT ON INSTALLED_DEVICE
WHEN (SELECT OrderID FROM ORDER_ITEM    WHERE OrderItemID    = NEW.OrderItemID)
     <> (SELECT OrderID FROM INSTALLATION WHERE InstallationID = NEW.InstallationID)
BEGIN
    SELECT RAISE(ABORT, 'The device item and installation must belong to the same order');
END;

CREATE TRIGGER installed_device_order_change_must_match
BEFORE UPDATE OF OrderItemID, InstallationID ON INSTALLED_DEVICE
WHEN (SELECT OrderID FROM ORDER_ITEM    WHERE OrderItemID    = NEW.OrderItemID)
     <> (SELECT OrderID FROM INSTALLATION WHERE InstallationID = NEW.InstallationID)
BEGIN
    SELECT RAISE(ABORT, 'The device item and installation must belong to the same order');
END;

-- =====================================================================
-- BR28  Device counts cannot exceed the order-item quantity.
-- =====================================================================

CREATE TRIGGER installed_device_quantity_limit
BEFORE INSERT ON INSTALLED_DEVICE
WHEN (SELECT COUNT(*) FROM INSTALLED_DEVICE WHERE OrderItemID = NEW.OrderItemID)
     >= (SELECT Quantity FROM ORDER_ITEM WHERE OrderItemID = NEW.OrderItemID)
BEGIN
    SELECT RAISE(ABORT, 'No more devices than the ordered quantity');
END;

CREATE TRIGGER installed_device_quantity_limit_on_move
BEFORE UPDATE OF OrderItemID ON INSTALLED_DEVICE
WHEN NEW.OrderItemID <> OLD.OrderItemID
 AND (
     SELECT COUNT(*)
     FROM INSTALLED_DEVICE
     WHERE OrderItemID = NEW.OrderItemID
       AND DeviceID <> OLD.DeviceID
 ) >= (SELECT Quantity FROM ORDER_ITEM WHERE OrderItemID = NEW.OrderItemID)
BEGIN
    SELECT RAISE(ABORT, 'No more devices than the ordered quantity');
END;

CREATE TRIGGER order_item_quantity_cannot_drop_below_devices
BEFORE UPDATE OF Quantity ON ORDER_ITEM
WHEN NEW.Quantity < (
    SELECT COUNT(*) FROM INSTALLED_DEVICE WHERE OrderItemID = OLD.OrderItemID
)
BEGIN
    SELECT RAISE(ABORT, 'Quantity cannot drop below the number of recorded devices');
END;

-- =====================================================================
-- BR29  A device is locked to its item and installation once the
--       installation is completed.
-- =====================================================================

CREATE TRIGGER installed_device_locked_after_completion
BEFORE UPDATE OF OrderItemID, InstallationID ON INSTALLED_DEVICE
WHEN (NEW.OrderItemID <> OLD.OrderItemID OR NEW.InstallationID <> OLD.InstallationID)
 AND (SELECT InstallationStatus FROM INSTALLATION WHERE InstallationID = OLD.InstallationID) = 'Completed'
BEGIN
    SELECT RAISE(ABORT, 'A device cannot be moved after its installation is completed');
END;

-- =====================================================================
-- BR30  Devices are decommissioned by status, never deleted.
-- =====================================================================

CREATE TRIGGER installed_device_cannot_be_deleted
BEFORE DELETE ON INSTALLED_DEVICE
BEGIN
    SELECT RAISE(ABORT, 'Decommission devices by status instead of deleting them');
END;

-- =====================================================================
-- BR22  Only active technicians receive installation or visit
--       assignments.
-- =====================================================================

CREATE TRIGGER installation_assignment_requires_active_technician
BEFORE INSERT ON INSTALLATION_ASSIGNMENT
WHEN (SELECT JobRole  FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 'Technician'
  OR (SELECT IsActive FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 1
BEGIN
    SELECT RAISE(ABORT, 'Only active technicians receive installation assignments');
END;

CREATE TRIGGER installation_assignment_change_requires_active_technician
BEFORE UPDATE OF EmployeeID ON INSTALLATION_ASSIGNMENT
WHEN NEW.EmployeeID <> OLD.EmployeeID
 AND (
     (SELECT JobRole  FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 'Technician'
  OR (SELECT IsActive FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 1
 )
BEGIN
    SELECT RAISE(ABORT, 'Only active technicians receive installation assignments');
END;

CREATE TRIGGER visit_assignment_requires_active_technician
BEFORE INSERT ON VISIT_ASSIGNMENT
WHEN (SELECT JobRole  FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 'Technician'
  OR (SELECT IsActive FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 1
BEGIN
    SELECT RAISE(ABORT, 'Only active technicians receive maintenance assignments');
END;

CREATE TRIGGER visit_assignment_change_requires_active_technician
BEFORE UPDATE OF EmployeeID ON VISIT_ASSIGNMENT
WHEN NEW.EmployeeID <> OLD.EmployeeID
 AND (
     (SELECT JobRole  FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 'Technician'
  OR (SELECT IsActive FROM EMPLOYEE WHERE EmployeeID = NEW.EmployeeID) <> 1
 )
BEGIN
    SELECT RAISE(ABORT, 'Only active technicians receive maintenance assignments');
END;

-- =====================================================================
-- BR33  A device request must use the site where the device sits.
-- =====================================================================

CREATE TRIGGER service_request_device_site_must_match
BEFORE INSERT ON SERVICE_REQUEST
WHEN NEW.DeviceID IS NOT NULL
 AND (
     SELECT o.SiteID
     FROM INSTALLED_DEVICE AS d
     JOIN INSTALLATION AS i ON i.InstallationID = d.InstallationID
     JOIN SALES_ORDER  AS o ON o.OrderID = i.OrderID
     WHERE d.DeviceID = NEW.DeviceID
 ) <> NEW.SiteID
BEGIN
    SELECT RAISE(ABORT, 'A device request must use the site where the device is installed');
END;

CREATE TRIGGER service_request_site_change_must_match_device
BEFORE UPDATE OF SiteID, DeviceID ON SERVICE_REQUEST
WHEN NEW.DeviceID IS NOT NULL
 AND (
     SELECT o.SiteID
     FROM INSTALLED_DEVICE AS d
     JOIN INSTALLATION AS i ON i.InstallationID = d.InstallationID
     JOIN SALES_ORDER  AS o ON o.OrderID = i.OrderID
     WHERE d.DeviceID = NEW.DeviceID
 ) <> NEW.SiteID
BEGIN
    SELECT RAISE(ABORT, 'A device request must use the site where the device is installed');
END;

-- =====================================================================
-- SERVICE REQUEST AND MAINTENANCE RULES
-- =====================================================================

-- New requests begin Open.
CREATE TRIGGER service_request_starts_open
BEFORE INSERT ON SERVICE_REQUEST
WHEN NEW.RequestStatus <> 'Open'
BEGIN
    SELECT RAISE(ABORT, 'A new service request must start as Open');
END;

-- Request lifecycle: Open -> InProgress -> Resolved,
-- with cancellation allowed from Open or InProgress.
CREATE TRIGGER service_request_status_guard
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> NEW.RequestStatus
 AND NOT (
        (OLD.RequestStatus = 'Open'
         AND NEW.RequestStatus IN ('InProgress', 'Cancelled'))
     OR (OLD.RequestStatus = 'InProgress'
         AND NEW.RequestStatus IN ('Resolved', 'Cancelled'))
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid service request status change');
END;

-- New visits must be Scheduled and belong to an active request.
CREATE TRIGGER maintenance_visit_starts_scheduled
BEFORE INSERT ON MAINTENANCE_VISIT
WHEN NEW.VisitStatus <> 'Scheduled'
  OR NEW.CompletedAt IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'A new maintenance visit must start as Scheduled');
END;

CREATE TRIGGER maintenance_visit_requires_active_request
BEFORE INSERT ON MAINTENANCE_VISIT
WHEN (
    SELECT RequestStatus
    FROM SERVICE_REQUEST
    WHERE RequestID = NEW.RequestID
) NOT IN ('Open', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'A visit requires an Open or InProgress request');
END;

CREATE TRIGGER maintenance_visit_update_requires_active_request
BEFORE UPDATE OF RequestID, ScheduledAt ON MAINTENANCE_VISIT
WHEN (
    SELECT RequestStatus
    FROM SERVICE_REQUEST
    WHERE RequestID = NEW.RequestID
) NOT IN ('Open', 'InProgress')
BEGIN
    SELECT RAISE(ABORT, 'A visit requires an Open or InProgress request');
END;

-- Visit lifecycle: Scheduled -> InProgress -> Completed.
-- A Scheduled visit may also be Cancelled.
CREATE TRIGGER maintenance_visit_status_guard
BEFORE UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus <> NEW.VisitStatus
 AND NOT (
        (OLD.VisitStatus = 'Scheduled'
         AND NEW.VisitStatus IN ('InProgress', 'Cancelled'))
     OR (OLD.VisitStatus = 'InProgress'
         AND NEW.VisitStatus = 'Completed')
 )
BEGIN
    SELECT RAISE(ABORT, 'Invalid maintenance visit status change');
END;

-- Starting a visit requires at least one active technician and
-- exactly one Lead who is also an active technician.
CREATE TRIGGER maintenance_visit_start_requires_team
BEFORE UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus <> 'InProgress'
 AND NEW.VisitStatus = 'InProgress'
 AND (
     NOT EXISTS (
         SELECT 1
         FROM VISIT_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.VisitID = NEW.VisitID
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     )
     OR (
         SELECT COUNT(*)
         FROM VISIT_ASSIGNMENT AS a
         JOIN EMPLOYEE AS e ON e.EmployeeID = a.EmployeeID
         WHERE a.VisitID = NEW.VisitID
           AND a.AssignmentRole = 'Lead'
           AND e.JobRole = 'Technician'
           AND e.IsActive = 1
     ) <> 1
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Starting a visit requires an active technician and exactly one active technician Lead'
    );
END;

-- Starting the first visit advances its request to InProgress.
CREATE TRIGGER maintenance_visit_start_advances_request
AFTER UPDATE OF VisitStatus ON MAINTENANCE_VISIT
WHEN OLD.VisitStatus = 'Scheduled'
 AND NEW.VisitStatus = 'InProgress'
BEGIN
    UPDATE SERVICE_REQUEST
    SET RequestStatus = 'InProgress'
    WHERE RequestID = NEW.RequestID
      AND RequestStatus = 'Open';
END;

-- A request can only be resolved after a completed visit, with no
-- remaining Scheduled or InProgress visits.
CREATE TRIGGER request_resolution_requires_completed_work
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Resolved'
 AND NEW.RequestStatus = 'Resolved'
 AND (
     NOT EXISTS (
         SELECT 1
         FROM MAINTENANCE_VISIT
         WHERE RequestID = NEW.RequestID
           AND VisitStatus = 'Completed'
     )
     OR EXISTS (
         SELECT 1
         FROM MAINTENANCE_VISIT
         WHERE RequestID = NEW.RequestID
           AND VisitStatus IN ('Scheduled', 'InProgress')
     )
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Resolution requires completed work and no unfinished visits'
    );
END;

-- A request cannot be cancelled while any visit is InProgress.
CREATE TRIGGER request_cancellation_requires_no_active_visit
BEFORE UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Cancelled'
 AND NEW.RequestStatus = 'Cancelled'
 AND EXISTS (
     SELECT 1
     FROM MAINTENANCE_VISIT
     WHERE RequestID = NEW.RequestID
       AND VisitStatus = 'InProgress'
 )
BEGIN
    SELECT RAISE(ABORT, 'Cannot cancel a request during an InProgress visit');
END;

-- Cancel any remaining Scheduled visits when their request is cancelled.
CREATE TRIGGER request_cancellation_cancels_scheduled_visits
AFTER UPDATE OF RequestStatus ON SERVICE_REQUEST
WHEN OLD.RequestStatus <> 'Cancelled'
 AND NEW.RequestStatus = 'Cancelled'
BEGIN
    UPDATE MAINTENANCE_VISIT
    SET VisitStatus = 'Cancelled'
    WHERE RequestID = NEW.RequestID
      AND VisitStatus = 'Scheduled';
END;

-- BR43: Reject invalid or future visit completion timestamps.
CREATE TRIGGER maintenance_visit_completed_at_must_be_valid
BEFORE UPDATE OF VisitStatus, CompletedAt ON MAINTENANCE_VISIT
WHEN NEW.CompletedAt IS NOT NULL
 AND (
     datetime(NEW.CompletedAt) IS NULL
     OR datetime(NEW.CompletedAt) > datetime('now', 'localtime')
 )
BEGIN
    SELECT RAISE(
        ABORT,
        'Completion time must be valid and not in the future'
    );
END;

-- =====================================================================
-- BR41  Referenced history cannot be deleted.
-- =====================================================================

CREATE TRIGGER customer_delete_blocked_by_sites
BEFORE DELETE ON CUSTOMER
WHEN EXISTS (SELECT 1 FROM SITE WHERE CustomerID = OLD.CustomerID)
BEGIN
    SELECT RAISE(ABORT, 'A customer with sites cannot be deleted');
END;

CREATE TRIGGER site_delete_blocked_by_history
BEFORE DELETE ON SITE
WHEN EXISTS (SELECT 1 FROM SALES_ORDER     WHERE SiteID = OLD.SiteID)
  OR EXISTS (SELECT 1 FROM SERVICE_REQUEST WHERE SiteID = OLD.SiteID)
BEGIN
    SELECT RAISE(ABORT, 'A site with order or service history cannot be deleted');
END;

CREATE TRIGGER sales_order_delete_blocked_by_history
BEFORE DELETE ON SALES_ORDER
WHEN EXISTS (SELECT 1 FROM ORDER_ITEM   WHERE OrderID = OLD.OrderID)
  OR EXISTS (SELECT 1 FROM INSTALLATION WHERE OrderID = OLD.OrderID)
BEGIN
    SELECT RAISE(ABORT, 'An order with items or installations cannot be deleted');
END;

CREATE TRIGGER order_item_delete_blocked_by_devices
BEFORE DELETE ON ORDER_ITEM
WHEN EXISTS (SELECT 1 FROM INSTALLED_DEVICE WHERE OrderItemID = OLD.OrderItemID)
BEGIN
    SELECT RAISE(ABORT, 'An item with device records cannot be deleted');
END;

CREATE TRIGGER installation_delete_blocked_by_history
BEFORE DELETE ON INSTALLATION
WHEN EXISTS (SELECT 1 FROM INSTALLED_DEVICE        WHERE InstallationID = OLD.InstallationID)
  OR EXISTS (SELECT 1 FROM INSTALLATION_ASSIGNMENT WHERE InstallationID = OLD.InstallationID)
BEGIN
    SELECT RAISE(ABORT, 'An installation with devices or assignments cannot be deleted');
END;

CREATE TRIGGER service_request_delete_blocked_by_visits
BEFORE DELETE ON SERVICE_REQUEST
WHEN EXISTS (SELECT 1 FROM MAINTENANCE_VISIT WHERE RequestID = OLD.RequestID)
BEGIN
    SELECT RAISE(ABORT, 'A request with visits cannot be deleted');
END;

CREATE TRIGGER maintenance_visit_delete_blocked_by_assignments
BEFORE DELETE ON MAINTENANCE_VISIT
WHEN EXISTS (SELECT 1 FROM VISIT_ASSIGNMENT WHERE VisitID = OLD.VisitID)
BEGIN
    SELECT RAISE(ABORT, 'A visit with assignments cannot be deleted');
END;

CREATE TRIGGER product_delete_blocked_by_items
BEFORE DELETE ON PRODUCT
WHEN EXISTS (SELECT 1 FROM ORDER_ITEM WHERE ProductID = OLD.ProductID)
BEGIN
    SELECT RAISE(ABORT, 'A product used in orders cannot be deleted');
END;

CREATE TRIGGER employee_delete_blocked_by_assignments
BEFORE DELETE ON EMPLOYEE
WHEN EXISTS (SELECT 1 FROM INSTALLATION_ASSIGNMENT WHERE EmployeeID = OLD.EmployeeID)
  OR EXISTS (SELECT 1 FROM VISIT_ASSIGNMENT        WHERE EmployeeID = OLD.EmployeeID)
BEGIN
    SELECT RAISE(ABORT, 'An employee with assignments cannot be deleted');
END;

CREATE TRIGGER supplier_delete_blocked_by_products
BEFORE DELETE ON SUPPLIER
WHEN EXISTS (SELECT 1 FROM SUPPLIER_PRODUCT WHERE SupplierID = OLD.SupplierID)
BEGIN
    SELECT RAISE(ABORT, 'A supplier linked to products cannot be deleted');
END;
