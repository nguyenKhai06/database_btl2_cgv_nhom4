"""Ứng dụng Flask của nhóm 4. Chạy: python app.py rồi mở http://127.0.0.1:5000"""
from collections import OrderedDict
from datetime import date, datetime, timedelta
import os
import re
import secrets

import pyodbc
from flask import Flask, abort, flash, jsonify, redirect, render_template, request, session, url_for

from auth import (
    ROLE_LABELS,
    LoginError,
    authenticate,
    can_manage_branch,
    current_user,
    is_staff,
    safe_next_url,
)
from booking import (
    MAX_SEATS,
    ORDER_STATUS,
    PAYMENT_METHODS,
    TICKET_TYPES,
    BookingError,
    create_order,
    film_people,
    friendly_booking_error,
    get_order,
    get_showtime,
    list_branches,
    list_films,
    my_orders,
    parse_seat_choices,
    pay_order,
    price_table,
    combo_catalog,
    owned_promotions,
    save_combos,
    apply_promotion,
    upcoming_showtimes,
)
from db import CONN_STR, execute, parse_error, query
from membership import membership_summary
from showtimes import (
    FIELDS,
    VALID_FORMATS,
    build_date_cards,
    dub_label,
    fetch_holding_counts,
    fetch_room_seat_counts,
    fetch_room_timeline,
    fetch_showtime_spans,
    film_poster,
    format_date_dmy,
    format_heading_date,
    format_int_vn,
    search_showtimes,
    showtime_error,
    showtime_options,
)
from stats import (
    MAX_SQL_INT,
    SEAT_MAP_SQL,
    expand_seat_range,
    cleanup_expired_orders,
    format_vnd,
    group_seat_rows,
    load_seat_map,
    parse_bounded_int,
    parse_seat_suggestion,
    reconcile_suggestion_with_seats,
    revenue_stats,
    suggest_seats,
)

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET") or secrets.token_hex(32)

INSERT_SHOWTIME = "EXEC dbo.sp_SuatChieu_Them ?, ?, ?, ?, ?, ?, ?, ?"
UPDATE_SHOWTIME = "EXEC dbo.sp_SuatChieu_Sua ?, ?, ?, ?, ?, ?, ?, ?"
DELETE_SHOWTIME = "EXEC dbo.sp_SuatChieu_Xoa ?"

FILTER_KEYS = ("phim", "chi_nhanh", "dinh_dang", "tu_ngay", "den_ngay", "xem")
_LAST_RESULTS: OrderedDict[str, dict] = OrderedDict()
_MAX_CACHED_SESSIONS = 32


# Khoảng ngày app chấp nhận khi lọc; tránh tràn khi cộng/trừ ngày ở sát 0001-01-01 hoặc 9999-12-31.
DATE_MIN = date(2000, 1, 1)
DATE_MAX = date(2099, 12, 31)


def _session_cache_key() -> str:
    if "csrf_token" not in session:
        session["csrf_token"] = secrets.token_urlsafe(32)
    return session["csrf_token"]


def _save_last_results(rows: list[dict], filters: dict[str, str]) -> None:
    key = _session_cache_key()
    _LAST_RESULTS[key] = {"rows": rows, "filters": dict(filters)}
    _LAST_RESULTS.move_to_end(key)
    while len(_LAST_RESULTS) > _MAX_CACHED_SESSIONS:
        _LAST_RESULTS.popitem(last=False)


def _get_last_entry() -> dict | None:
    return _LAST_RESULTS.get(_session_cache_key())


def _is_valid_date_range(filters: dict[str, str]) -> bool:
    try:
        start = date.fromisoformat(filters.get("tu_ngay", ""))
        end = date.fromisoformat(filters.get("den_ngay", ""))
    except ValueError:
        return False
    return DATE_MIN <= start <= end <= DATE_MAX


def _enrich_and_group_schedule(rows: list[dict], multi_day: bool) -> tuple[list[dict], list[dict], int]:
    """Gắn thông tin giờ từ v_SuatChieuThoiGian và gom nhóm theo phòng cho Lưới giờ."""
    if not rows:
        return [], [], 0
    try:
        spans = fetch_showtime_spans(rows)
    except pyodbc.Error:
        spans = {}
    try:
        holding_map = fetch_holding_counts([str(r.get("MaSuatChieu", "")) for r in rows])
    except pyodbc.Error:
        holding_map = {}
    try:
        seat_counts = fetch_room_seat_counts()
    except pyodbc.Error:
        seat_counts = {}
    now = datetime.now()

    enriched = []
    groups_map: OrderedDict[tuple, dict] = OrderedDict()
    distinct_rooms = set()

    for r in rows:
        code = str(r.get("MaSuatChieu") or "").strip()
        sp = spans.get(code)
        start_str = sp["GioBatDau"] if sp else (r["KhungGioChieu"].strftime("%H:%M") if r.get("KhungGioChieu") else "09:00")
        end_str = sp["GioKetThuc"] if sp else (r["GioKetThuc"].strftime("%H:%M") if r.get("GioKetThuc") else "11:00")
        start_min = sp["PhutBatDau"] if sp else 540
        dur_min = sp["ThoiLuongPhut"] if sp else 120

        vis_start = max(540, min(1425, start_min))
        vis_end = max(vis_start + 15, min(1440, start_min + dur_min))
        left_pct = round((vis_start - 540) * 100 / 900, 3)
        width_pct = round((vis_end - vis_start) * 100 / 900, 3)

        branch_key = str(r.get("MaChiNhanh") or "").strip()
        room_key = str(r.get("MaPhong") or "").strip()
        seat_total = seat_counts.get((branch_key, room_key), 0)
        sold_count = int(r.get("SoVeDaBan") or 0)
        fill_pct = min(100, round(sold_count * 100 / seat_total)) if seat_total else None
        phase = ""
        day_val = r.get("NgayChieu")
        if sp and isinstance(day_val, date):
            start_dt = datetime.combine(day_val, datetime.min.time()) + timedelta(minutes=sp["PhutBatDau"])
            end_dt = start_dt + timedelta(minutes=sp["ThoiLuongPhut"])
            if end_dt <= now:
                phase = "past"
            elif start_dt <= now:
                phase = "live"

        item = {
            **r,
            "SoGhe": seat_total,
            "FillPct": fill_pct,
            "Phase": phase,
            "GioBatDauText": start_str,
            "GioKetThucText": end_str,
            "LeftPct": left_pct,
            "WidthPct": width_pct,
            "SoVeDangGiu": holding_map.get(code, 0),
        }
        enriched.append(item)

        branch_code = str(r.get("MaChiNhanh") or "").strip()
        room_code = str(r.get("MaPhong") or "").strip()
        distinct_rooms.add((branch_code, room_code))
        day_val = r.get("NgayChieu")
        g_key = (day_val if multi_day else None, branch_code, room_code)
        if g_key not in groups_map:
            groups_map[g_key] = {
                "MaChiNhanh": branch_code,
                "TenRap": r.get("TenRap", ""),
                "MaPhong": room_code,
                "LoaiPhong": r.get("LoaiPhong", ""),
                "NgayChieu": day_val,
                "NgayISO": day_val.isoformat() if hasattr(day_val, "isoformat") else str(day_val or ""),
                "NgayNgan": day_val.strftime("%d/%m") if hasattr(day_val, "strftime") else "",
                "items": [],
            }
        groups_map[g_key]["items"].append(item)

    return enriched, list(groups_map.values()), len(distinct_rooms)


