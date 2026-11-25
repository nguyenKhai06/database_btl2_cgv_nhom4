"""Ứng dụng Flask của nhóm 4. Chạy: python app.py rồi mở http://127.0.0.1:5000"""
from collections import OrderedDict
from datetime import date, timedelta
import os
import re
import secrets

import pyodbc
from flask import Flask, abort, flash, jsonify, redirect, render_template, request, session, url_for

from db import CONN_STR, execute, parse_error, query
from showtimes import (
    FIELDS,
    VALID_FORMATS,
    build_date_cards,
    dub_label,
    film_poster,
    search_showtimes,
    showtime_error,
    showtime_options,
)
from stats import (
    MAX_SQL_INT,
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

FILTER_KEYS = ("phim", "chi_nhanh", "dinh_dang", "tu_ngay", "den_ngay")
_LAST_RESULTS: OrderedDict[str, dict] = OrderedDict()
_MAX_CACHED_SESSIONS = 32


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
    return start <= end


@app.context_processor
def template_helpers():
    token = _session_cache_key()
    return {
        "csrf_token": token,
        "film_poster": film_poster,
        "dub_label": dub_label,
        "format_vnd": format_vnd,
    }


@app.before_request
def check_form_token():
    if request.method == "POST":
        token = session.get("csrf_token")
        if not token or not secrets.compare_digest(token.encode(), request.form.get("csrf_token", "").encode()):
            abort(400, "Phiên gửi biểu mẫu đã hết hạn. Hãy tải lại trang và thử lại.")


@app.get("/")
def index():
    today = date.today()
    default_from = today.isoformat()
    default_to = (today + timedelta(days=6)).isoformat()

    filters = {
        "phim": request.args.get("phim", "").strip(),
        "chi_nhanh": request.args.get("chi_nhanh", "").strip(),
        "dinh_dang": request.args.get("dinh_dang", "").strip(),
        "tu_ngay": request.args.get("tu_ngay", "").strip() or default_from,
        "den_ngay": request.args.get("den_ngay", "").strip() or default_to,
    }
    if filters["dinh_dang"] not in ("", *VALID_FORMATS):
        filters["dinh_dang"] = ""

    date_cards = build_date_cards(today, 7)
    delete_error = session.pop("delete_modal_error", None)

    try:
        options = showtime_options()
    except pyodbc.Error as error:
        return render_template(
            "index.html",
            error=showtime_error(error)[1],
            filters=filters,
            options={"films": [], "branches": [], "rooms": []},
            date_cards=date_cards,
            formats=VALID_FORMATS,
            rows=[],
            delete_error=delete_error,
        ), 503

    selected_film_name = ""
    for film in options["films"]:
        if film["MaPhim"] == filters["phim"]:
            selected_film_name = film["TenPhim"]
            break
    if filters["phim"] and not selected_film_name:
        selected_film_name = filters["phim"]

    date_error = None
    from_date = None
    to_date = None
    try:
        from_date = date.fromisoformat(filters["tu_ngay"])
        to_date = date.fromisoformat(filters["den_ngay"])
    except ValueError:
        date_error = "Định dạng ngày không hợp lệ."
    else:
        if from_date > to_date:
            date_error = "Từ ngày phải ≤ Đến ngày"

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

    return render_template(
        "index.html",
        rows=rows,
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


@app.route("/suat-chieu/them", methods=["GET", "POST"])
def add_showtime():
    return showtime_form()


@app.route("/suat-chieu/<ma>/sua", methods=["GET", "POST"])
def edit_showtime(ma):
    return showtime_form(ma)


def find_showtime(ma):
    # Ưu tiên ngày của dòng được chọn. Link trực tiếp vẫn tìm được suất ngoài ngày hiện tại.
    day = request.args.get("ngay", type=date.fromisoformat) or date.today()
    key = ma.upper()
    date_ranges = [(day, day), (date(2000, 1, 1), date(2099, 12, 31))]
    for start, end in date_ranges:
        for row in search_showtimes(start, end):
            if row["MaSuatChieu"].upper() == key:
                return row
    return None


def showtime_form(ma=None):
    values = {"LongTieng": "N"}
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
        if not field_errors:
            try:
                execute(
                    UPDATE_SHOWTIME if ma else INSERT_SHOWTIME,
                    tuple(values[field] or None for field in FIELDS),
                )
            except pyodbc.Error as error:
                fields, message = showtime_error(error)
                field_errors = dict.fromkeys(fields, message)
                if not fields:
                    banner = message
            else:
                flash(f"Đã lưu suất chiếu {values['MaSuatChieu']}", "success")
                saved_day = values["NgayChieu"]
                return redirect(url_for("index", tu_ngay=saved_day, den_ngay=saved_day), code=303)
        status = 422

    try:
        row = find_showtime(ma) if ma else None
        if ma and row is None and request.method == "GET":
            return render_template("showtime_form.html", ma=ma, banner="Không tìm thấy suất chiếu."), 404
        options = showtime_options()
    except pyodbc.Error as error:
        return render_template("showtime_form.html", ma=ma, banner=banner or showtime_error(error)[1]), 503

    sold = row["SoVeDaBan"] if row else 0
    if row and (sold or request.method == "GET"):
        # Khi đã có vé, trả lại các giá trị trong CSDL cho những ô bị khóa.
        for field in FIELDS:
            if field != "LongTieng" or request.method == "GET":
                values[field] = str(row[field])
    return render_template(
        "showtime_form.html", ma=ma, values=values, sold=sold, options=options,
        field_errors=field_errors, banner=banner, error_toast=banner,
    ), status


@app.post("/suat-chieu/<ma>/xoa")
def delete_showtime(ma):
    source = request.form.get("source", "edit")
    kept_filters = {
        key: request.form.get(key, "").strip()
        for key in FILTER_KEYS
        if request.form.get(key, "").strip()
    }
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
    rev_filters = {
        "tu_ngay": src.get("tu_ngay", "").strip() or today.replace(day=1).isoformat(),
        "den_ngay": src.get("den_ngay", "").strip() or today.isoformat(),
        "chi_nhanh": src.get("chi_nhanh", "").strip(),
        "so_ve_toi_thieu": src["so_ve_toi_thieu"].strip() if "so_ve_toi_thieu" in src else "0",
    }
    is_suggest_post = request.method == "POST"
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
        status = 422
    elif not page_error:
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
                pct = round(rev_val * 100 / max_revenue, 1) if max_revenue > 0 else 0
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
    elif "so_ghe" in src and seat_count is None:
        seat_count_error = "Số ghế phải là số nguyên từ 1 đến 10."
        status = 422

    suggestion = None
    seat_rows = []
    seat_map_error = None
    is_sample_map = False

    if not page_error:
        try:
            if is_suggest_post and not suat_error and not seat_count_error:
                # Chỉ gọi dọn đơn qua execute() trên POST hợp lệ trước khi gọi hàm gợi ý và đọc sơ đồ
                cleanup_expired_orders()
                raw_suggest = suggest_seats(selected_suat, seat_count)
                suggestion = parse_seat_suggestion(raw_suggest, seat_count)

            # Đọc sơ đồ ghế (chỉ đọc trên GET; trên POST đọc sau khi dọn đơn & gợi ý để đối chiếu)
            map_suat = selected_suat if (selected_suat and not suat_error) else ""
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
        page_error=page_error,
        branches=branches,
        rev_filters=rev_filters,
        rev_date_error=rev_date_error,
        min_tickets_error=min_tickets_error,
        rev_error=rev_error,
        revenue_rows=revenue_rows,
        all_zero_revenue=all_zero_revenue,
        showtime_list=showtime_list,
        selected_suat=selected_suat,
        selected_row=selected_row,
        suat_error=suat_error,
        so_ghe_raw=so_ghe_raw,
        seat_count_error=seat_count_error,
        suggestion=suggestion,
        seat_rows=seat_rows,
        seat_map_error=seat_map_error,
        is_sample_map=is_sample_map,
    ), status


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
