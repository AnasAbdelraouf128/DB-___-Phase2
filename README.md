# Security Solutions Company Management System

A database implementation based on our Phase 1 ERD and business rules.

## Technology

- SQLite database
- Python GUI using tkinter and sqlite3

## Repository files

- `schema.sql`: tables, constraints, and business-rule triggers.
- `sample_data.sql`: fictional sample records.
- `app.py`: GUI for adding a customer.
- `tests.sql`: business-rule tests.
- `tests_expected.txt`: expected output of the tests.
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

## Run the tests

This needs the `sqlite3` command-line tool. From the project folder:

```bash
sqlite3 :memory: ".read tests.sql" > out.txt 2>&1
diff --strip-trailing-cr out.txt tests_expected.txt
```

No output from `diff` means the results match. The `Runtime error` lines in
the expected file are intentional: they show invalid changes being refused.
The expected file was generated with SQLite 3.45.1; other versions may word
the error lines slightly differently.

## Foreign keys

SQLite foreign-key enforcement is enabled per connection. Any new
program connecting to this database must execute:

```sql
PRAGMA foreign_keys = ON;
```

## Important limitations

The schema enforces most Phase 1 rules through constraints and triggers.
Known gaps:

- BR11: all items can still be removed from a Confirmed order before
  fulfilment starts.
- BR25: a device record can still be added to a Cancelled installation.
- BR33: before an installation is completed, its device can be re-linked to
  an order for another site while a service request still refers to it.
- BR41: a completed maintenance visit can be deleted once its assignments
  have been deleted.

The tests do not prove that there are no other gaps.