@app.context_processor
def template_helpers():
    token = _session_cache_key()
    stats_src = request.form if request.method == "POST" else request.args
    raw_trang = stats_src.get("trang", "").strip()
    active_stats_tab = (
        "tim-ghe"
        if (raw_trang == "tim-ghe" or (request.endpoint == "stats" and request.method == "POST" and not raw_trang))
        else "doanh-thu"
    )
    return {
        "csrf_token": token,
        "film_poster": film_poster,
        "dub_label": dub_label,
        "format_vnd": format_vnd,
        "format_dmy": format_date_dmy,
        "format_int_vn": format_int_vn,
        "active_stats_tab": active_stats_tab,
        "current_user": current_user(),
        "is_staff": is_staff(),
        "can_manage_branch": can_manage_branch,
        "role_labels": ROLE_LABELS,
    }


# Giống cgv.vn: ai cũng xem được phim, rạp, suất chiếu; bấm vào một suất để đặt vé thì phải đăng nhập.
PUBLIC_ENDPOINTS = {"login", "static", "health", "home", "film_detail", "cinemas", "cinema_detail"}
STAFF_ENDPOINTS = {"index", "stats", "add_showtime", "edit_showtime", "delete_showtime", "room_schedule_api"}
CUSTOMER_ENDPOINTS = {"order_detail", "my_tickets", "membership", "order_combos", "order_promotion"}


@app.before_request
def require_login():
    """Mọi trang đều bắt đăng nhập; các trang quản lý suất chiếu chỉ dành cho nhân viên."""
    if request.endpoint in PUBLIC_ENDPOINTS or request.endpoint is None:
        return None
    if current_user() is None:
        next_url = request.full_path.rstrip("?") if request.method == "GET" else None
        return redirect(url_for("login", next=next_url))
    if request.endpoint in STAFF_ENDPOINTS and not is_staff():
        if request.endpoint == "room_schedule_api":
            return jsonify(items=[], error="Chỉ nhân viên mới xem được lịch phòng."), 403
        flash("Trang này dành cho nhân viên rạp.", "warning")
        return redirect(url_for("home"), code=303)
    if request.endpoint in CUSTOMER_ENDPOINTS and is_staff():
        flash("Tài khoản nhân viên không đặt vé được. Hãy đăng nhập bằng tài khoản khách hàng.", "warning")
        return redirect(url_for("index"), code=303)
    return None


def _home_for(user: dict | None) -> str:
    return url_for("index") if is_staff(user) else url_for("home")


@app.route("/dang-nhap", methods=["GET", "POST"])
def login():
    if current_user() is not None and request.method == "GET":
        return redirect(safe_next_url(request.args.get("next")) or _home_for(current_user()))
    identifier = ""
    error = None
    status = 200
    if request.method == "POST":
        identifier = request.form.get("tai_khoan", "").strip()
        password = request.form.get("mat_khau", "")
        try:
            user = authenticate(identifier, password)
        except LoginError as exc:
            error = str(exc)
            status = 401
        except pyodbc.Error as exc:
            error = "Không kết nối được CSDL: " + parse_error(exc)[1]
            status = 503
        else:
            next_url = safe_next_url(request.form.get("next"))
            # Đổi phiên khi đăng nhập để chống chiếm phiên (session fixation).
            session.clear()
            session["user"] = user
            session["csrf_token"] = secrets.token_urlsafe(32)
            flash(f"Xin chào {user['ten']}.", "success")
            return redirect(next_url or _home_for(user), code=303)
    return render_template(
        "login.html", tai_khoan=identifier, error=error,
        next_url=safe_next_url(request.values.get("next")) or "",
    ), status


@app.post("/dang-xuat")
def logout():
    _LAST_RESULTS.pop(session.get("csrf_token", ""), None)
    session.clear()
    flash("Đã đăng xuất.", "success")
    return redirect(url_for("home"), code=303)


@app.before_request
def check_form_token():
    if request.method == "POST":
        token = session.get("csrf_token")
        if not token or not secrets.compare_digest(token.encode(), request.form.get("csrf_token", "").encode()):
            abort(400, "Phiên gửi biểu mẫu đã hết hạn. Hãy tải lại trang và thử lại.")


