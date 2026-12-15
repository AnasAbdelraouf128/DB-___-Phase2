import sqlite3
import tkinter as tk
from pathlib import Path
from tkinter import messagebox, ttk


BASE_DIR = Path(__file__).resolve().parent
DATABASE_PATH = BASE_DIR / "security_solutions.db"


def add_customer():
    customer_name = name_entry.get().strip()
    customer_type = type_var.get()
    phone = phone_entry.get().strip()
    email = email_entry.get().strip()

    if not customer_name or not phone:
        messagebox.showerror(
            "Missing information",
            "Customer name and phone are required.",
        )
        return

    if customer_type not in ("Individual", "Organization"):
        messagebox.showerror(
            "Invalid customer type",
            "Choose Individual or Organization.",
        )
        return

    if not DATABASE_PATH.is_file():
        messagebox.showerror(
            "Database not found",
            "Initialize the database first using the instructions in README.md.",
        )
        return

    try:
        with sqlite3.connect(DATABASE_PATH) as connection:
            connection.execute("PRAGMA foreign_keys = ON")

            cursor = connection.execute(
                """
                INSERT INTO CUSTOMER (
                    CustomerName,
                    CustomerType,
                    Phone,
                    Email
                )
                VALUES (?, ?, ?, ?)
                """,
                (
                    customer_name,
                    customer_type,
                    phone,
                    email if email else None,
                ),
            )

            customer_id = cursor.lastrowid

    except sqlite3.Error as error:
        messagebox.showerror(
            "Database error",
            f"Could not save the customer:\n{error}",
        )
        return

    messagebox.showinfo(
        "Customer saved",
        f"Customer added successfully. Customer ID: {customer_id}",
    )

    name_entry.delete(0, tk.END)
    phone_entry.delete(0, tk.END)
    email_entry.delete(0, tk.END)
    type_var.set("Individual")
    name_entry.focus()


root = tk.Tk()
root.title("Security Solutions - Add Customer")
root.resizable(False, False)

frame = ttk.Frame(root, padding=20)
frame.grid(row=0, column=0, sticky="nsew")

ttk.Label(
    frame,
    text="Add a Customer",
    font=("Arial", 16, "bold"),
).grid(row=0, column=0, columnspan=2, pady=(0, 15))

ttk.Label(frame, text="Customer name *").grid(
    row=1, column=0, sticky="w", pady=5
)
name_entry = ttk.Entry(frame, width=35)
name_entry.grid(row=1, column=1, pady=5)

ttk.Label(frame, text="Customer type *").grid(
    row=2, column=0, sticky="w", pady=5
)
type_var = tk.StringVar(value="Individual")
type_box = ttk.Combobox(
    frame,
    textvariable=type_var,
    values=("Individual", "Organization"),
    state="readonly",
    width=32,
)
type_box.grid(row=2, column=1, pady=5)

ttk.Label(frame, text="Phone *").grid(
    row=3, column=0, sticky="w", pady=5
)
phone_entry = ttk.Entry(frame, width=35)
phone_entry.grid(row=3, column=1, pady=5)

ttk.Label(frame, text="Email").grid(
    row=4, column=0, sticky="w", pady=5
)
email_entry = ttk.Entry(frame, width=35)
email_entry.grid(row=4, column=1, pady=5)

ttk.Button(
    frame,
    text="Add Customer",
    command=add_customer,
).grid(row=5, column=0, columnspan=2, pady=(15, 0))

name_entry.focus()
root.mainloop()
