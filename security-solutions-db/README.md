# Security Solutions Company Management System

A relational database and desktop management application for a security-systems
integrator: customers, sites, product orders, installations, installed devices,
service requests and maintenance visits.

Phase 1 delivered the ERD and the business rules. Phase 2 delivers the SQL
implementation — tables, constraints, indexes, triggers, sample data — plus a
Tkinter GUI and a business-rule test suite.

| Item | Value |
|:--|:--|
| Database engine | SQLite 3 |
| Language | Python 3.8+ |
| GUI toolkit | Tkinter / ttk (developed against Tk 8.6.17) |
| Entities | 14 |
| Triggers | 62 |
| Indexes | 10 |
| Business rules | BR01–BR44 |
| Test blocks | 67 (60 refusals, 7 controls) |

## Repository layout

```
security-solutions-db/
├── app.py            # Tkinter GUI: add customer, monitor, delete
├── schema.sql        # 14 tables, 10 indexes, 62 triggers
├── sample_data.sql   # fictional seed rows for every table
├── tests.sql         # 67 business-rule test blocks
├── README.md         # this file
└── .gitignore        # excludes *.db and local artefacts
```

`security_solutions.db` is generated locally and is never committed.

## Quick start

Run every command from inside `security-solutions-db/`.

**1. Create the database and load the schema.**

```bash
python -c "import sqlite3, pathlib; c=sqlite3.connect('security_solutions.db'); c.executescript(pathlib.Path('schema.sql').read_text(encoding='utf-8')); c.close()"
```

**2. Load the sample data (once, on a fresh database).**

```bash
python -c "import sqlite3, pathlib; c=sqlite3.connect('security_solutions.db'); c.executescript(pathlib.Path('sample_data.sql').read_text(encoding='utf-8')); c.close()"
```

**3. Confirm the schema loaded.**

```bash
python -c "import sqlite3,pathlib; c=sqlite3.connect(':memory:'); c.executescript(pathlib.Path('schema.sql').read_text(encoding='utf-8')); print('tables:', c.execute(\"SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'\").fetchone()[0]); print('triggers:', c.execute(\"SELECT COUNT(*) FROM sqlite_master WHERE type='trigger'\").fetchone()[0])"
```

Expected output:

```
tables: 14
triggers: 62
```

**4. Run the GUI.**

```bash
python app.py
```

**5. Run the business-rule tests.**

```bash
sqlite3 :memory: ".read tests.sql"
```

Both `schema.sql` and `sample_data.sql` are loaded into an in-memory database by
the first two lines of `tests.sql`, so the test run never touches
`security_solutions.db`.

## Data model

Fourteen tables, in dependency order. Every foreign key is declared inline, and
every enumerated column is constrained by a `CHECK` against its permitted value
list (BR42).

### CUSTOMER

| Column | Type | Constraints |
|:--|:--|:--|
| CustomerID | INTEGER | PRIMARY KEY |
| CustomerName | TEXT | NOT NULL |
| CustomerType | TEXT | NOT NULL, CHECK IN ('Individual', 'Organization') |
| Phone | TEXT | NOT NULL |
| Email | TEXT | nullable |

### SITE

| Column | Type | Constraints |
|:--|:--|:--|
| SiteID | INTEGER | PRIMARY KEY |
| CustomerID | INTEGER | NOT NULL, REFERENCES CUSTOMER |
| SiteName | TEXT | NOT NULL |
| Address | TEXT | NOT NULL |
| SiteType | TEXT | NOT NULL, CHECK IN ('Residential', 'Office', 'Retail', 'Warehouse', 'Other') |

### PRODUCT

| Column | Type | Constraints |
|:--|:--|:--|
| ProductID | INTEGER | PRIMARY KEY |
| ProductCode | TEXT | NOT NULL, UNIQUE |
| ProductName | TEXT | NOT NULL |
| Category | TEXT | NOT NULL, CHECK IN ('Camera', 'Recorder', 'Alarm', 'AccessControl', 'Other') |
| Brand | TEXT | NOT NULL |
| ModelNumber | TEXT | NOT NULL |
| ListPrice | REAL | NOT NULL, CHECK >= 0 |
| IsActive | INTEGER | NOT NULL, CHECK IN (0, 1) |