@app.get("/quan-ly")
def index():
    today = date.today()
    view_mode = "luoi" if request.args.get("xem") == "luoi" else "bang"
    default_day = today.isoformat()

    filters = {
        "phim": request.args.get("phim", "").strip(),
        "chi_nhanh": request.args.get("chi_nhanh", "").strip(),
        "dinh_dang": request.args.get("dinh_dang", "").strip(),
        "tu_ngay": request.args.get("tu_ngay", "").strip() or default_day,
        "den_ngay": request.args.get("den_ngay", "").strip() or default_day,
        "xem": view_mode,
    }
    if filters["dinh_dang"] not in ("", *VALID_FORMATS):
        filters["dinh_dang"] = ""

    delete_error = session.pop("delete_modal_error", None)

    date_error = None
    from_date = None
    to_date = None
    try:
        from_date = date.fromisoformat(filters["tu_ngay"])
        to_date = date.fromisoformat(filters["den_ngay"])
    except ValueError:
        date_error = "Định dạng ngày không hợp lệ."
        from_date = to_date = None  # tu_ngay có thể đã đọc được trước khi den_ngay lỗi
    else:
        if not (DATE_MIN <= from_date <= DATE_MAX and DATE_MIN <= to_date <= DATE_MAX):
            date_error = (f"Ngày phải nằm trong khoảng {DATE_MIN.strftime('%d/%m/%Y')} "
                          f"đến {DATE_MAX.strftime('%d/%m/%Y')}.")
            from_date = to_date = None
        elif from_date > to_date:
            date_error = "Từ ngày phải ≤ Đến ngày"

    ref_day = from_date or today
    if today <= ref_day <= today + timedelta(days=6):
        strip_start = today
    else:
        strip_start = ref_day - timedelta(days=3)
    date_cards = build_date_cards(strip_start, 7)

    prev_day_iso = (ref_day - timedelta(days=1)).isoformat()
    next_day_iso = (ref_day + timedelta(days=1)).isoformat()
    if not date_error and from_date == to_date:
        heading_title = format_heading_date(from_date)
    elif not date_error and from_date and to_date:
        heading_title = f"{from_date.strftime('%d/%m/%Y')} – {to_date.strftime('%d/%m/%Y')}"
    else:
        heading_title = format_heading_date(today)

    try:
        options = showtime_options()
    except pyodbc.Error as error:
        return render_template(
            "index.html",
            error=showtime_error(error)[1],
            filters=filters,
            delete_filters=filters,
            options={"films": [], "branches": [], "rooms": []},
            date_cards=date_cards,
            formats=VALID_FORMATS,
            rows=[],
            room_groups=[],
            distinct_room_count=0,
            view_mode=view_mode,
            heading_title=heading_title,
            prev_day_iso=prev_day_iso,
            next_day_iso=next_day_iso,
            today_iso=today.isoformat(),
            active_day=None,
            delete_error=delete_error,
        ), 503

    selected_film_name = ""
    for film in options["films"]:
        if film["MaPhim"] == filters["phim"]:
            selected_film_name = film["TenPhim"]
            break
    if filters["phim"] and not selected_film_name:
        selected_film_name = filters["phim"]

    showing_previous = False
    error_message = None
    status = 200
    delete_filters = filters
    if date_error:
        last_entry = _get_last_entry()
        if last_entry is not None:
            rows = last_entry["rows"]
            delete_filters = last_entry["filters"]
            showing_previous = True
        else:
            rows = []
        status = 422
    else:
        try:
            rows = search_showtimes(
                from_date,
                to_date,
                film=filters["phim"] or None,
                branch=filters["chi_nhanh"] or None,
                format_code=filters["dinh_dang"] or None,
            )
            _save_last_results(rows, filters)
        except pyodbc.Error as error:
            rows = []
            error_message = showtime_error(error)[1]
            status = 503

    active_day = filters["tu_ngay"] if (not date_error and filters["tu_ngay"] == filters["den_ngay"]) else None
    enriched_rows, room_groups, distinct_room_count = _enrich_and_group_schedule(rows, multi_day=(active_day is None))

    return render_template(
        "index.html",
        rows=enriched_rows,
        room_groups=room_groups,
        distinct_room_count=distinct_room_count,
        view_mode=view_mode,
        heading_title=heading_title,
        prev_day_iso=prev_day_iso,
        next_day_iso=next_day_iso,
        today_iso=today.isoformat(),
        error=error_message,
        date_error=date_error,
        showing_previous=showing_previous,
        filters=filters,
        delete_filters=delete_filters,
        selected_film_name=selected_film_name,
        options=options,
        date_cards=date_cards,
        active_day=active_day,
        formats=VALID_FORMATS,
        delete_error=delete_error,
    ), status


@app.get("/suat-chieu/lich-phong")
def room_schedule_api():
    """Endpoint GET chỉ đọc lấy các suất trong ngày của một phòng từ dbo.v_SuatChieuThoiGian."""
    branch = request.args.get("chi_nhanh", "").strip()
    room = request.args.get("phong", "").strip()
    raw_day = request.args.get("ngay", "").strip()
    try:
        parsed_day = date.fromisoformat(raw_day)
    except ValueError:
        return jsonify(items=[]), 200
    if not branch or not room:
        return jsonify(items=[]), 200
    try:
        items = fetch_room_timeline(branch, room, parsed_day)
        return jsonify(items=items), 200
    except pyodbc.Error as error:
        return jsonify(items=[], error=showtime_error(error)[1]), 503


@app.route("/suat-chieu/them", methods=["GET", "POST"])
def add_showtime():
    return showtime_form()


def _normalize_code(ma) -> str:
    """Chuẩn hóa mã suất như SQL Server so sánh (bỏ khoảng trắng hai đầu, không phân biệt hoa thường)."""
    return str(ma or "").strip().upper()


@app.route("/suat-chieu/<ma>/sua", methods=["GET", "POST"])
def edit_showtime(ma):
    return showtime_form(_normalize_code(ma))


