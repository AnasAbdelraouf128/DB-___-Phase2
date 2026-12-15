# Security Solutions Company Management System

A database implementation based on our Phase 1 ERD and business rules.

## Technology

- SQLite database
- Python GUI using tkinter and sqlite3

## Repository files

- `schema.sql`: tables, constraints, and selected triggers.
- `sample_data.sql`: fictional sample records.
- `app.py`: GUI for adding a customer.
- `.gitignore`: excludes local database files.

## Initialize the database

From the project folder in Git Bash, run:

```bash
python -c "import sqlite3, pathlib; c=sqlite3.connect('security_solutions.db'); c.executescript(pathlib.Path('schema.sql').read_text(encoding='utf-8')); c.close()"
```

This command is intended for a new, empty database. Do not run it again
against an existing initialized database.

To add fictional sample data, run this once:

```bash
python -c "import sqlite3, pathlib; c=sqlite3.connect('security_solutions.db'); c.executescript(pathlib.Path('sample_data.sql').read_text(encoding='utf-8')); c.close()"
```

## Run the bonus GUI

```bash
python app.py
```

Enter a customer name, type, and phone. Email is optional. Click
**Add Customer** to insert the record into the CUSTOMER table.

## Foreign keys

SQLite foreign-key enforcement is enabled per connection. Any new
program connecting to this database must execute:

```sql
PRAGMA foreign_keys = ON;
```

## Important limitations

The schema implements basic table constraints and selected business
rules. It does not yet enforce all Phase 1 rules, including:

- Full permitted status transitions and automatic status updates.
- All order confirmation, completion, and cancellation conditions.
- Staff and lead requirements when starting work.
- All installation and visit scheduling and completion conditions.
- Request resolution and cancellation conditions.
- All protections for historical records and site ownership.
- All indirect updates that could invalidate device/order/site consistency.
- Validation that completion timestamps are not in the future.

These must be implemented and tested before claiming complete
enforcement of the Phase 1 business rules.