### SUPPLIER

| Column | Type | Constraints |
|:--|:--|:--|
| SupplierID | INTEGER | PRIMARY KEY |
| SupplierName | TEXT | NOT NULL |
| Phone | TEXT | NOT NULL |
| Email | TEXT | nullable |
| Address | TEXT | NOT NULL |

### SUPPLIER_PRODUCT

| Column | Type | Constraints |
|:--|:--|:--|
| SupplierID | INTEGER | NOT NULL, REFERENCES SUPPLIER |
| ProductID | INTEGER | NOT NULL, REFERENCES PRODUCT |
| QuotedUnitCost | REAL | NOT NULL, CHECK >= 0 |

Primary key is the composite `(SupplierID, ProductID)`, which makes each
supplier-product pair appear at most once (BR08).

### EMPLOYEE

| Column | Type | Constraints |
|:--|:--|:--|
| EmployeeID | INTEGER | PRIMARY KEY |
| EmployeeName | TEXT | NOT NULL |
| Phone | TEXT | NOT NULL |
| JobRole | TEXT | NOT NULL, CHECK IN ('Technician', 'Sales', 'Manager') |
| IsActive | INTEGER | NOT NULL, CHECK IN (0, 1) |

### SALES_ORDER

| Column | Type | Constraints |
|:--|:--|:--|
| OrderID | INTEGER | PRIMARY KEY |
| SiteID | INTEGER | NOT NULL, REFERENCES SITE |
| OrderStatus | TEXT | NOT NULL, CHECK IN ('Draft', 'Confirmed', 'InProgress', 'Completed', 'Cancelled') |
| Notes | TEXT | nullable |

### ORDER_ITEM

| Column | Type | Constraints |
|:--|:--|:--|
| OrderItemID | INTEGER | PRIMARY KEY |
| OrderID | INTEGER | NOT NULL, REFERENCES SALES_ORDER |
| ProductID | INTEGER | NOT NULL, REFERENCES PRODUCT |
| Quantity | INTEGER | NOT NULL, CHECK > 0 |
| UnitSellingPrice | REAL | NOT NULL, CHECK >= 0 |

`UNIQUE (OrderID, ProductID)` keeps each product to one line per order (BR13).
`UnitSellingPrice` is stored on the line, so a later catalogue price change does
not rewrite an agreed price (BR15).

### INSTALLATION

| Column | Type | Constraints |
|:--|:--|:--|
| InstallationID | INTEGER | PRIMARY KEY |
| OrderID | INTEGER | NOT NULL, REFERENCES SALES_ORDER |
| ScheduledAt | TEXT | NOT NULL |
| CompletedAt | TEXT | nullable |
| InstallationStatus | TEXT | NOT NULL, CHECK IN ('Scheduled', 'InProgress', 'Completed', 'Cancelled') |
| Notes | TEXT | nullable |

Table-level `CHECK`: `CompletedAt` is required when the status is `Completed` and
must be `NULL` for every other status.

### INSTALLATION_ASSIGNMENT

| Column | Type | Constraints |
|:--|:--|:--|
| InstallationID | INTEGER | NOT NULL, REFERENCES INSTALLATION |
| EmployeeID | INTEGER | NOT NULL, REFERENCES EMPLOYEE |
| AssignmentRole | TEXT | NOT NULL, CHECK IN ('Lead', 'Supporting') |

Composite primary key `(InstallationID, EmployeeID)` prevents a double
assignment (BR23).

### INSTALLED_DEVICE

| Column | Type | Constraints |
|:--|:--|:--|
| DeviceID | INTEGER | PRIMARY KEY |
| OrderItemID | INTEGER | NOT NULL, REFERENCES ORDER_ITEM |
| InstallationID | INTEGER | NOT NULL, REFERENCES INSTALLATION |
| SerialNumber | TEXT | NOT NULL, UNIQUE |
| LocationDescription | TEXT | NOT NULL |
| DeviceStatus | TEXT | NOT NULL, CHECK IN ('Operational', 'Faulty', 'Decommissioned') |