def find_showtime(ma):
    # Ưu tiên ngày của dòng được chọn. Link trực tiếp vẫn tìm được suất ngoài ngày hiện tại.
    day = request.args.get("ngay", type=date.fromisoformat) or date.today()
    key = _normalize_code(ma)
    date_ranges = [(day, day), (date(2000, 1, 1), date(2099, 12, 31))]
    for start, end in date_ranges:
        for row in search_showtimes(start, end):
            if _normalize_code(row["MaSuatChieu"]) == key:
                return row
    return None


def _branch_denied_message() -> str:
    user = current_user() or {}
    branch = user.get("ten_chi_nhanh") or user.get("chi_nhanh") or ""
    return f"Bạn chỉ được thêm, sửa, xóa suất chiếu của chi nhánh mình ({branch})."


def _guard_showtime_branch(ma, for_form=True):
    """Chỉ cho đi tiếp khi xác minh được suất thuộc chi nhánh của nhân viên.

    Không tìm thấy suất thì trả 404, truy vấn kiểm tra lỗi thì trả 503: không xác minh được
    thì không cho gọi thủ tục sửa/xóa. Trả về response nếu bị chặn, None nếu được đi tiếp.
    """
    try:
        owner_row = find_showtime(ma)
    except pyodbc.Error as error:
        message = "Không xác minh được suất chiếu: " + showtime_error(error)[1]
        if for_form:
            return render_template("showtime_form.html", ma=ma, banner=message), 503
        abort(503, message)
    if owner_row is None:
        if for_form:
            return render_template("showtime_form.html", ma=ma, banner="Không tìm thấy suất chiếu."), 404
        abort(404, "Không tìm thấy suất chiếu.")
    if not can_manage_branch(owner_row["MaChiNhanh"]):
        flash(_branch_denied_message(), "warning")
        return redirect(url_for("index"), code=303)
    return None


def showtime_form(ma=None):
    if ma:
        blocked = _guard_showtime_branch(ma)
        if blocked is not None:
            return blocked
    values = {"LongTieng": "N"}
    if not ma and request.method == "GET":
        prefill_map = {
            "MaChiNhanh": request.args.get("chi_nhanh", "").strip(),
            "MaPhong": request.args.get("phong", "").strip(),
            "NgayChieu": request.args.get("ngay", "").strip(),
            "KhungGioChieu": request.args.get("gio", "").strip(),
            "MaPhim": request.args.get("phim", "").strip(),
            "DinhDangChieu": request.args.get("dinh_dang", "").strip(),
        }
        for k, v in prefill_map.items():
            if v:
                values[k] = v
        # Nhân viên chỉ thêm suất cho chi nhánh mình, nên luôn điền sẵn chi nhánh đó.
        own_branch = (current_user() or {}).get("chi_nhanh")
        if own_branch and values.get("MaChiNhanh") != own_branch:
            values["MaChiNhanh"] = own_branch
            values.pop("MaPhong", None)

    field_errors = {}
    banner = None
    status = 200
    if request.method == "POST":
        values = {field: request.form.get(field, "").strip() for field in FIELDS}
        if ma:
            values["MaSuatChieu"] = ma
        # Giới hạn kích thước để SQL Server không cắt chuỗi trước khi thủ tục kiểm tra.
        for field, limit in (("MaSuatChieu", 10), ("MaPhim", 10), ("MaChiNhanh", 10),
                             ("MaPhong", 5), ("DinhDangChieu", 4), ("LongTieng", 1)):
            if len(values[field]) > limit:
                field_errors[field] = f"{FIELDS[field]} chỉ được tối đa {limit} ký tự."
                break
        if not field_errors and not can_manage_branch(values["MaChiNhanh"]):
            field_errors["MaChiNhanh"] = _branch_denied_message()
        if not field_errors:
            try:
                execute(
                    UPDATE_SHOWTIME if ma else INSERT_SHOWTIME,
                    tuple(values[field] or None for field in FIELDS),
                )
            except pyodbc.Error as error:
                fields, message = showtime_error(error)
                if not fields and parse_error(error)[0] == 52201:
                    fields = ("KhungGioChieu",)
                field_errors = dict.fromkeys(fields, message)
                if not fields:
                    banner = message
            else:
                flash(f"Đã lưu suất chiếu {values['MaSuatChieu']}", "success")
                saved_day = values["NgayChieu"]
                return redirect(url_for("index", tu_ngay=saved_day, den_ngay=saved_day), code=303)
        status = 422

    if ma:
        # Dọn đơn giữ chỗ quá hạn trước khi đếm vé, để form không bị khóa bởi vé đã hết hạn.
        try:
            cleanup_expired_orders()
        except pyodbc.Error:
            pass
    try:
        row = find_showtime(ma) if ma else None
        if ma and row is None and request.method == "GET":
            return render_template("showtime_form.html", ma=ma, banner="Không tìm thấy suất chiếu."), 404
        options = showtime_options()
        own_branch = (current_user() or {}).get("chi_nhanh")
        if own_branch:
            options = {
                **options,
                "branches": [b for b in options["branches"] if str(b["MaChiNhanh"]).strip() == own_branch],
                "rooms": [r for r in options["rooms"] if str(r["MaChiNhanh"]).strip() == own_branch],
            }
    except pyodbc.Error as error:
        return render_template("showtime_form.html", ma=ma, banner=banner or showtime_error(error)[1]), 503

    try:
        seat_counts = fetch_room_seat_counts()
    except pyodbc.Error:
        seat_counts = {}
    if seat_counts and options.get("rooms"):
        options = {
            **options,
            "rooms": [
                {
                    **rm,
                    "SoGhe": seat_counts.get((str(rm.get("MaChiNhanh", "")).strip(), str(rm.get("MaPhong", "")).strip()), 0),
                }
                for rm in options["rooms"]
            ],
        }

    sold_tickets = int(row["SoVeDaBan"] or 0) if row else 0
    holding_tickets = 0
    if row:
        # sp_SuatChieu_Sua/_Xoa của N2 chặn cả vé đang giữ chỗ còn hạn (52010/52011), nên form khóa theo cả hai.
        try:
            holding_tickets = fetch_holding_counts([ma]).get(str(ma).strip(), 0)
        except pyodbc.Error:
            holding_tickets = 0
    sold = sold_tickets + holding_tickets
    if row and (sold or request.method == "GET"):
        # Khi đã có vé, trả lại các giá trị trong CSDL cho những ô bị khóa.
        for field in FIELDS:
            if field != "LongTieng" or request.method == "GET":
                values[field] = str(row[field])

    initial_timeline = []
    sel_branch = values.get("MaChiNhanh", "").strip()
    sel_room = values.get("MaPhong", "").strip()
    sel_day_raw = values.get("NgayChieu", "").strip()
    if sel_branch and sel_room and sel_day_raw:
        try:
            sel_day = date.fromisoformat(sel_day_raw[:10])
            initial_timeline = fetch_room_timeline(sel_branch, sel_room, sel_day)
        except (ValueError, pyodbc.Error):
            initial_timeline = []

    return render_template(
        "showtime_form.html", ma=ma, values=values, sold=sold, sold_tickets=sold_tickets,
        holding_tickets=holding_tickets, options=options,
        field_errors=field_errors, banner=banner, error_toast=banner,
        initial_timeline=initial_timeline,
    ), status


