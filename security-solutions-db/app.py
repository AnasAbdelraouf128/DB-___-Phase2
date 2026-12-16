import math
import sqlite3
import tkinter as tk
from datetime import datetime
from pathlib import Path
from tkinter import messagebox, ttk


BASE_DIR = Path(__file__).resolve().parent
DATABASE_PATH = BASE_DIR / "security_solutions.db"

BG_TOP = (8, 14, 26)
BG_BOTTOM = (19, 31, 56)

PANEL = "#16263F"
PANEL_INNER = "#1A2C48"
CARD = "#132239"
BORDER = "#33587F"
TEXT = "#EDF5FF"
MUTED = "#A9BCD3"
ACCENT = "#62D7E8"
ACCENT_2 = "#9D8CFF"
SUCCESS = "#69E6B0"
ERROR = "#FF8295"
TRACK = "#22364F"
FIELD_BG = "#0F1C2F"
FIELD_BORDER = "#395675"
BADGE_BG = "#21364F"
BADGE_GLOW = "#2E6E8A"

TICK_MS = 33
REFRESH_MS = 3000
DEBUG_CLICKS = True

TABLE_ORDER = (
    "CUSTOMER",
    "SITE",
    "PRODUCT",
    "SUPPLIER",
    "SUPPLIER_PRODUCT",
    "EMPLOYEE",
    "SALES_ORDER",
    "ORDER_ITEM",
    "INSTALLATION",
    "INSTALLATION_ASSIGNMENT",
    "INSTALLED_DEVICE",
    "SERVICE_REQUEST",
    "MAINTENANCE_VISIT",
    "VISIT_ASSIGNMENT",
)

TABLE_LABELS = {
    "CUSTOMER": ("CustomerID", "CustomerName", "Phone"),
    "SITE": ("SiteID", "SiteName", "SiteType"),
    "PRODUCT": ("ProductID", "ProductCode", "ProductName"),
    "SUPPLIER": ("SupplierID", "SupplierName", "Phone"),
    "SUPPLIER_PRODUCT": ("SupplierID", "ProductID", "QuotedUnitCost"),
    "EMPLOYEE": ("EmployeeID", "EmployeeName", "JobRole"),
    "SALES_ORDER": ("OrderID", "SiteID", "OrderStatus"),
    "ORDER_ITEM": ("OrderItemID", "OrderID", "ProductID", "Quantity"),
    "INSTALLATION": ("InstallationID", "OrderID", "InstallationStatus"),
    "INSTALLATION_ASSIGNMENT": ("InstallationID", "EmployeeID",
                                "AssignmentRole"),
    "INSTALLED_DEVICE": ("DeviceID", "SerialNumber", "DeviceStatus"),
    "SERVICE_REQUEST": ("RequestID", "SiteID", "RequestStatus"),
    "MAINTENANCE_VISIT": ("VisitID", "RequestID", "VisitStatus"),
    "VISIT_ASSIGNMENT": ("VisitID", "EmployeeID", "AssignmentRole"),
}


def _clamp(value, low=0.0, high=1.0):
    return max(low, min(high, value))


def _hex_to_rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def _rgb_to_hex(rgb):
    return "#{:02x}{:02x}{:02x}".format(
        *(int(_clamp(c, 0, 255)) for c in rgb)
    )


def _lerp_color(start, end, t):
    t = _clamp(t)
    a = _hex_to_rgb(start) if isinstance(start, str) else start
    b = _hex_to_rgb(end) if isinstance(end, str) else end
    return _rgb_to_hex(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))


def _round_points(x, y, width, height, radius):
    x1, y1 = x, y
    x2, y2 = x + width, y + height
    r = min(radius, width / 2, height / 2)

    return [
        x1 + r, y1,
        x2 - r, y1,
        x2, y1,
        x2, y1 + r,
        x2, y2 - r,
        x2, y2,
        x2 - r, y2,
        x1 + r, y2,
        x1, y2,
        x1, y2 - r,
        x1, y1 + r,
        x1, y1,
    ]


def _safe_bind(widget, sequence, func):
    """Bind an event sequence, tolerating Tk builds that reject it."""
    try:
        widget.bind(sequence, func)
        return True
    except tk.TclError:
        return False


def _safe_bind_all(widget, sequence, func):
    try:
        widget.bind_all(sequence, func)
        return True
    except tk.TclError:
        return False


class ScrollFrame(tk.Frame):
    """A scrollable region whose geometry is polled, never event-driven."""

    def __init__(self, parent, height=232, bg=PANEL_INNER):
        super().__init__(parent, bg=bg)
        self.canvas = tk.Canvas(
            self, bg=bg, highlightthickness=0, bd=0, height=height
        )
        self.canvas.pack(side="left", fill="both", expand=True)

        self.bar = ttk.Scrollbar(
            self, orient="vertical", command=self.canvas.yview,
            style="Glass.Vertical.TScrollbar",
        )
        self.bar.pack(side="right", fill="y")
        self.canvas.configure(yscrollcommand=self.bar.set)

        self.inner = tk.Frame(self.canvas, bg=bg)
        self.window = self.canvas.create_window(
            (0, 0), window=self.inner, anchor="nw"
        )

        self._width = -1
        self._height = -1

    def sync(self):
        width = self.canvas.winfo_width()
        if width != self._width:
            self._width = width
            self.canvas.itemconfigure(self.window, width=max(width, 1))

        height = self.inner.winfo_reqheight()
        if height != self._height:
            self._height = height
            self.canvas.configure(
                scrollregion=(0, 0, max(width, 1), max(height, 1))
            )