### SERVICE_REQUEST

| Column | Type | Constraints |
|:--|:--|:--|
| RequestID | INTEGER | PRIMARY KEY |
| SiteID | INTEGER | NOT NULL, REFERENCES SITE |
| DeviceID | INTEGER | nullable, REFERENCES INSTALLED_DEVICE |
| IssueDescription | TEXT | NOT NULL |
| Priority | TEXT | NOT NULL, CHECK IN ('Low', 'Medium', 'High', 'Critical') |
| RequestStatus | TEXT | NOT NULL, CHECK IN ('Open', 'InProgress', 'Resolved', 'Cancelled') |

`DeviceID` is the only optional foreign key in the schema (BR40), which is what
lets a request be site-wide rather than device-specific (BR32).

### MAINTENANCE_VISIT

| Column | Type | Constraints |
|:--|:--|:--|
| VisitID | INTEGER | PRIMARY KEY |
| RequestID | INTEGER | NOT NULL, REFERENCES SERVICE_REQUEST |
| ScheduledAt | TEXT | NOT NULL |
| CompletedAt | TEXT | nullable |
| VisitStatus | TEXT | NOT NULL, CHECK IN ('Scheduled', 'InProgress', 'Completed', 'Cancelled') |
| WorkSummary | TEXT | nullable |

Table-level `CHECK`: a `Completed` visit requires both `CompletedAt` and a
non-empty `WorkSummary`; every other status requires `CompletedAt` to be `NULL`
(BR37).

### VISIT_ASSIGNMENT

| Column | Type | Constraints |
|:--|:--|:--|
| VisitID | INTEGER | NOT NULL, REFERENCES MAINTENANCE_VISIT |
| EmployeeID | INTEGER | NOT NULL, REFERENCES EMPLOYEE |
| AssignmentRole | TEXT | NOT NULL, CHECK IN ('Lead', 'Supporting') |

Composite primary key `(VisitID, EmployeeID)`.

## Relationships

| Parent | Child | Cardinality | Meaning |
|:--|:--|:--|:--|
| CUSTOMER | SITE | 1 : 0..* | owns |
| SITE | SALES_ORDER | 1 : 0..* | receives |
| SALES_ORDER | ORDER_ITEM | 1 : 0..* | contains |
| SITE | SERVICE_REQUEST | 1 : 0..* | raises |
| ORDER_ITEM | INSTALLED_DEVICE | 1 : 0..* | is realised as |
| SALES_ORDER | INSTALLATION | 1 : 0..* | is fulfilled by |
| SERVICE_REQUEST | MAINTENANCE_VISIT | 1 : 0..* | is addressed by |
| MAINTENANCE_VISIT | VISIT_ASSIGNMENT | 1 : 0..* | is staffed by |
| INSTALLATION | INSTALLATION_ASSIGNMENT | 1 : 0..* | is staffed by |
| PRODUCT | ORDER_ITEM | 1 : 0..* | appears on |
| PRODUCT | SUPPLIER_PRODUCT | 1 : 0..* | is sourced through |
| SUPPLIER | SUPPLIER_PRODUCT | 1 : 0..* | offers |
| EMPLOYEE | INSTALLATION_ASSIGNMENT | 1 : 0..* | works |
| EMPLOYEE | VISIT_ASSIGNMENT | 1 : 0..* | works |
| INSTALLED_DEVICE | SERVICE_REQUEST | 0..1 : 0..* | is the subject of |
| INSTALLATION | INSTALLED_DEVICE | 1 : 0..* | installs |

## Indexes

Ten indexes support the foreign-key joins and the lookups the GUI performs.