@app.post("/suat-chieu/<ma>/xoa")
def delete_showtime(ma):
    ma = _normalize_code(ma)
    blocked = _guard_showtime_branch(ma, for_form=False)
    if blocked is not None:
        return blocked
    source = request.form.get("source", "edit")
    kept_filters = {
        key: request.form.get(key, "").strip()
        for key in FILTER_KEYS
        if request.form.get(key, "").strip()
    }
    if kept_filters.get("xem") not in ("luoi", "bang"):
        kept_filters.pop("xem", None)
    if source == "index" and not _is_valid_date_range(kept_filters):
        last_entry = _get_last_entry()
        if last_entry is not None:
            kept_filters = {
                key: value
                for key, value in last_entry["filters"].items()
                if value
            }
        else:
            kept_filters = {}
    try:
        execute(DELETE_SHOWTIME, (ma,))
    except pyodbc.Error as error:
        message = showtime_error(error)[1]
        flash(message, "danger")
        if source == "index":
            session["delete_modal_error"] = {
                "ma": ma,
                "message": message,
                "summary": request.form.get("summary", "").strip(),
            }
            return redirect(url_for("index", **kept_filters), code=303)
        return redirect(url_for("edit_showtime", ma=ma, ngay=request.args.get("ngay")), code=303)
    flash(f"Đã xóa suất chiếu {ma}", "success")
    if source == "index":
        _LAST_RESULTS.pop(_session_cache_key(), None)
        return redirect(url_for("index", **kept_filters), code=303)
    return redirect(url_for("index"), code=303)