class GlassButton(tk.Frame):
    """A glass button whose click is delivered by a real tk.Button.

    tk.Button invokes its command from the class binding on <ButtonRelease-1>,
    which is the same mechanism that makes typing work in a ttk.Entry. The
    canvas underneath only draws the rounded face; it carries no bindings, so a
    Tk build that drops widget-level canvas clicks cannot break the button. The
    button rectangle is inset past the corner radius and shares the face colour,
    so the rounded silhouette stays visible while the clickable area is a plain
    widget.
    """

    def __init__(self, parent, text, command, width=196, height=46,
                 base="#2D7188", hover="#3A93AC", press="#25596F",
                 disabled="#31445A", fg="#FFFFFF", disabled_fg="#8292A6",
                 bg=PANEL, font=("Segoe UI", 10, "bold"), radius=14):
        super().__init__(parent, bg=bg, width=width, height=height)
        self.pack_propagate(False)
        self.grid_propagate(False)

        self._command = command
        self._text = text
        self._bw = width
        self._bh = height
        self._base = base
        self._hover = hover
        self._press = press
        self._disabled = disabled
        self._fg = fg
        self._disabled_fg = disabled_fg
        self._state = "disabled"
        self._hovering = False
        self._fill = disabled
        self._text_color = disabled_fg

        self._face = None
        self._body = None
        inset = 0
        if radius > 0:
            self._face = tk.Canvas(
                self, width=width, height=height, bg=bg,
                highlightthickness=0, bd=0
            )
            self._face.place(x=0, y=0, width=width, height=height)
            self._body = self._face.create_polygon(
                *_round_points(0, 0, width, height, radius),
                smooth=True, fill=self._fill, outline=""
            )
            inset = min(
                radius + 2,
                max((width - 18) // 2, 1),
                max(height // 2 - 2, 1),
            )

        self._button = tk.Button(
            self, text=text, command=self._invoke,
            bg=self._fill, fg=self._text_color,
            activebackground=self._press, activeforeground=self._fg,
            disabledforeground=self._disabled_fg,
            relief="flat", bd=0, highlightthickness=0,
            font=font, cursor="arrow", takefocus=0,
        )
        self._button.place(
            x=inset, y=0,
            width=max(width - 2 * inset, 1), height=height
        )

        _safe_bind(self._button, "<​Enter>", self._on_enter)
        _safe_bind(self._button, "<​Leave>", self._on_leave)
        self._tick()

    @property
    def enabled(self):
        return self._state == "normal"

    def set_state(self, state):
        self._state = state
        cursor = "hand2" if state == "normal" else "arrow"
        try:
            self._button.configure(
                state="normal" if state == "normal" else "disabled",
                cursor=cursor,
            )
        except tk.TclError:
            pass

    def set_text(self, text):
        self._text = text
        try:
            self._button.configure(text=text)
        except tk.TclError:
            pass

    def _invoke(self):
        if self._state != "normal":
            print(f"[ui] ignored (disabled) -> {self._text}")
            return
        print(f"[ui] click -> {self._text}")
        self._command()

    def _target_fill(self):
        if self._state != "normal":
            return self._disabled
        return self._hover if self._hovering else self._base

    def _target_text(self):
        return self._disabled_fg if self._state != "normal" else self._fg

    def _tick(self):
        try:
            if not self.winfo_exists():
                return
            self._fill = _lerp_color(self._fill, self._target_fill(), 0.28)
            self._text_color = _lerp_color(
                self._text_color, self._target_text(), 0.28
            )
            if self._face is not None:
                self._face.itemconfigure(self._body, fill=self._fill)
            self._button.configure(bg=self._fill, fg=self._text_color)
            self.after(16, self._tick)
        except tk.TclError:
            return

    def _on_enter(self, _event=None):
        self._hovering = True

    def _on_leave(self, _event=None):
        self._hovering = False


class GlassTabs(tk.Frame):
    """A tab strip of real tk.Buttons with a sliding underline beneath them."""

    def __init__(self, parent, labels, command, tab_width=168, height=42,
                 bg=PANEL):
        super().__init__(parent, bg=bg, width=tab_width * len(labels),
                         height=height)
        self.pack_propagate(False)
        self.grid_propagate(False)

        self._command = command
        self._tw = tab_width
        self._th = height
        self._active = 0
        self._hover = -1
        self._colors = [MUTED for _ in labels]
        self._underline_x = (tab_width - 44) / 2
        self._target_x = self._underline_x

        self._items = []
        for index, text in enumerate(labels):
            button = tk.Button(
                self, text=text,
                command=lambda i=index: self._select(i),
                bg=bg, fg=MUTED,
                activebackground=PANEL_INNER, activeforeground=ACCENT,
                relief="flat", bd=0, highlightthickness=0,
                font=("Segoe UI", 9, "bold"), cursor="hand2", takefocus=0,
            )
            button.place(
                x=index * tab_width, y=0,
                width=tab_width, height=height - 4
            )
            _safe_bind(button, "<​Enter>",
                       lambda _e, i=index: self._set_hover(i))
            _safe_bind(button, "<​Leave>",
                       lambda _e, i=index: self._set_hover(-1))
            self._items.append(button)

        self._underline = tk.Frame(self, bg=ACCENT)
        self._underline.place(
            x=int(self._underline_x), y=height - 3, width=44, height=2
        )

        self._tick()

    def set_active(self, index):
        self._active = index
        self._target_x = index * self._tw + (self._tw - 44) / 2

    def _set_hover(self, index):
        self._hover = index

    def _select(self, index):
        print(f"[ui] tab -> {index}")
        self._command(index)

    def _tick(self):
        try:
            if not self.winfo_exists():
                return
            self._underline_x += (self._target_x - self._underline_x) * 0.22
            self._underline.place_configure(x=int(self._underline_x))

            for index, button in enumerate(self._items):
                if index == self._active:
                    target = TEXT
                elif index == self._hover:
                    target = ACCENT
                else:
                    target = MUTED
                self._colors[index] = _lerp_color(
                    self._colors[index], target, 0.25
                )
                button.configure(fg=self._colors[index])

            self.after(16, self._tick)
        except tk.TclError:
            return


class SecurityApp:
    def __init__(self, root):
        self.root = root
        self.root.title("Security Solutions | Customer Studio")
        self.root.geometry("1060x900")
        self.root.minsize(960, 860)
        self.root.configure(bg=_rgb_to_hex(BG_TOP))

        self.phase = 0.0
        self.orbs = []
        self.reveal_queue = []
        self.bars = []
        self.scrollers = []
        self.badge_pulse = 0.0
        self.auto = True
        self.active_tab = 0
        self.wheel_mode = None
        self._last_size = (0, 0)
        self._last_signature = None

        self.delete_rowid = None
        self.delete_row_label = ""
        self.delete_buttons = []
        self.delete_button_map = {}

        self._configure_styles()
        self._build_background()
        self._build_interface()
        self._update_customer_count()
        self._validate_form()
        self._refresh_monitor(force=True)
        self._render_delete_rows()

        self.root.update_idletasks()
        self._on_resize()

        self._animate()
        self._fade_in()
        self.root.after(REFRESH_MS, self._auto_tick)
        self.name_entry.focus_set()

    def _configure_styles(self):
        style = ttk.Style(self.root)
        try:
            style.theme_use("clam")
        except tk.TclError:
            pass

        style.configure(
            "Glass.TEntry",
            fieldbackground=FIELD_BG,
            background=FIELD_BG,
            foreground=TEXT,
            insertcolor=TEXT,
            bordercolor=FIELD_BORDER,
            lightcolor=FIELD_BORDER,
            darkcolor=FIELD_BORDER,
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
            fieldbackground=FIELD_BG,
            background="#243B5B",
            foreground=TEXT,
            arrowcolor=ACCENT,
            bordercolor=FIELD_BORDER,
            lightcolor=FIELD_BORDER,
            darkcolor=FIELD_BORDER,
            padding=(10, 9),
        )
        style.map(
            "Glass.TCombobox",
            fieldbackground=[("readonly", FIELD_BG)],
            foreground=[("readonly", TEXT)],
            bordercolor=[("focus", ACCENT)],
        )

        style.configure(
            "Glass.Vertical.TScrollbar",
            background="#2A4563",
            troughcolor=PANEL_INNER,
            bordercolor=PANEL_INNER,
            arrowcolor=ACCENT,
            darkcolor="#2A4563",
            lightcolor="#2A4563",
            width=10,
        )
        style.map(
            "Glass.Vertical.TScrollbar",
            background=[("active", "#3A6088")],
        )

    def _build_background(self):
        self.canvas = tk.Canvas(
            self.root, highlightthickness=0, bd=0, bg=_rgb_to_hex(BG_TOP)
        )
        self.canvas.place(x=0, y=0, relwidth=1, relheight=1)

        if _safe_bind_all(self.root, "<​MouseWheel>", self._on_wheel):
            self.wheel_mode = "delta"
        elif (
            _safe_bind_all(self.root, "<​Button-4>", self._on_wheel)
            and _safe_bind_all(self.root, "<​Button-5>", self._on_wheel)
        ):
            self.wheel_mode = "button"

    def _on_wheel(self, event):
        try:
            widget = self.root.winfo_containing(event.x_root, event.y_root)
            while widget is not None:
                if isinstance(widget, ScrollFrame):
                    if not widget.canvas.winfo_exists():
                        return
                    num = getattr(event, "num", None)
                    if num == 4:
                        step = -1
                    elif num == 5:
                        step = 1
                    else:
                        delta = getattr(event, "delta", 0) or 0
                        step = -1 if delta > 0 else 1
                    widget.canvas.yview_scroll(step, "units")
                    return
                widget = getattr(widget, "master", None)
        except tk.TclError:
            return

    def _log_click(self, event):
        try:
            widget = self.root.winfo_containing(event.x_root, event.y_root)
            if widget is None:
                print("[click] (no widget under pointer)")
            else:
                print(f"[click] {widget.winfo_class():<12} {widget}")
        except tk.TclError:
            pass

    def _on_resize(self):
        size = (self.root.winfo_width(), self.root.winfo_height())
        if size == self._last_size:
            return
        self._last_size = size
        self._draw_gradient()
        self._build_orbs()

    def _draw_gradient(self):
        if not self.canvas.winfo_exists():
            return

        width = max(self.root.winfo_width(), 1)
        height = max(self.root.winfo_height(), 1)
        self.canvas.delete("bg")

        step = 8
        for y in range(0, height, step):
            ratio = y / max(height - 1, 1)
            color = tuple(
                int(BG_TOP[i] + (BG_BOTTOM[i] - BG_TOP[i]) * ratio)
                for i in range(3)
            )
            hex_color = _rgb_to_hex(color)
            self.canvas.create_rectangle(
                0, y, width, y + step,
                fill=hex_color, outline=hex_color, tags="bg"
            )

        self.canvas.tag_lower("bg")

    def _build_orbs(self):
        self.canvas.delete("orb")
        self.orbs = []

        width = max(self.root.winfo_width(), 1)
        height = max(self.root.winfo_height(), 1)

        specs = [
            (0.14, 0.18, 175, "#1E3E60", 0.55, 0.0, 2),
            (0.86, 0.14, 215, "#24425F", 0.40, 1.7, 1),
            (0.78, 0.82, 250, "#1B3553", 0.32, 3.1, 2),
            (0.08, 0.86, 190, "#213A5B", 0.48, 4.4, 1),
            (0.50, 0.04, 140, "#1C3A5C", 0.62, 2.3, 1),
        ]

        for fx, fy, radius, color, speed, phase, width_px in specs:
            item = self.canvas.create_oval(
                0, 0, 0, 0, outline=color, width=width_px, tags="orb"
            )
            self.orbs.append({
                "item": item,
                "fx": fx,
                "fy": fy,
                "r": radius,
                "speed": speed,
                "phase": phase,
            })

    def _build_interface(self):
        self.shell = tk.Frame(self.root, bg=BORDER, padx=1, pady=1)
        self.shell.place(relx=0.5, rely=0.5, anchor="center", width=900)

        self.panel = tk.Frame(self.shell, bg=PANEL)
        self.panel.pack(fill="both", expand=True)

        tk.Frame(self.panel, bg="#3E6B94", height=1).pack(fill="x", side="top")

        header = tk.Frame(self.panel, bg=PANEL)
        header.pack(fill="x", padx=34, pady=(24, 8))

        brand = tk.Frame(header, bg=PANEL)
        brand.pack(side="left")

        badge = tk.Canvas(brand, width=42, height=42, bg=PANEL,
                          highlightthickness=0)
        badge.pack(side="left", padx=(0, 12))
        badge.create_oval(3, 3, 39, 39, fill="#244C69", outline=ACCENT, width=1)
        badge.create_text(21, 21, text="SS", fill=TEXT,
                          font=("Segoe UI", 10, "bold"))

        brand_text = tk.Frame(brand, bg=PANEL)
        brand_text.pack(side="left")

        brand_title = tk.Label(brand_text, text="SECURITY SOLUTIONS", bg=PANEL,
                               fg=PANEL, font=("Segoe UI", 10, "bold"))
        brand_title.pack(anchor="w")
        self._reveal(brand_title, TEXT, 2)

        brand_sub = tk.Label(brand_text, text="COMPANY MANAGEMENT SYSTEM",
                             bg=PANEL, fg=PANEL, font=("Segoe UI", 8))
        brand_sub.pack(anchor="w", pady=(2, 0))
        self._reveal(brand_sub, MUTED, 4)

        self.count_badge = tk.Label(
            header, text="0 CUSTOMERS", bg=BADGE_BG, fg=ACCENT,
            padx=12, pady=7, font=("Segoe UI", 8, "bold")
        )
        self.count_badge.pack(side="right", pady=5)

        self.divider = tk.Canvas(self.panel, height=2, bg="#2D4663",
                                 highlightthickness=0, bd=0)
        self.divider.pack(fill="x", padx=34, pady=(8, 16))
        self.shimmer = self.divider.create_line(
            -70, 1, 0, 1, fill=ACCENT, width=2
        )

        self.tabs = GlassTabs(
            self.panel, ("Add customer", "Monitor", "Delete"),
            self._switch_tab, bg=PANEL
        )
        self.tabs.pack(anchor="w", padx=34, pady=(0, 14))

        self.content = tk.Frame(self.panel, bg=PANEL)
        self.content.pack(fill="both", expand=True, padx=34)
        self.content.grid_rowconfigure(0, weight=1)
        self.content.grid_columnconfigure(0, weight=1)

        self.form_view = tk.Frame(self.content, bg=PANEL)
        self.monitor_view = tk.Frame(self.content, bg=PANEL)
        self.delete_view = tk.Frame(self.content, bg=PANEL)
        for view in (self.form_view, self.monitor_view, self.delete_view):
            view.grid(row=0, column=0, sticky="nsew")

        self._build_form_view(self.form_view)
        self._build_monitor_view(self.monitor_view)
        self._build_delete_view(self.delete_view)
        self.form_view.tkraise()

        footer = tk.Frame(self.panel, bg=PANEL)
        footer.pack(fill="x", padx=34, pady=(14, 22))
        tk.Frame(footer, bg="#2D4663", height=1).pack(fill="x", pady=(0, 13))
        self.footer_caption = tk.Label(
            footer, text="CUSTOMER TABLE  •  CREATE OPERATION",
            bg=PANEL, fg=PANEL, font=("Segoe UI", 8, "bold")
        )
        self.footer_caption.pack(anchor="w")
        self._reveal(self.footer_caption, "#8FA7C1", 16)

        _safe_bind(self.root, "<​Control-Key-1>",
                   lambda _e: self._switch_tab(0))
        _safe_bind(self.root, "<​Control-Key-2>",
                   lambda _e: self._switch_tab(1))
        _safe_bind(self.root, "<​Control-Key-3>",
                   lambda _e: self._switch_tab(2))
        _safe_bind(self.root, "<​F5>", lambda _e: self._manual_refresh())

        if DEBUG_CLICKS:
            _safe_bind_all(self.root, "<​Button-1>", self._log_click)

    def _build_form_view(self, parent):
        body = tk.Frame(parent, bg=PANEL)
        body.pack(fill="both", expand=True, padx=8)

        eyebrow = tk.Label(body, text="Customer workspace", bg=PANEL,
                           fg=PANEL, font=("Segoe UI", 9, "bold"))
        eyebrow.pack(anchor="w")
        self._reveal(eyebrow, ACCENT, 6)

        title = tk.Label(body, text="Add a customer", bg=PANEL, fg=PANEL,
                         font=("Segoe UI", 25, "bold"))
        title.pack(anchor="w", pady=(5, 4))
        self._reveal(title, TEXT, 8)

        self.accent_bar = tk.Canvas(body, height=3, width=78, bg=PANEL,
                                    highlightthickness=0, bd=0)
        self.accent_bar.pack(anchor="w", pady=(0, 10))
        self.accent_line = self.accent_bar.create_line(
            0, 1, 78, 1, fill=ACCENT, width=3
        )

        subtitle = tk.Label(
            body, text="Create a customer record in the project database.",
            bg=PANEL, fg=PANEL, font=("Segoe UI", 10)
        )
        subtitle.pack(anchor="w", pady=(0, 18))
        self._reveal(subtitle, MUTED, 10)

        form_border = tk.Frame(body, bg="#2A4563", padx=1, pady=1)
        form_border.pack(fill="x")

        form = tk.Frame(form_border, bg=PANEL_INNER, padx=22, pady=19)
        form.pack(fill="x")

        self.name_entry = self._make_field(form, "CUSTOMER NAME *", row=0)

        type_label = tk.Label(form, text="CUSTOMER TYPE *", bg=PANEL_INNER,
                              fg=PANEL_INNER, font=("Segoe UI", 8, "bold"))
        type_label.grid(row=2, column=0, sticky="w", pady=(15, 7))
        self._reveal(type_label, MUTED, 14)

        self.type_var = tk.StringVar(value="Individual")
        self.type_box = ttk.Combobox(
            form, textvariable=self.type_var,
            values=("Individual", "Organization"),
            state="readonly", style="Glass.TCombobox"
        )
        self.type_box.grid(row=3, column=0, sticky="ew")
        _safe_bind(self.type_box, "<<ComboboxSelected>>", self._validate_form)

        self.phone_entry = self._make_field(form, "PHONE *", row=4)
        self.email_entry = self._make_field(form, "EMAIL (OPTIONAL)", row=6)

        form.columnconfigure(0, weight=1)

        actions = tk.Frame(body, bg=PANEL)
        actions.pack(fill="x", pady=(18, 6))

        self.add_button = GlassButton(
            actions, "Add customer", self.add_customer, bg=PANEL
        )
        self.add_button.pack(side="left")

        self.form_status = tk.Label(
            actions, text="Fill in the required fields to continue.",
            bg=PANEL, fg=MUTED, font=("Segoe UI", 9), anchor="w"
        )
        self.form_status.pack(side="left", padx=(15, 0))

        for entry in (self.name_entry, self.phone_entry, self.email_entry):
            _safe_bind(entry, "<​KeyRelease>", self._validate_form)
            _safe_bind(entry, "<​Return>", self._submit_if_valid)

    def _make_field(self, parent, label_text, row):
        label = tk.Label(parent, text=label_text, bg=PANEL_INNER,
                         fg=PANEL_INNER, font=("Segoe UI", 8, "bold"))
        label.grid(row=row, column=0, sticky="w", pady=(0, 7))
        self._reveal(label, MUTED, 12)

        border = tk.Frame(parent, bg=FIELD_BORDER, padx=1, pady=1)
        border.grid(row=row + 1, column=0, sticky="ew")

        entry = ttk.Entry(border, style="Glass.TEntry")
        entry.pack(fill="x")

        _safe_bind(entry, "<​FocusIn>", lambda _e, b=border: self._glow(b, ACCENT))
        _safe_bind(entry, "<​FocusOut>",
                   lambda _e, b=border: self._glow(b, FIELD_BORDER))
        return entry

    def _build_monitor_view(self, parent):
        kpis = tk.Frame(parent, bg=PANEL)
        kpis.pack(fill="x", pady=(0, 14))

        self.kpi_values = {}
        specs = [
            ("tables", "TABLES", ACCENT),
            ("triggers", "TRIGGERS", ACCENT_2),
            ("indexes", "INDEXES", "#8FA7C1"),
            ("rows", "TOTAL ROWS", SUCCESS),
        ]
        for index, (key, caption, color) in enumerate(specs):
            kpis.columnconfigure(index, weight=1, uniform="kpi")
            border = tk.Frame(kpis, bg="#2A4563", padx=1, pady=1)
            border.grid(row=0, column=index, sticky="ew",
                        padx=(0 if index == 0 else 8, 0))
            card = tk.Frame(border, bg=CARD, padx=14, pady=11)
            card.pack(fill="both", expand=True)
            value = tk.Label(card, text="—", bg=CARD, fg=color,
                             font=("Segoe UI", 22, "bold"))
            value.pack(anchor="w")
            tk.Label(card, text=caption, bg=CARD, fg=MUTED,
                     font=("Segoe UI", 8, "bold")).pack(anchor="w", pady=(1, 0))
            self.kpi_values[key] = value

        columns = tk.Frame(parent, bg=PANEL)
        columns.pack(fill="both", expand=True)
        columns.columnconfigure(0, weight=1, uniform="col")
        columns.columnconfigure(1, weight=1, uniform="col")

        left = tk.Frame(columns, bg=PANEL)
        left.grid(row=0, column=0, sticky="nsew", padx=(0, 8))
        right = tk.Frame(columns, bg=PANEL)
        right.grid(row=0, column=1, sticky="nsew", padx=(8, 0))

        self.table_list = self._column(left, "TABLE ROW COUNTS")
        self.trigger_list = self._column(right, "TRIGGERS PER TABLE")

        integrity_row = tk.Frame(parent, bg=PANEL)
        integrity_row.pack(fill="x", pady=(14, 0))

        self.integrity_label = tk.Label(
            integrity_row, text="●  integrity_check: —", bg=PANEL, fg=MUTED,
            font=("Segoe UI", 9, "bold")
        )
        self.integrity_label.pack(side="left")

        self.fk_label = tk.Label(
            integrity_row, text="●  foreign_key_check: —", bg=PANEL, fg=MUTED,
            font=("Segoe UI", 9, "bold")
        )
        self.fk_label.pack(side="left", padx=(24, 0))

        actions = tk.Frame(parent, bg=PANEL)
        actions.pack(fill="x", pady=(14, 0))

        self.refresh_button = GlassButton(
            actions, "Refresh now", self._manual_refresh,
            width=150, height=40, bg=PANEL
        )
        self.refresh_button.pack(side="left")
        self.refresh_button.set_state("normal")

        self.auto_button = GlassButton(
            actions, "Auto-refresh: ON", self._toggle_auto,
            width=176, height=40, base="#2B4A6B", hover="#356089",
            press="#22405C", bg=PANEL
        )
        self.auto_button.pack(side="left", padx=(10, 0))
        self.auto_button.set_state("normal")

        self.monitor_status = tk.Label(
            actions, text="", bg=PANEL, fg=MUTED,
            font=("Segoe UI", 9), anchor="e"
        )
        self.monitor_status.pack(side="right")

    def _build_delete_view(self, parent):
        body = tk.Frame(parent, bg=PANEL)
        body.pack(fill="both", expand=True, padx=8)

        eyebrow = tk.Label(body, text="Destructive workspace", bg=PANEL,
                           fg=PANEL, font=("Segoe UI", 9, "bold"))
        eyebrow.pack(anchor="w")
        self._reveal(eyebrow, ERROR, 6)

        title = tk.Label(body, text="Delete a record", bg=PANEL, fg=PANEL,
                         font=("Segoe UI", 25, "bold"))
        title.pack(anchor="w", pady=(5, 4))
        self._reveal(title, TEXT, 8)

        self.delete_bar = tk.Canvas(body, height=3, width=78, bg=PANEL,
                                    highlightthickness=0, bd=0)
        self.delete_bar.pack(anchor="w", pady=(0, 10))
        self.delete_line = self.delete_bar.create_line(
            0, 1, 78, 1, fill=ERROR, width=3
        )

        subtitle = tk.Label(
            body,
            text="Pick a table, pick a row, then confirm. Triggers still apply.",
            bg=PANEL, fg=PANEL, font=("Segoe UI", 10)
        )
        subtitle.pack(anchor="w", pady=(0, 14))
        self._reveal(subtitle, MUTED, 10)

        picker = tk.Frame(body, bg=PANEL)
        picker.pack(fill="x", pady=(0, 12))

        table_col = tk.Frame(picker, bg=PANEL)
        table_col.pack(side="left")
        tk.Label(table_col, text="TABLE", bg=PANEL, fg=MUTED,
                 font=("Segoe UI", 8, "bold")).pack(anchor="w", pady=(0, 6))

        self.delete_table_var = tk.StringVar(value=TABLE_ORDER[0])
        self.delete_table_box = ttk.Combobox(
            table_col, textvariable=self.delete_table_var,
            values=TABLE_ORDER, state="readonly",
            style="Glass.TCombobox", width=26
        )
        self.delete_table_box.pack(anchor="w")
        _safe_bind(self.delete_table_box, "<<ComboboxSelected>>",
                   self._on_delete_table_change)

        filter_col = tk.Frame(picker, bg=PANEL)
        filter_col.pack(side="left", fill="x", expand=True, padx=(14, 0))
        tk.Label(filter_col, text="FILTER", bg=PANEL, fg=MUTED,
                 font=("Segoe UI", 8, "bold")).pack(anchor="w", pady=(0, 6))

        filter_border = tk.Frame(filter_col, bg=FIELD_BORDER, padx=1, pady=1)
        filter_border.pack(fill="x")
        self.delete_filter = ttk.Entry(filter_border, style="Glass.TEntry")
        self.delete_filter.pack(fill="x")
        _safe_bind(self.delete_filter, "<​KeyRelease>",
                   lambda _e: self._render_delete_rows())
        _safe_bind(self.delete_filter, "<​FocusIn>",
                   lambda _e: self._glow(filter_border, ACCENT))
        _safe_bind(self.delete_filter, "<​FocusOut>",
                   lambda _e: self._glow(filter_border, FIELD_BORDER))

        list_head = tk.Frame(body, bg=PANEL)
        list_head.pack(fill="x", pady=(0, 6))

        self.delete_list_title = tk.Label(
            list_head, text=f"ROWS IN {TABLE_ORDER[0]}", bg=PANEL, fg=ACCENT,
            font=("Segoe UI", 8, "bold")
        )
        self.delete_list_title.pack(side="left")

        self.delete_list_count = tk.Label(
            list_head, text="", bg=PANEL, fg=MUTED, font=("Segoe UI", 8)
        )
        self.delete_list_count.pack(side="right")

        list_border = tk.Frame(body, bg="#2A4563", padx=1, pady=1)
        list_border.pack(fill="both", expand=True)

        list_holder = tk.Frame(list_border, bg=PANEL_INNER)
        list_holder.pack(fill="both", expand=True)

        self.delete_scroller = ScrollFrame(
            list_holder, height=196, bg=PANEL_INNER
        )
        self.delete_scroller.pack(fill="both", expand=True,
                                  padx=(12, 4), pady=10)
        self.scrollers.append(self.delete_scroller)
        self.delete_rows_frame = self.delete_scroller.inner

        actions = tk.Frame(body, bg=PANEL)
        actions.pack(fill="x", pady=(14, 6))

        self.delete_button = GlassButton(
            actions, "Delete record", self.delete_selected,
            width=170, height=44, base="#8A2F45", hover="#A93B55",
            press="#6E2437", disabled="#3A2A33", bg=PANEL
        )
        self.delete_button.pack(side="left")

        self.delete_status = tk.Label(
            actions, text="Select a row to enable deletion.",
            bg=PANEL, fg=MUTED, font=("Segoe UI", 9), anchor="w"
        )
        self.delete_status.pack(side="left", padx=(15, 0))

    def _column(self, parent, title):
        head = tk.Frame(parent, bg=PANEL)
        head.pack(fill="x", pady=(0, 6))

        tk.Label(head, text=title, bg=PANEL, fg=ACCENT,
                 font=("Segoe UI", 8, "bold")).pack(side="left")

        border = tk.Frame(parent, bg="#2A4563", padx=1, pady=1)
        border.pack(fill="both", expand=True)

        holder = tk.Frame(border, bg=PANEL_INNER)
        holder.pack(fill="both", expand=True)

        scroller = ScrollFrame(holder, height=232, bg=PANEL_INNER)
        scroller.pack(fill="both", expand=True, padx=(12, 4), pady=10)
        self.scrollers.append(scroller)

        if self.wheel_mode is None:
            down = GlassButton(
                head, "▼",
                lambda s=scroller: s.canvas.yview_scroll(1, "units"),
                width=26, height=20, radius=0, base="#2B4A6B",
                hover="#356089", press="#22405C", bg=PANEL,
                font=("Segoe UI", 7, "bold")
            )
            down.pack(side="right")
            down.set_state("normal")

            up = GlassButton(
                head, "▲",
                lambda s=scroller: s.canvas.yview_scroll(-1, "units"),
                width=26, height=20, radius=0, base="#2B4A6B",
                hover="#356089", press="#22405C", bg=PANEL,
                font=("Segoe UI", 7, "bold")
            )
            up.pack(side="right", padx=(0, 4))
            up.set_state("normal")

        return scroller.inner

    def _bar(self, parent, fraction, color):
        bar = tk.Canvas(parent, height=4, bg=TRACK, highlightthickness=0, bd=0)
        self.bars.append({
            "canvas": bar,
            "fraction": fraction,
            "color": color,
            "width": -1,
        })
        return bar

    def _paint_bars(self):
        for entry in list(self.bars):
            bar = entry["canvas"]
            if not bar.winfo_exists():
                self.bars.remove(entry)
                continue
            width = bar.winfo_width()
            if width == entry["width"]:
                continue
            entry["width"] = width
            bar.delete("all")
            bar.create_rectangle(
                0, 0, max(width * entry["fraction"], 3), 4,
                fill=entry["color"], outline=""
            )

    def _row(self, parent, name, value, fraction, color):
        row = tk.Frame(parent, bg=PANEL_INNER)
        row.pack(fill="x", pady=(0, 7))

        line = tk.Frame(row, bg=PANEL_INNER)
        line.pack(fill="x")
        tk.Label(line, text=name, bg=PANEL_INNER, fg=TEXT,
                 font=("Segoe UI", 9), anchor="w").pack(side="left")
        tk.Label(line, text=str(value), bg=PANEL_INNER, fg=color,
                 font=("Segoe UI", 9, "bold"), anchor="e").pack(side="right")

        self._bar(row, fraction, color).pack(fill="x", pady=(3, 0))

    @staticmethod
    def _clear(parent):
        for child in parent.winfo_children():
            child.destroy()

    @staticmethod
    def _row_label(table, values):
        parts = []
        for column in TABLE_LABELS.get(table, ()):
            if column not in values:
                continue
            value = values[column]
            parts.append(f"{column} {value if value is not None else '—'}")
        return "  ·  ".join(parts) if parts else "(row)"

    def _fetch_delete_rows(self, table):
        uri = f"file:{DATABASE_PATH.as_posix()}?mode=ro"
        connection = sqlite3.connect(uri, uri=True)
        try:
            cursor = connection.execute(
                f'SELECT rowid AS __rowid__, * FROM "{table}" '
                "ORDER BY rowid LIMIT 500"
            )
            names = [description[0] for description in cursor.description]
            rows = []
            for record in cursor.fetchall():
                values = dict(zip(names, record))
                rows.append(
                    (values["__rowid__"], self._row_label(table, values))
                )
            return rows
        finally:
            connection.close()

    def _render_delete_rows(self):
        table = self.delete_table_var.get()
        if table not in TABLE_ORDER:
            return

        self.delete_list_title.configure(text=f"ROWS IN {table}")

        if not DATABASE_PATH.is_file():
            self._clear(self.delete_rows_frame)
            self.delete_buttons = []
            self.delete_button_map = {}
            self.delete_list_count.configure(text="")
            self.delete_status.configure(
                text="security_solutions.db not found", fg=ERROR
            )
            return

        try:
            rows = self._fetch_delete_rows(table)
        except sqlite3.Error as error:
            self._clear(self.delete_rows_frame)
            self.delete_buttons = []
            self.delete_button_map = {}
            self.delete_list_count.configure(text="")
            self.delete_status.configure(text=f"query failed: {error}",
                                         fg=ERROR)
            return

        needle = self.delete_filter.get().strip().lower()
        visible = [r for r in rows if needle in r[1].lower()] if needle else rows

        self._clear(self.delete_rows_frame)
        self.delete_buttons = []
        self.delete_button_map = {}

        if not visible:
            tk.Label(
                self.delete_rows_frame, text="No matching rows.",
                bg=PANEL_INNER, fg=MUTED, font=("Segoe UI", 9)
            ).pack(anchor="w", pady=6)
        else:
            for rowid, label in visible:
                button = tk.Button(
                    self.delete_rows_frame, text=label, anchor="w",
                    command=lambda r=rowid, l=label: self._select_delete_row(r, l),
                    bg=PANEL_INNER, fg=TEXT, activebackground="#2C4C6E",
                    activeforeground=ACCENT, relief="flat", bd=0,
                    highlightthickness=0, padx=10, pady=6,
                    font=("Segoe UI", 9), cursor="hand2", takefocus=0,
                )
                button.pack(fill="x", pady=(0, 2))
                self.delete_buttons.append(button)
                self.delete_button_map[rowid] = button

        self.delete_list_count.configure(
            text=f"{len(visible)} of {len(rows)} rows"
        )

        if self.delete_rowid in self.delete_button_map:
            self.delete_button_map[self.delete_rowid].configure(
                bg="#2C4C6E", fg=ACCENT
            )
            self.delete_button.set_state("normal")
        else:
            self.delete_rowid = None
            self.delete_row_label = ""
            self.delete_button.set_state("disabled")
            self.delete_status.configure(
                text="Select a row to enable deletion.", fg=MUTED
            )

    def _on_delete_table_change(self, _event=None):
        self.delete_rowid = None
        self.delete_row_label = ""
        self.delete_button.set_state("disabled")
        self.delete_status.configure(
            text="Select a row to enable deletion.", fg=MUTED
        )
        self._render_delete_rows()

    def _select_delete_row(self, rowid, label):
        self.delete_rowid = rowid
        self.delete_row_label = label

        for button in self.delete_button_map.values():
            button.configure(bg=PANEL_INNER, fg=TEXT)

        button = self.delete_button_map.get(rowid)
        if button is not None:
            button.configure(bg="#2C4C6E", fg=ACCENT)

        self.delete_button.set_state("normal")
        self.delete_status.configure(text=f"Selected: {label}", fg=ACCENT)

    def delete_selected(self):
        table = self.delete_table_var.get()
        if table not in TABLE_ORDER or self.delete_rowid is None:
            return

        label = self.delete_row_label
        rowid = self.delete_rowid

        print(f"[db] delete table={table} rowid={rowid}")

        confirmed = messagebox.askyesno(
            "Confirm deletion",
            f"Delete this record permanently?\n\n{table}\n{label}",
            icon="warning",
        )
        if not confirmed:
            self.delete_status.configure(text="Deletion cancelled.", fg=MUTED)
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
                    f'DELETE FROM "{table}" WHERE rowid = ?', (rowid,)
                )
                removed = cursor.rowcount
        except sqlite3.IntegrityError as error:
            print(f"[db] delete blocked: {error}")
            self.delete_status.configure(text=f"Blocked: {error}", fg=ERROR)
            messagebox.showwarning(
                "Deletion blocked",
                f"The database refused this deletion:\n\n{error}",
            )
            return
        except sqlite3.Error as error:
            print(f"[db] delete failed: {error}")
            self.delete_status.configure(text=f"Delete failed: {error}",
                                         fg=ERROR)
            messagebox.showerror(
                "Database error", f"Could not delete the record:\n{error}"
            )
            return

        if removed == 0:
            self.delete_status.configure(
                text="That row no longer exists.", fg=ERROR
            )
            self._render_delete_rows()
            return

        print(f"[db] deleted {removed} row(s) from {table}")

        self.delete_rowid = None
        self.delete_row_label = ""
        self.delete_button.set_state("disabled")
        self.delete_status.configure(
            text=f"Deleted 1 row from {table}.", fg=SUCCESS
        )

        self._render_delete_rows()
        self._update_customer_count()
        self._refresh_monitor(force=True)

    def _switch_tab(self, index):
        index = max(0, min(index, 2))
        self.active_tab = index
        self.tabs.set_active(index)
        if index == 0:
            self.form_view.tkraise()
            self.footer_caption.configure(
                text="CUSTOMER TABLE  •  CREATE OPERATION"
            )
            self.name_entry.focus_set()
        elif index == 1:
            self.monitor_view.tkraise()
            self.footer_caption.configure(
                text="DATABASE MONITOR  •  READ-ONLY SNAPSHOT"
            )
            self._refresh_monitor()
        else:
            self.delete_view.tkraise()
            self.footer_caption.configure(
                text="DESTRUCTIVE OPERATION  •  DELETE RECORD"
            )
            self._render_delete_rows()

    def _read(self):
        uri = f"file:{DATABASE_PATH.as_posix()}?mode=ro"
        connection = sqlite3.connect(uri, uri=True)
        try:
            tables = [
                row[0] for row in connection.execute(
                    "SELECT name FROM sqlite_master "
                    "WHERE type='table' AND name NOT LIKE 'sqlite_%' "
                    "ORDER BY name"
                )
            ]
            counts = {
                table: connection.execute(
                    f'SELECT COUNT(*) FROM "{table}"'
                ).fetchone()[0]
                for table in tables
            }
            trigger_rows = connection.execute(
                "SELECT tbl_name, COUNT(*) FROM sqlite_master "
                "WHERE type='trigger' GROUP BY tbl_name "
                "ORDER BY COUNT(*) DESC, tbl_name"
            ).fetchall()
            trigger_total = connection.execute(
                "SELECT COUNT(*) FROM sqlite_master WHERE type='trigger'"
            ).fetchone()[0]
            index_total = connection.execute(
                "SELECT COUNT(*) FROM sqlite_master "
                "WHERE type='index' AND name NOT LIKE 'sqlite_%'"
            ).fetchone()[0]
            integrity = connection.execute(
                "PRAGMA integrity_check"
            ).fetchone()[0]
            fk_violations = len(
                connection.execute("PRAGMA foreign_key_check").fetchall()
            )
        finally:
            connection.close()

        return {
            "counts": counts,
            "triggers": trigger_rows,
            "trigger_total": trigger_total,
            "index_total": index_total,
            "integrity": integrity,
            "fk": fk_violations,
        }

    def _refresh_monitor(self, force=False):
        if not DATABASE_PATH.is_file():
            for value in self.kpi_values.values():
                value.configure(text="—")
            self._clear(self.table_list)
            self._clear(self.trigger_list)
            self.integrity_label.configure(
                text="●  integrity_check: no database", fg=ERROR
            )
            self.fk_label.configure(
                text="●  foreign_key_check: no database", fg=ERROR
            )
            self.monitor_status.configure(
                text="security_solutions.db not found", fg=ERROR
            )
            self._last_signature = None
            return

        try:
            data = self._read()
        except sqlite3.Error as error:
            self.monitor_status.configure(
                text=f"query failed: {error}", fg=ERROR
            )
            return

        counts = data["counts"]
        signature = (
            tuple(sorted(counts.items())),
            tuple(data["triggers"]),
            data["trigger_total"],
            data["index_total"],
            data["integrity"],
            data["fk"],
        )

        if force or signature != self._last_signature:
            self._last_signature = signature

            self.kpi_values["tables"].configure(text=str(len(counts)))
            self.kpi_values["triggers"].configure(text=str(data["trigger_total"]))
            self.kpi_values["indexes"].configure(text=str(data["index_total"]))
            self.kpi_values["rows"].configure(text=str(sum(counts.values())))

            self._clear(self.table_list)
            peak = max(counts.values()) if counts else 1
            for name, value in sorted(counts.items(),
                                      key=lambda kv: (-kv[1], kv[0])):
                self._row(self.table_list, name, value,
                          value / max(peak, 1), ACCENT)

            self._clear(self.trigger_list)
            peak_trigger = max((n for _, n in data["triggers"]), default=1)
            for name, value in data["triggers"]:
                self._row(self.trigger_list, name, value,
                          value / max(peak_trigger, 1), ACCENT_2)

            healthy = data["integrity"] == "ok"
            self.integrity_label.configure(
                text=f"●  integrity_check: {data['integrity']}",
                fg=SUCCESS if healthy else ERROR,
            )
            self.fk_label.configure(
                text=f"●  foreign_key_check: {data['fk']} violation(s)",
                fg=SUCCESS if data["fk"] == 0 else ERROR,
            )

        stamp = datetime.now().strftime("%H:%M:%S")
        self.monitor_status.configure(
            text=f"updated {stamp} · {sum(counts.values())} rows", fg=MUTED
        )

    def _manual_refresh(self):
        self._refresh_monitor(force=True)

    def _toggle_auto(self):
        self.auto = not self.auto
        self.auto_button.set_text(
            f"Auto-refresh: {'ON' if self.auto else 'OFF'}"
        )
        self.monitor_status.configure(
            text=f"auto-refresh {'enabled' if self.auto else 'paused'}",
            fg=ACCENT if self.auto else MUTED,
        )

    def _auto_tick(self):
        if not self.root.winfo_exists():
            return
        if self.auto and self.active_tab == 1:
            self._refresh_monitor()
        self.root.after(REFRESH_MS, self._auto_tick)

    def _glow(self, widget, target, steps=8):
        job = getattr(widget, "_glow_job", None)
        if job is not None:
            try:
                self.root.after_cancel(job)
            except tk.TclError:
                pass

        start = widget.cget("bg")

        def step(index):
            widget.configure(bg=_lerp_color(start, target, index / steps))
            if index < steps:
                widget._glow_job = self.root.after(16, step, index + 1)
            else:
                widget._glow_job = None

        step(0)

    def _reveal(self, widget, target_fg, delay=0):
        self.reveal_queue.append([widget, target_fg, delay, 0])

    def _animate(self):
        if not self.root.winfo_exists():
            return

        self.phase += 0.045
        width = max(self.root.winfo_width(), 1)
        height = max(self.root.winfo_height(), 1)

        self._on_resize()

        for scroller in list(self.scrollers):
            if not scroller.winfo_exists():
                self.scrollers.remove(scroller)
                continue
            scroller.sync()

        self._paint_bars()

        for orb in self.orbs:
            drift_x = math.sin(self.phase * orb["speed"] + orb["phase"]) * 44
            drift_y = math.cos(self.phase * orb["speed"] * 0.8 + orb["phase"]) * 32
            cx = orb["fx"] * width + drift_x
            cy = orb["fy"] * height + drift_y
            r = orb["r"]
            self.canvas.coords(orb["item"], cx - r, cy - r, cx + r, cy + r)

        if self.divider.winfo_exists():
            span = max(self.divider.winfo_width(), 1)
            travel = (self.phase * 90) % (span + 140) - 70
            self.divider.coords(self.shimmer, travel, 1, travel + 70, 1)

        if self.accent_bar.winfo_exists():
            pulse = 58 + math.sin(self.phase * 1.6) * 20
            self.accent_bar.coords(self.accent_line, 0, 1, pulse, 1)

        if self.delete_bar.winfo_exists():
            pulse = 58 + math.sin(self.phase * 1.6 + 1.2) * 20
            self.delete_bar.coords(self.delete_line, 0, 1, pulse, 1)

        if self.badge_pulse > 0:
            self.badge_pulse = max(self.badge_pulse - 0.06, 0.0)
            self.count_badge.configure(
                bg=_lerp_color(BADGE_BG, BADGE_GLOW, self.badge_pulse)
            )

        for item in list(self.reveal_queue):
            widget, target, delay, frame = item
            if delay > 0:
                item[2] = delay - 1
                continue
            frame += 1
            item[3] = frame
            if not widget.winfo_exists():
                self.reveal_queue.remove(item)
                continue
            widget.configure(fg=_lerp_color(PANEL, target, frame / 12))
            if frame >= 12:
                widget.configure(fg=target)
                self.reveal_queue.remove(item)

        self.root.after(TICK_MS, self._animate)

    def _validate_form(self, _event=None):
        valid = (
            bool(self.name_entry.get().strip())
            and bool(self.phone_entry.get().strip())
            and self.type_var.get() in ("Individual", "Organization")
        )

        self.add_button.set_state("normal" if valid else "disabled")

        if valid:
            self.form_status.configure(text="Ready to create customer.",
                                       fg=ACCENT)
        else:
            self.form_status.configure(
                text="Customer name and phone are required.", fg=MUTED
            )

    def _submit_if_valid(self, _event=None):
        if self.add_button.enabled:
            self.add_customer()

    def _set_status(self, text, color=MUTED):
        self.form_status.configure(text=text, fg=color)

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
            self.badge_pulse = 1.0
        except sqlite3.Error:
            self.count_badge.configure(text="DATABASE ERROR")

    def add_customer(self):
        customer_name = self.name_entry.get().strip()
        customer_type = self.type_var.get()
        phone = self.phone_entry.get().strip()
        email = self.email_entry.get().strip()

        print(f"[db] add_customer name={customer_name!r} phone={phone!r}")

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
                    (customer_name, customer_type, phone, email or None),
                )
                customer_id = cursor.lastrowid

        except sqlite3.Error as error:
            self._set_status("Could not save customer.", ERROR)
            messagebox.showerror(
                "Database error",
                f"Could not save the customer:\n{error}",
            )
            return

        print(f"[db] inserted customer id={customer_id}")

        self._set_status(
            f"Customer created successfully — ID {customer_id}.", SUCCESS
        )
        self._update_customer_count()
        self._render_delete_rows()

        for entry in (self.name_entry, self.phone_entry, self.email_entry):
            entry.delete(0, tk.END)

        self.type_var.set("Individual")
        self.add_button.set_state("disabled")
        self.name_entry.focus_set()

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
    try:
        print("Tk patchlevel:", root.tk.call("info", "patchlevel"))
    except tk.TclError:
        pass
    app = SecurityApp(root)
    root.mainloop()