| Index | Table | Column |
|:--|:--|:--|
| idx_site_customer | SITE | CustomerID |
| idx_order_site | SALES_ORDER | SiteID |
| idx_item_order | ORDER_ITEM | OrderID |
| idx_item_product | ORDER_ITEM | ProductID |
| idx_installation_order | INSTALLATION | OrderID |
| idx_device_item | INSTALLED_DEVICE | OrderItemID |
| idx_device_installation | INSTALLED_DEVICE | InstallationID |
| idx_request_site | SERVICE_REQUEST | SiteID |
| idx_request_device | SERVICE_REQUEST | DeviceID |
| idx_visit_request | MAINTENANCE_VISIT | RequestID |

## Business rule enforcement

Every rule from Phase 1 is enforced by a table constraint, a trigger, or both.
The last column names the block in `tests.sql` that proves it.

| Rule | Statement | Enforced by | Test |
|:--|:--|:--|:--|
| BR01 | Unique CustomerID | PRIMARY KEY | — |
| BR02 | Customer has many sites, site has one customer | FK `SITE.CustomerID` NOT NULL | — |
| BR03 | Site has name, address, type | NOT NULL + CHECK on SITE | — |
| BR04 | Order concerns one site | FK `SALES_ORDER.SiteID` NOT NULL | — |
| BR05 | Site ownership frozen once history exists | `site_owner_locked_by_history` | 30, 31, 32 |
| BR06 | ProductID and ProductCode unique | PK + UNIQUE on PRODUCT | — |
| BR07 | Supplier-product many-to-many | SUPPLIER_PRODUCT | — |
| BR08 | Each supplier-product pair once | PK (SupplierID, ProductID) | — |
| BR09 | Prices and costs non-negative | CHECK >= 0 | — |
| BR10 | Inactive products cannot enter order items | `order_item_product_must_be_active`, `order_item_product_change_must_be_active` | 51, 52 |
| BR11 | Confirmation needs at least one item | `order_confirmation_requires_items` | 53 |
| BR12 | Item references one order and one product | FKs NOT NULL | — |
| BR13 | One line per product per order | UNIQUE (OrderID, ProductID) | — |
| BR14 | Quantity positive, price non-negative | CHECK > 0, CHECK >= 0 | — |
| BR15 | Agreed price preserved | `ORDER_ITEM.UnitSellingPrice` | — |
| BR16 | Installations only on Confirmed/InProgress orders | insert and update guards on INSTALLATION | 1, 2, 25 |
| BR17 | Fulfilment locks site, products, quantities, prices | lock triggers on SALES_ORDER and ORDER_ITEM | 3, 4, 5, 6, 55 |
| BR18 | Completion needs every unit and every installation | `order_completion_requires_full_fulfilment` | 7, 8 |
| BR19 | Cancellation needs no devices and no started work | `order_cancellation_*` | 9, 10 |
| BR20 | Installation belongs to one order | FK `INSTALLATION.OrderID` | — |
| BR21 | Starting needs a technician and exactly one lead | `installation_start_requires_team` | 11, 12 |
| BR22 | Only active technicians get assignments | assignment guards on both assignment tables | 56, 57, 58, 59 |
| BR23 | No double assignment | composite PKs | — |
| BR24 | Completed installation needs a device and CompletedAt | `installation_completion_requires_device` + CHECK | 13 |
| BR25 | Installation holding devices cannot be cancelled | `installation_cancel_blocked_by_devices` | 14 |
| BR26 | Unique serial, one item and one installation | UNIQUE + FKs | — |
| BR27 | Device item and installation share an order | `device_item_and_installation_must_share_order` and move guards | 15, 16, 60, 61 |
| BR28 | Device count cannot exceed quantity | `device_count_within_quantity`, quantity floor guard | 62, 63, 64 |
| BR29 | Device locked after installation completion | `device_locked_after_installation_completed` | 17 |
| BR30 | Decommission, never delete | `installed_device_delete_blocked` | 18, 29 |
| BR31 | Request belongs to one site | FK `SERVICE_REQUEST.SiteID` NOT NULL | — |
| BR32 | Request references zero or one device | nullable FK | — |
| BR33 | Device request uses the device's site | `request_device_site_must_match`, site-change guard | 33, 65, 66 |
| BR34 | Request has many visits | FK `MAINTENANCE_VISIT.RequestID` | — |
| BR35 | Visits only on Open/InProgress requests | `maintenance_visit_requires_active_request`, `maintenance_visit_update_requires_active_request` | 37, 38 |
| BR36 | Starting a visit needs a technician and one lead | `maintenance_visit_start_requires_team` | 40, 41, 42 |
| BR37 | Completed visit needs CompletedAt and WorkSummary | table CHECK | 67 |
| BR38 | Resolution needs completed work, no open visits | `request_resolution_requires_completed_work` | 44, 45 |
| BR39 | No cancellation during an active visit | `request_cancellation_requires_no_active_visit`, `request_cancellation_cancels_scheduled_visits` | 46, 47 |
| BR40 | Every FK resolves; only DeviceID optional | FK declarations | — |
| BR41 | Referenced history cannot be deleted | ten `*_delete_blocked_*` triggers | 18 |
| BR42 | Enumerations use defined values only | CHECK on every status, role, type, category, priority | — |
| BR43 | Completion timestamps required, absent early, never future | `maintenance_visit_completed_at_must_be_valid` and installation equivalents | 19, 20, 48, 49 |
| BR44 | Lifecycles follow permitted transitions | status guards on order, installation, request and visit | 21–26, 34–36, 39, 54 |