@app.route("/thong-ke", methods=["GET", "POST"])
def stats():
    today = date.today()
    src = request.form if request.method == "POST" else request.args
    is_suggest_post = request.method == "POST"
    raw_trang = src.get("trang", "").strip()
    active_tab = "tim-ghe" if (raw_trang == "tim-ghe" or (is_suggest_post and not raw_trang)) else "doanh-thu"
    if active_tab == "doanh-thu" and not is_staff():
        if raw_trang == "doanh-thu":
            flash("Chỉ nhân viên mới xem được doanh thu.", "warning")
        return redirect(url_for("stats", trang="tim-ghe"), code=303)

    rev_filters = {
        "tu_ngay": src.get("tu_ngay", "").strip() or today.replace(day=1).isoformat(),
        "den_ngay": src.get("den_ngay", "").strip() or today.isoformat(),
        "chi_nhanh": src.get("chi_nhanh", "").strip(),
        "so_ve_toi_thieu": src["so_ve_toi_thieu"].strip() if "so_ve_toi_thieu" in src else "0",
    }
    selected_suat = src.get("suat", "").strip()
    if is_suggest_post:
        so_ghe_raw = src.get("so_ghe", "").strip()
    else:
        so_ghe_raw = src["so_ghe"].strip() if "so_ghe" in src else "2"

    branches = []
    showtime_list = []
    page_error = None
    status = 200
    try:
        branches = showtime_options()["branches"]
        showtime_list = search_showtimes(date(2000, 1, 1), date(2099, 12, 31))
    except pyodbc.Error as error:
        page_error = showtime_error(error)[1]
        status = 503

    # --- Phần A: Thống kê doanh thu phim (chỉ đọc) ---
    rev_date_error = None
    min_tickets_error = None
    rev_error = None
    revenue_rows = []
    max_revenue = 0
    total_revenue = 0
    all_zero_revenue = False

    from_date = to_date = None
    try:
        from_date = date.fromisoformat(rev_filters["tu_ngay"])
        to_date = date.fromisoformat(rev_filters["den_ngay"])
    except ValueError:
        rev_date_error = "Định dạng ngày không hợp lệ."
    else:
        if from_date > to_date:
            rev_date_error = "Từ ngày phải ≤ Đến ngày"

    min_tickets = parse_bounded_int(rev_filters["so_ve_toi_thieu"], 0, MAX_SQL_INT)
    if min_tickets is None:
        min_tickets_error = "Số vé tối thiểu phải là số nguyên từ 0 đến 2.147.483.647."

    if rev_date_error or min_tickets_error:
        if active_tab == "doanh-thu":
            status = 422
    elif not page_error and active_tab == "doanh-thu":
        try:
            raw_rev = revenue_stats(
                from_date,
                to_date,
                branch=rev_filters["chi_nhanh"] or None,
                min_tickets=min_tickets,
            )
            max_revenue = max((int(r.get("DoanhThuVe") or 0) for r in raw_rev), default=0)
            all_zero_revenue = bool(raw_rev) and max_revenue == 0
            for r in raw_rev:
                rev_val = int(r.get("DoanhThuVe") or 0)
                total_revenue += rev_val
                pct = round(rev_val * 100 / max_revenue, 2) if max_revenue > 0 else 0
                revenue_rows.append({**r, "DoanhThuVe": rev_val, "bar_pct": pct})
        except pyodbc.Error as error:
            rev_error = showtime_error(error)[1]
            status = 503

    # --- Phần B: Sơ đồ ghế & Gợi ý ghế ---
    if not is_suggest_post and not selected_suat and showtime_list:
        selected_suat = showtime_list[0]["MaSuatChieu"]
    selected_row = next((r for r in showtime_list if r["MaSuatChieu"] == selected_suat), None)

    suat_error = None
    seat_count_error = None
    seat_count = parse_bounded_int(so_ghe_raw, 1, 10)
    if is_suggest_post:
        if not selected_suat:
            suat_error = "Vui lòng chọn suất chiếu."
        elif len(selected_suat) > 10:
            suat_error = "Mã suất chiếu tối đa 10 ký tự."
        if seat_count is None:
            seat_count_error = "Số ghế phải là số nguyên từ 1 đến 10."
        if suat_error or seat_count_error:
            status = 422
    elif active_tab == "tim-ghe" and "so_ghe" in src and seat_count is None:
        seat_count_error = "Số ghế phải là số nguyên từ 1 đến 10."
        status = 422

    suggestion = None
    raw_suggest_text = None
    seat_rows = []
    seat_map_error = None
    is_sample_map = False

    if not page_error and active_tab == "tim-ghe":
        try:
            map_suat = selected_suat if (selected_suat and not suat_error) else ""
            will_suggest = is_suggest_post and not suat_error and not seat_count_error
            if map_suat or will_suggest:
                # Dọn đơn quá hạn đúng một lần, trước khi gợi ý ghế và trước khi tải sơ đồ (GET lẫn POST)
                cleanup_expired_orders()
            if will_suggest:
                raw_suggest = suggest_seats(selected_suat, seat_count)
                raw_suggest_text = None if raw_suggest is None else str(raw_suggest).strip()
                suggestion = parse_seat_suggestion(raw_suggest, seat_count)

            # Đọc sơ đồ ghế sau khi đã dọn đơn (và sau khi gợi ý, để đối chiếu dãy gợi ý)
            if map_suat:
                room_code = selected_row["MaPhong"] if selected_row else "P01"
                seats, is_sample_map = load_seat_map(map_suat, room_code=room_code)
                suggestion = reconcile_suggestion_with_seats(suggestion, seats)
                suggested_codes = suggestion["seats"] if suggestion else set()
                seat_rows = group_seat_rows(seats, suggested_codes)
        except pyodbc.Error as error:
            seat_map_error = showtime_error(error)[1]
            if suggestion and suggestion.get("kind") == "found":
                suggestion = {
                    "kind": "stale",
                    "seats": set(),
                    "title": "Chưa đối chiếu được dãy ghế",
                    "message": "Không tải được sơ đồ ghế để kiểm tra trạng thái trống của dãy gợi ý. Hãy thử lại.",
                }
            status = 503

    return render_template(
        "stats.html",
        active_tab=active_tab,
        page_error=page_error,
        branches=branches,
        rev_filters=rev_filters,
        rev_date_error=rev_date_error,
        min_tickets_error=min_tickets_error,
        min_tickets_val=min_tickets if min_tickets is not None else 0,
        rev_error=rev_error,
        revenue_rows=revenue_rows,
        total_revenue=total_revenue,
        all_zero_revenue=all_zero_revenue,
        showtime_list=showtime_list,
        selected_suat=selected_suat,
        selected_row=selected_row,
        suat_error=suat_error,
        so_ghe_raw=so_ghe_raw,
        seat_count_error=seat_count_error,
        suggestion=suggestion,
        raw_suggest_text=raw_suggest_text,
        seat_rows=seat_rows,
        seat_map_error=seat_map_error,
        is_sample_map=is_sample_map,
    ), status


