import math
import sqlite3
import tkinter as tk
from pathlib import Path
from tkinter import messagebox, ttk


BASE_DIR = Path(__file__).resolve().parent
DATABASE_PATH = BASE_DIR / "security_solutions.db"

BG_TOP = "#0A1221"
BG_BOTTOM = "#111D34"
PANEL = "#172741"
PANEL_INNER = "#1B2E49"
BORDER = "#3B628B"
TEXT = "#EDF5FF"
MUTED = "#A9BCD3"
ACCENT = "#62D7E8"
ACCENT_2 = "#9D8CFF"
SUCCESS = "#69E6B0"
ERROR = "#FF8295"


class CustomerApp:
    def __init__(self, root):
        self.root = root
        self.root.title("Security Solutions | Customer Studio")
        self.root.geometry("980x720")
        self.root.minsize(820, 620)
        self.root.configure(bg=BG_TOP)

        self.phase = 0.0
        self.particles = []
        self._configure_styles()
        self._build_background()
        self._build_interface()
        self._update_customer_count()
        self._animate_background()
        self._fade_in()
        self.name_entry.focus_set()

    def _configure_styles(self):
        style = ttk.Style(self.root)
        try:
            style.theme_use("clam")
        except tk.TclError:
            pass

        style.configure(
            "Glass.TEntry",
            fieldbackground="#101D31",
            background="#101D31",
            foreground=TEXT,
            insertcolor=TEXT,
            bordercolor="#395675",
            lightcolor="#395675",
            darkcolor="#395675",
            padding=(12, 10),
        )
        style.map(
            "Glass.TEntry",
            bordercolor=[("focus", ACCENT)],
            lightcolor=[("focus", ACCENT)],
            darkcolor=[("focus", ACCENT)],
        )

        style.configure(
            "Glass.TCombobox",
            fieldbackground="#101D31",
            background="#243B5B",
            foreground=TEXT,
            arrowcolor=ACCENT,
            bordercolor="#395675",
            lightcolor="#395675",
            darkcolor="#395675",
            padding=(10, 9),
        )
        style.map(
            "Glass.TCombobox",
            fieldbackground=[("readonly", "#101D31")],
            foreground=[("readonly", TEXT)],
            bordercolor=[("focus", ACCENT)],
        )

        style.configure(
            "Glass.TButton",
            background="#2D7188",
            foreground="#FFFFFF",
            borderwidth=0,
            focusthickness=0,
            padding=(18, 12),
            font=("Segoe UI", 10, "bold"),
        )
        style.map(
            "Glass.TButton",
            background=[
                ("disabled", "#31445A"),
                ("pressed", "#25596F"),
                ("active", "#388CA4"),
            ],
            foreground=[("disabled", "#8292A6")],
        )

    def _build_background(self):
        self.canvas = tk.Canvas(
            self.root,
            highlightthickness=0,
            bd=0,
            bg=BG_TOP,
        )
        self.canvas.place(x=0, y=0, relwidth=1, relheight=1)

        self.root.bind("<​Configure>", self._draw_gradient)

    def _draw_gradient(self, _event=None):
        if not self.canvas.winfo_exists():
            return

        width = max(self.root.winfo_width(), 1)
        height = max(self.root.winfo_height(), 1)
        self.canvas.delete("gradient")

        top = (10, 18, 33)
        bottom = (17, 29, 52)
        step = 8

        for y in range(0, height, step):
            ratio = y / max(height - 1, 1)
            color = tuple(
                int(top[i] + (bottom[i] - top[i]) * ratio)
                for i in range(3)
            )
            hex_color = "#{:02x}{:02x}{:02x}".format(*color)
            self.canvas.create_rectangle(
                0,
                y,
                width,
                y + step,
                fill=hex_color,
                outline=hex_color,
                tags="gradient",
            )

        self.canvas.tag_lower("gradient")

        self.canvas.create_oval(
            width - 340,
            -150,
            width + 80,
            270,
            outline="#1B3B5E",
            width=2,
            tags="gradient",
        )
        self.canvas.create_oval(
            width - 285,
            -95,
            width + 25,
            215,
            outline="#203D63",
            width=1,
            tags="gradient",
        )
        self.canvas.create_oval(
            -170,
            height - 240,
            220,
            height + 150,
            outline="#1D385B",
            width=2,
            tags="gradient",
        )

    def _build_interface(self):
        self.shell = tk.Frame(self.root, bg=BORDER, padx=1, pady=1)
        self.shell.place(relx=0.5, rely=0.51, anchor="center", width=690, height=590)

        self.panel = tk.Frame(self.shell, bg=PANEL)
        self.panel.pack(fill="both", expand=True)

        header = tk.Frame(self.panel, bg=PANEL)
        header.pack(fill="x", padx=34, pady=(27, 10))

        brand = tk.Frame(header, bg=PANEL)
        brand.pack(side="left")

        badge = tk.Canvas(
            brand,
            width=42,
            height=42,
            bg=PANEL,
            highlightthickness=0,
        )
        badge.pack(side="left", padx=(0, 12))
        badge.create_oval(3, 3, 39, 39, fill="#244C69", outline=ACCENT, width=1)
        badge.create_text(
            21,
            21,
            text="SS",
            fill=TEXT,
            font=("Segoe UI", 10, "bold"),
        )

        brand_text = tk.Frame(brand, bg=PANEL)
        brand_text.pack(side="left")
        tk.Label(
            brand_text,
            text="SECURITY SOLUTIONS",
            bg=PANEL,
            fg=TEXT,
            font=("Segoe UI", 10, "bold"),
        ).pack(anchor="w")
        tk.Label(
            brand_text,
            text="COMPANY MANAGEMENT SYSTEM",
            bg=PANEL,
            fg=MUTED,
            font=("Segoe UI", 8),
        ).pack(anchor="w", pady=(2, 0))

        self.count_badge = tk.Label(
            header,
            text="0 CUSTOMERS",
            bg="#21364F",
            fg=ACCENT,
            padx=12,
            pady=7,
            font=("Segoe UI", 8, "bold"),
        )
        self.count_badge.pack(side="right", pady=5)

        divider = tk.Frame(self.panel, bg="#2D4663", height=1)
        divider.pack(fill="x", padx=34, pady=(8, 20))

        content = tk.Frame(self.panel, bg=PANEL)
        content.pack(fill="both", expand=True, padx=42)

        tk.Label(
            content,
            text="Customer workspace",
            bg=PANEL,
            fg=ACCENT,
            font=("Segoe UI", 9, "bold"),
        ).pack(anchor="w")

        tk.Label(
            content,
            text="Add a customer",
            bg=PANEL,
            fg=TEXT,
            font=("Segoe UI", 25, "bold"),
        ).pack(anchor="w", pady=(5, 4))

        tk.Label(
            content,
            text="Create a customer record in the project database.",
            bg=PANEL,
            fg=MUTED,
            font=("Segoe UI", 10),
        ).pack(anchor="w", pady=(0, 20))

        form_border = tk.Frame(content, bg="#2A4563", padx=1, pady=1)
        form_border.pack(fill="x")

        form = tk.Frame(form_border, bg=PANEL_INNER, padx=22, pady=19)
        form.pack(fill="x")

        self.name_entry = self._make_field(
            form,
            "CUSTOMER NAME *",
            row=0,
        )

        tk.Label(
            form,
            text="CUSTOMER TYPE *",
            bg=PANEL_INNER,
            fg=MUTED,
            font=("Segoe UI", 8, "bold"),
        ).grid(row=2, column=0, sticky="w", pady=(15, 7))

        self.type_var = tk.StringVar(value="Individual")
        self.type_box = ttk.Combobox(
            form,
            textvariable=self.type_var,
            values=("Individual", "Organization"),
            state="readonly",
            style="Glass.TCombobox",
        )
        self.type_box.grid(row=3, column=0, sticky="ew")
        self.type_box.bind("<<ComboboxSelected>>", self._validate_form)

        self.phone_entry = self._make_field(
            form,
            "PHONE *",
            row=4,
        )
        self.email_entry = self._make_field(
            form,
            "EMAIL (OPTIONAL)",
            row=6,
        )

        form.columnconfigure(0, weight=1)

        actions = tk.Frame(content, bg=PANEL)
        actions.pack(fill="x", pady=(18, 8))

        self.add_button = ttk.Button(
            actions,
            text="Add customer",
            style="Glass.TButton",
            command=self.add_customer,
            state="disabled",
        )
        self.add_button.pack(side="left")

        self.status_label = tk.Label(
            actions,
            text="Fill in the required fields to continue.",
            bg=PANEL,
            fg=MUTED,
            font=("Segoe UI", 9),
            anchor="w",
        )
        self.status_label.pack(side="left", padx=(15, 0))

        footer = tk.Frame(self.panel, bg=PANEL)
        footer.pack(fill="x", padx=34, pady=(10, 22))

        tk.Frame(footer, bg="#2D4663", height=1).pack(fill="x", pady=(0, 13))
        tk.Label(
            footer,
            text="CUSTOMER TABLE  •  CREATE OPERATION",
            bg=PANEL,
            fg="#8FA7C1",
            font=("Segoe UI", 8, "bold"),
        ).pack(anchor="w")

        for entry in (self.name_entry, self.phone_entry, self.email_entry):
            entry.bind("<​KeyRelease>", self._validate_form)
            entry.bind("<​Return>", self._submit_if_valid)

        self.add_button.bind("<​Enter>", self._button_hover)
        self.add_button.bind("<​Leave>", self._button_leave)

    def _make_field(self, parent, label_text, row):
        tk.Label(
            parent,
            text=label_text,
            bg=PANEL_INNER,
            fg=MUTED,
            font=("Segoe UI", 8, "bold"),
        ).grid(row=row, column=0, sticky="w", pady=(0, 7))

        entry = ttk.Entry(parent, style="Glass.TEntry")
        entry.grid(row=row + 1, column=0, sticky="ew")
        return entry

    def _validate_form(self, _event=None):
        valid = (
            bool(self.name_entry.get().strip())
            and bool(self.phone_entry.get().strip())
            and self.type_var.get() in ("Individual", "Organization")
        )

        self.add_button.configure(
            state="normal" if valid else "disabled"
        )

        if valid:
            self.status_label.configure(
                text="Ready to create customer.",
                fg=ACCENT,
            )
        else:
            self.status_label.configure(
                text="Customer name and phone are required.",
                fg=MUTED,
            )

    def _submit_if_valid(self, _event=None):
        if str(self.add_button["state"]) != "disabled":
            self.add_customer()

    def _button_hover(self, _event=None):
        if str(self.add_button["state"]) != "disabled":
            self.add_button.configure(style="Glass.TButton")

    def _button_leave(self, _event=None):
        self.add_button.configure(style="Glass.TButton")

    def _set_status(self, text, color=MUTED):
        self.status_label.configure(text=text, fg=color)

    def _update_customer_count(self):
        if not DATABASE_PATH.is_file():
            self.count_badge.configure(text="DATABASE NOT INITIALIZED")
            return

        try:
            with sqlite3.connect(DATABASE_PATH) as connection:
                count = connection.execute(
                    "SELECT COUNT(*) FROM CUSTOMER"
                ).fetchone()[0]
            self.count_badge.configure(text=f"{count} CUSTOMERS")
        except sqlite3.Error:
            self.count_badge.configure(text="DATABASE ERROR")

    def add_customer(self):
        customer_name = self.name_entry.get().strip()
        customer_type = self.type_var.get()
        phone = self.phone_entry.get().strip()
        email = self.email_entry.get().strip()

        if not customer_name or not phone:
            self._set_status("Customer name and phone are required.", ERROR)
            return

        if customer_type not in ("Individual", "Organization"):
            self._set_status("Choose a valid customer type.", ERROR)
            return

        if not DATABASE_PATH.is_file():
            messagebox.showerror(
                "Database not found",
                "Initialize security_solutions.db using the README instructions.",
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
                        email or None,
                    ),
                )
                customer_id = cursor.lastrowid

        except sqlite3.Error as error:
            self._set_status("Could not save customer.", ERROR)
            messagebox.showerror(
                "Database error",
                f"Could not save the customer:\n{error}",
            )
            return

        self._set_status(
            f"Customer created successfully — ID {customer_id}.",
            SUCCESS,
        )
        self._update_customer_count()

        for entry in (self.name_entry, self.phone_entry, self.email_entry):
            entry.delete(0, tk.END)

        self.type_var.set("Individual")
        self.add_button.configure(state="disabled")
        self.name_entry.focus_set()

    def _animate_background(self):
        if not self.root.winfo_exists():
            return

        width = max(self.root.winfo_width(), 1)
        height = max(self.root.winfo_height(), 1)
        self.phase += 0.035

        # Slowly drift the decorative glow rings to create a soft motion effect.
        self.canvas.delete("motion")
        offset = math.sin(self.phase) * 13
        self.canvas.create_oval(
            width - 320 + offset,
            -120,
            width + 40 + offset,
            240,
            outline="#244565",
            width=2,
            tags="motion",
        )
        self.canvas.create_oval(
            width - 270 + offset,
            -70,
            width - 10 + offset,
            190,
            outline="#1B3858",
            width=1,
            tags="motion",
        )

        self.root.after(70, self._animate_background)

    def _fade_in(self):
        try:
            current = float(self.root.attributes("-alpha"))
            if current < 1.0:
                self.root.attributes("-alpha", min(current + 0.08, 1.0))
                self.root.after(18, self._fade_in)
        except (tk.TclError, ValueError):
            pass


if __name__ == "__main__":
    root = tk.Tk()
    app = CustomerApp(root)
    root.mainloop()