### Verified trigger names

These are the triggers whose names appear verbatim in `schema.sql`; the remaining
triggers follow the same `subject_action_condition` naming convention.

| Trigger | Rule |
|:--|:--|
| site_owner_locked_by_history | BR05 |
| order_item_product_must_be_active | BR10 |
| order_item_product_change_must_be_active | BR10 |
| order_confirmation_requires_items | BR11 |
| order_site_locked_when_devices_exist | BR33 |
| service_request_starts_open | BR44 |
| service_request_status_guard | BR44 |
| maintenance_visit_starts_scheduled | BR44 |
| maintenance_visit_requires_active_request | BR35 |
| maintenance_visit_update_requires_active_request | BR35 |
| maintenance_visit_status_guard | BR44 |
| maintenance_visit_start_requires_team | BR36 |
| maintenance_visit_start_advances_request | BR38 |
| request_resolution_requires_completed_work | BR38 |
| request_cancellation_requires_no_active_visit | BR39 |
| request_cancellation_cancels_scheduled_visits | BR39 |
| maintenance_visit_completed_at_must_be_valid | BR43 |
| customer_delete_blocked_by_sites | BR41 |
| site_delete_blocked_by_history | BR41 |
| sales_order_delete_blocked_by_history | BR41 |
| order_item_delete_blocked_by_devices | BR41 |
| installation_delete_blocked_by_history | BR41 |
| service_request_delete_blocked_by_visits | BR41 |
| maintenance_visit_delete_blocked_by_assignments | BR41 |
| product_delete_blocked_by_items | BR41 |
| employee_delete_blocked_by_assignments | BR41 |
| supplier_delete_blocked_by_products | BR41 |

Every trigger raises with `RAISE(ABORT, '<message>')`, so the refusal message
reaches the caller as the text of a `sqlite3.IntegrityError`. The GUI prints that
message unchanged rather than replacing it with a generic failure.

## Sample data

`sample_data.sql` seeds every table with two customers, two sites, two products,
one supplier, two employees, one order with one line item, one installation with
one lead, one installed device, two service requests and one maintenance visit.
It is wrapped in a single transaction and ends with `COMMIT`.

The seed is deliberately shaped so the test suite has something to violate: order
1 asks for two units but only one device exists, which is what makes block 8
(order completion) and block 62 (device ceiling) meaningful.

Loading it twice fails on the primary keys. To start over, delete
`security_solutions.db` and repeat steps 1 and 2.

## Test suite

`tests.sql` holds 67 blocks. Each block is one rule wrapped in `BEGIN` /
`ROLLBACK`, so blocks cannot contaminate each other and the in-memory database is
left as it was found.