# ======================= PHẦN KHÁCH HÀNG (giống cgv.vn) =======================
WEEKDAY_SHORT = ("Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "CN")


def _day_strip(showtimes: list[dict], requested: str | None, count: int = 7):
    """Dải 7 ngày từ hôm nay; ngày được chọn mặc định là ngày đầu tiên còn suất."""
    today = date.today()
    days_with_shows = {r["NgayChieu"] for r in showtimes}
    try:
        selected = date.fromisoformat(requested) if requested else None
    except ValueError:
        selected = None
    # Khách chỉ xem lịch chiếu sắp tới: ngày ngoài [hôm nay, hôm nay + 1 năm] coi như không chọn.
    if selected is not None and not (today <= selected <= today + timedelta(days=366)):
        selected = None
    if selected is None:
        selected = min(days_with_shows) if days_with_shows else today
    strip_start = today if selected < today + timedelta(days=count) else selected
    days = []
    for i in range(count):
        d = strip_start + timedelta(days=i)
        days.append({
            "iso": d.isoformat(),
            "thu": "Hôm nay" if d == today else WEEKDAY_SHORT[d.weekday()],
            "ngay": d.strftime("%d/%m"),
            "has_shows": d in days_with_shows,
            "active": d == selected,
        })
    return selected, days


def _group_showtimes(rows: list[dict], key: str, label: str) -> list[dict]:
    groups: OrderedDict[str, dict] = OrderedDict()
    for r in rows:
        k = str(r[key]).strip()
        if k not in groups:
            groups[k] = {"ma": k, "ten": r[label], "items": [], "first": r}
        groups[k]["items"].append(r)
    return list(groups.values())


def _public_error(error: pyodbc.Error) -> str:
    return "Chưa kết nối được dữ liệu rạp: " + parse_error(error)[1]


@app.get("/")
def home():
    today = date.today()
    try:
        films = list_films()
    except pyodbc.Error as error:
        return render_template("home.html", now_showing=[], coming=[], error=_public_error(error)), 503
    now_showing = [f for f in films if f["NgayKhoiChieu"] <= today]
    coming = [f for f in films if f["NgayKhoiChieu"] > today]
    return render_template("home.html", now_showing=now_showing, coming=coming, error=None)


@app.get("/phim/<ma>")
def film_detail(ma):
    try:
        rows = list_films(ma)
        if not rows:
            abort(404)
        film = rows[0]
        people = film_people(film["MaPhim"])
        all_shows = upcoming_showtimes(film=film["MaPhim"])
    except pyodbc.Error as error:
        return render_template("film_detail.html", film=None, error=_public_error(error)), 503
    selected, days = _day_strip(all_shows, request.args.get("ngay"))
    day_shows = [r for r in all_shows if r["NgayChieu"] == selected]
    return render_template(
        "film_detail.html", film=film, people=people, days=days, selected_day=selected,
        branches=_group_showtimes(day_shows, "MaChiNhanh", "TenRap"), error=None,
    )


@app.get("/rap")
def cinemas():
    try:
        branches = list_branches()
    except pyodbc.Error as error:
        return render_template("cinemas.html", branches=[], error=_public_error(error)), 503
    return render_template("cinemas.html", branches=branches, error=None)


@app.get("/rap/<ma>")
def cinema_detail(ma):
    try:
        rows = list_branches(ma)
        if not rows:
            abort(404)
        branch = rows[0]
        all_shows = upcoming_showtimes(branch=branch["MaChiNhanh"])
    except pyodbc.Error as error:
        return render_template("cinema_detail.html", branch=None, error=_public_error(error)), 503
    selected, days = _day_strip(all_shows, request.args.get("ngay"))
    day_shows = [r for r in all_shows if r["NgayChieu"] == selected]
    return render_template(
        "cinema_detail.html", branch=branch, days=days, selected_day=selected,
        films=_group_showtimes(day_shows, "MaPhim", "TenPhim"), error=None,
    )


@app.route("/dat-ve/<ma>", methods=["GET", "POST"])
def book_showtime(ma):
    """Chọn ghế cho một suất. Xem thì cần đăng nhập; đặt thì phải là khách hàng."""
    user = current_user()
    form_error = None
    status = 200
    chosen = []
    if request.method == "POST":
        if is_staff(user):
            flash("Tài khoản nhân viên không đặt vé được. Hãy đăng nhập bằng tài khoản khách hàng.", "warning")
            return redirect(url_for("book_showtime", ma=ma), code=303)
        seats_raw = request.form.get("ghe", "")
        types = {k[len("loai_"):].upper(): v for k, v in request.form.items() if k.startswith("loai_")}
        try:
            choices = parse_seat_choices(seats_raw, types)
            chosen = [seat for seat, _ in choices]
            cleanup_expired_orders()
            order_code = create_order(user["ma"], ma, choices)
        except BookingError as exc:
            form_error, status = str(exc), 422
        except pyodbc.Error as error:
            code, message = parse_error(error)
            form_error, status = friendly_booking_error(code, message), 409
        else:
            flash(f"Đã giữ {len(choices)} ghế cho bạn. Hãy thanh toán trước khi hết giờ giữ chỗ.", "success")
            return redirect(url_for("order_combos", ma=order_code), code=303)

    try:
        if request.method == "GET":
            cleanup_expired_orders()
        showtime = get_showtime(ma)
        if showtime is None:
            abort(404)
        seat_rows = group_seat_rows(query(SEAT_MAP_SQL, (ma,)))
        prices = price_table(ma)
    except pyodbc.Error as error:
        return render_template("booking.html", showtime=None, error=_public_error(error)), 503
    return render_template(
        "booking.html", showtime=showtime, seat_rows=seat_rows, prices=prices,
        ticket_types=TICKET_TYPES, max_seats=MAX_SEATS, form_error=form_error,
        chosen=chosen, error=None,
    ), status


@app.get("/dat-ve/<ma>/goi-y")
def suggest_for_booking(ma):
    """Gợi ý dãy ghế liền nhau cho khách bằng hàm câu 2.4 dbo.fn_GoiYGheLienTiep."""
    count = parse_bounded_int(request.args.get("so_ghe", ""), 1, 10)
    if count is None:
        return jsonify(seats=[], message="Số ghế phải từ 1 đến 10."), 422
    try:
        cleanup_expired_orders()
        raw = suggest_seats(ma, count)
    except pyodbc.Error as error:
        return jsonify(seats=[], message=parse_error(error)[1]), 503
    text = "" if raw is None else str(raw).strip()
    if not text:
        return jsonify(seats=[], message=f"Không còn {count} ghế trống liền nhau trong cùng một hàng.")
    if text.startswith("Lỗi"):
        return jsonify(seats=[], message=text)
    seats, display = expand_seat_range(text)
    return jsonify(seats=sorted(seats), message=f"Gợi ý {display}", raw=text)


def _payment_state_response(order):
    """Cùng quyết định cho trạng thái trước và sau lệnh thanh toán."""
    if order['TrangThai'] == 'DA_THANH_TOAN':
        flash('Đơn đã được thanh toán. Vé của bạn đã sẵn sàng.', 'success')
        return redirect(url_for('order_detail', ma=order['MaDonHang']), code=303), None
    if order['TrangThai'] == 'HET_HAN' or order['ConLaiGiay'] <= 0:
        return None, friendly_booking_error(51008, '')
    return None, None


@app.route("/don-hang/<ma>", methods=["GET", "POST"])
def order_detail(ma):
    user = current_user()
    pay_error = None
    status = 200
    try:
        cleanup_expired_orders()
        order = get_order(ma, user["ma"])
        if order is None:
            abort(404)
    except pyodbc.Error as error:
        return render_template("order.html", order=None, error=_public_error(error)), 503
    if request.method == "POST":
        response, pay_error = _payment_state_response(order)
        if response is not None:
            return response
        if pay_error:
            status = 409
        else:
            method = request.form.get("phuong_thuc", "").strip().upper()
            try:
                if len(request.form.getlist('expected_total')) != 1:
                    raise BookingError('Vui lòng tải lại trang để xác nhận tổng tiền thanh toán.')
                pay_order(ma, user["ma"], method, request.form['expected_total'])
            except BookingError as exc:
                pay_error, status = str(exc), 422
            except pyodbc.Error as error:
                code, message = parse_error(error)
                if code == 54104:
                    abort(404)
                pay_error, status = friendly_booking_error(code, message), 409
            else:
                flash("Thanh toán thành công. Vé của bạn đã sẵn sàng.", "success")
                return redirect(url_for("order_detail", ma=ma), code=303)
    try:
        order = get_order(ma, user["ma"])
        if order is None:
            abort(404)
        if request.method == 'POST':
            response, state_error = _payment_state_response(order)
            if response is not None:
                return response
            if state_error:
                pay_error, status = state_error, 409
        showtime = get_showtime(order["tickets"][0]["MaSuatChieu"]) if order["tickets"] else None
        promotions = owned_promotions(ma, user["ma"]) if order["TrangThai"] == 'CHO_THANH_TOAN' else []
    except pyodbc.Error as error:
        return render_template("order.html", order=None, error=_public_error(error)), 503
    return render_template(
        "order.html", order=order, showtime=showtime, pay_error=pay_error,
        promotions=promotions,
        payment_methods=PAYMENT_METHODS, order_status=ORDER_STATUS, ticket_types=TICKET_TYPES, error=None,
    ), status


@app.route("/don-hang/<ma>/combo", methods=["GET", "POST"])
def order_combos(ma):
    user = current_user()
    order = None
    form_error, status = None, 200
    try:
        cleanup_expired_orders()
        order = get_order(ma, user["ma"])
        if order is None:
            abort(404)
        if order['TrangThai'] != 'CHO_THANH_TOAN' or order['ConLaiGiay'] <= 0:
            return redirect(url_for('order_detail', ma=ma), code=303)
        if request.method == 'POST':
            try:
                save_combos(ma, user['ma'], request.form)
            except BookingError as error:
                form_error, status = str(error), 422
            except pyodbc.Error as error:
                code, message = parse_error(error)
                if code == 54104:
                    abort(404)
                form_error, status = friendly_booking_error(code, message), 409
            else:
                return redirect(url_for('order_detail', ma=ma), code=303)
        catalog = combo_catalog(ma, user['ma'])
        if form_error:
            for item in catalog:
                raw = request.form.get('combo_' + item['MaCombo'], '')
                if raw.isascii() and raw.isdigit() and len(raw) <= 10 and int(raw) <= 2147483647:
                    item['SoLuong'] = int(raw)
        showtime = get_showtime(order['tickets'][0]['MaSuatChieu']) if order['tickets'] else None
    except pyodbc.Error as error:
        return render_template('combos.html', error=_public_error(error), order=None), 503
    return render_template('combos.html', order=order, catalog=catalog, showtime=showtime,
                           form_error=form_error, error=None), status


@app.post('/don-hang/<ma>/khuyen-mai')
def order_promotion(ma):
    try:
        order = get_order(ma, current_user()['ma'])
        if order is None:
            abort(404)
        if len(request.form.getlist('khuyen_mai')) != 1:
            raise BookingError('Hãy chọn một ưu đãi hoặc Không dùng ưu đãi.')
        apply_promotion(ma, current_user()['ma'], request.form.get('khuyen_mai', ''))
    except BookingError as error:
        flash(str(error), 'danger')
    except pyodbc.Error as error:
        code, message = parse_error(error)
        if code == 54104:
            abort(404)
        flash(friendly_booking_error(code, message), 'danger')
    return redirect(url_for('order_detail', ma=ma), code=303)


@app.get("/ve-cua-toi")
def my_tickets():
    try:
        cleanup_expired_orders()
        orders = my_orders(current_user()["ma"])
    except pyodbc.Error as error:
        return render_template("my_tickets.html", orders=[], error=_public_error(error)), 503
    return render_template("my_tickets.html", orders=orders, order_status=ORDER_STATUS,
                           payment_methods=PAYMENT_METHODS, error=None)


@app.get("/thanh-vien")
def membership():
    year = date.today().year
    try:
        member = membership_summary(current_user()["ma"], year)
    except pyodbc.Error as error:
        return render_template("membership.html", member=None, year=year, error=_public_error(error)), 503
    if member is None:
        abort(404)
    return render_template("membership.html", member=member, year=year, error=None)


@app.get("/health")
def health():
    """Kiểm tra đường đi Flask → pyodbc → ODBC Driver → SQL Server."""
    try:
        info = query(
            "SELECT @@SERVERNAME AS may_chu, DB_NAME() AS csdl, "
            "CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(50)) AS phien_ban, "
            "(SELECT COUNT(*) FROM sys.tables) AS so_bang"
        )[0]
        return jsonify(ket_noi="OK", **info)
    except pyodbc.Error as e:
        ma, thong_bao = parse_error(e)
        # Ẩn mật khẩu khi in chuỗi kết nối ra màn hình
        safe = ";".join(p for p in CONN_STR.split(";") if not p.upper().startswith("PWD="))
        return jsonify(ket_noi="LOI", ma_loi=ma, thong_bao=thong_bao, chuoi_ket_noi=safe), 500


if __name__ == "__main__":
    app.run(debug=True)