- 60 blocks contain a line marked `-- must be refused` and must print a
  `Runtime error: ...` line.
- 7 blocks are controls (27, 28, 29, 32, 43, 47, 50) and must run silently apart
  from their `SELECT` result line.

Run it:

```bash
sqlite3 :memory: ".read tests.sql"
```

A correct run prints exactly 60 `Runtime error` lines and 7 `control NN: ...`
result lines. Any block that prints an error where none is expected, or stays
silent where a refusal is expected, is a regression.

The controls are the important half. They prove the triggers are not simply
blocking everything: a normal order still reaches `Completed` (27), a draft order
can still be filled and confirmed (28), a device can still be decommissioned (29),
a site with no history can still change owner (32), starting a visit still
advances its request (43), cancelling a request still cancels its scheduled
visits (47), and a request still reaches `Resolved` (50).

## The GUI

`app.py` is a single file with no third-party dependencies. It opens
`security_solutions.db` next to itself, resolved through
`Path(__file__).resolve().parent`, so it works from any working directory.

### Three tabs

**Add customer** (`Ctrl+1`) — name, type, phone and optional email. The submit
button stays disabled until name, phone and a valid type are present; `Enter` in
any field submits when valid. On success the header badge count updates and the
fields clear.

**Monitor** (`Ctrl+2`) — four KPI cards (tables, triggers, indexes, total rows),
per-table row counts with proportional bars, triggers per table, and the live
results of `PRAGMA integrity_check` and `PRAGMA foreign_key_check`. Auto-refresh
polls every 3 seconds while the tab is visible and can be paused; `F5` forces a
refresh. The monitor opens the database read-only through a `file:...?mode=ro`
URI, so watching it can never write.

**Delete** (`Ctrl+3`) — pick a table, optionally filter the row list by text, pick
a row, confirm, delete.

### How deletion works

Rows are addressed by `rowid`, not by a per-table `WHERE` clause. All 14 tables
are ordinary rowid tables, including the three with composite primary keys, so
`DELETE FROM "T" WHERE rowid = ?` is one code path for every table. The table name
is validated against the `TABLE_ORDER` tuple before it is interpolated, so nothing
from the combobox can reach the SQL text.

The connection enables `PRAGMA foreign_keys = ON` and the statement runs inside a
transaction. A refusal from any BR41 trigger rolls back and its message is shown
verbatim in the status line and in a warning dialog — for example
`Blocked: A site with order or service history cannot be deleted`. Nothing is
removed, and the row list re-renders unchanged.

### Interface architecture

Three points explain why the interface is built the way it is, and each one
corresponds to a failure that was actually observed on Tk 8.6.17.

**Clicks are delivered by real `tk.Button` widgets.** `GlassButton` draws its
rounded face on a `tk.Canvas` but places a `tk.Button` on top, inset past the
corner radius and sharing the face colour. `tk.Button` invokes its `command` from
the class binding on `<ButtonRelease-1>` — the same mechanism that makes typing
work in a `ttk.Entry` — so a Tk build that drops widget-level canvas clicks cannot
break the button. The canvas carries no bindings at all.

**`self._w` is never assigned.** `tkinter.Misc` uses `_w` for the widget's Tcl
path name. Overwriting it in a subclass produces
`_tkinter.TclError: invalid command name "..."` on the next event, which is what
crashed the earlier canvas-button implementation. No widget subclass in `app.py`
touches `_w`.

**Scroll geometry is polled, not event-driven.** `ScrollFrame.sync()` compares the
canvas width and the inner frame's requested height against cached values and only
then updates the window width and `scrollregion`. It is called from the animation
tick, so a scroll region cannot go stale when a Tk build fails to deliver a
`<Configure>` event.

Animation runs on a single `after(33, ...)` loop that advances the background orbs,
the divider shimmer, the accent bars, the badge pulse and the staggered text
reveal. Colour transitions are eased with `_lerp_color`, which converts to RGB,
interpolates and converts back.

### Palette

| Token | Value | Use |
|:--|:--|:--|
| PANEL | `#16263F` | main panel |
| PANEL_INNER | `#1A2C48` | inset surfaces |
| CARD | `#132239` | KPI cards |
| BORDER | `#33587F` | outer frame |
| TEXT | `#EDF5FF` | primary text |
| MUTED | `#A9BCD3` | secondary text |
| ACCENT | `#62D7E8` | primary accent |
| ACCENT_2 | `#9D8CFF` | secondary accent |
| SUCCESS | `#69E6B0` | success state |
| ERROR | `#FF8295` | failure state |
| FIELD_BG | `#0F1C2F` | input background |

### Debug output

`DEBUG_CLICKS = True` at the top of `app.py` binds `<Button-1>` at application
level and prints the widget class and path under the pointer. Every action also
logs: `[ui] click -> Add customer`, `[ui] tab -> 2`,
`[db] delete table=CUSTOMER rowid=3`, `[db] deleted 1 row(s) from CUSTOMER`. Set
the flag to `False` for a quiet run.

## Foreign keys

SQLite enforces foreign keys per connection, and the default is off. Every
connection in this project enables them explicitly:

```sql
PRAGMA foreign_keys = ON;
```

`schema.sql` and `sample_data.sql` both open with it, and both `app.py` write
paths execute it before their statement. Any new client must do the same, or
BR40 silently stops being enforced.

## Troubleshooting

**`_tkinter.TclError: invalid command name "..."`** — a widget subclass assigned
`self._w`. Remove the assignment; use a different attribute name.

**Buttons or tabs do not respond** — the click is being swallowed by a nested
widget, or the build is not delivering widget-level canvas bindings. Check the
console: with `DEBUG_CLICKS` on, a click that logs nothing never reached a widget,
and a click that logs `[ui] ignored (disabled)` reached a disabled button.

**`no such table: CUSTOMER`** — `schema.sql` was never executed against
`security_solutions.db`, or the file is in a different directory. The GUI resolves
the database next to `app.py`.

**`database is locked`** — another process holds a write transaction. Close the
`sqlite3` shell or the second GUI instance.

**The customer badge shows more rows than expected** — the badge reports
`COUNT(*)` over the live table, not the number of rows added in this session. To
return to the seeded level:

```sql
DELETE FROM CUSTOMER WHERE CustomerID > 2;
```

**A delete is refused** — that is BR41 working. The dialog names the trigger's
message. Delete the dependent rows first, or decommission instead of deleting.

**Tests print more or fewer than 60 errors** — compare block by block against the
`-- must be refused` markers. A missing error means a trigger was dropped; an
extra error means a control block broke.

## Verification checklist

1. `schema.sql` loads into an empty database: 14 tables, 62 triggers, 10 indexes.
2. `sample_data.sql` loads once without error and fails on a second load.
3. `sqlite3 :memory: ".read tests.sql"` prints 60 refusals and 7 control lines.
4. `python app.py` opens with the badge reading `2 CUSTOMERS`.
5. Adding a customer raises the badge and appears in the Delete tab list.
6. Monitor shows `integrity_check: ok` and `0 violation(s)`.
7. Deleting a customer with sites is refused with the BR41 message.
8. Deleting a customer with no sites succeeds and the badge drops.

## Scope notes

- The schema targets SQLite 3. Timestamps are stored as `TEXT` in
  `YYYY-MM-DD HH:MM:SS` form and compared with `datetime()`, which is why
  `'tomorrow'` and `'2099-01-01 00:00:00'` are both rejected (BR43).
- Terminal states are final in this version: a completed order, a completed
  installation and a cancelled request cannot be reopened (BR44).
- Deletion is blocked rather than cascaded wherever history would be lost (BR41).
  There are no `ON DELETE CASCADE` clauses in the schema.
- The GUI covers customer creation, database monitoring and row deletion. Order,
  installation, device and service-request data are managed through SQL, which is
  what the Phase 2 deliverable asks for.
