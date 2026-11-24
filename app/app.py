"""Ứng dụng Flask của nhóm 4. Chạy: python app.py rồi mở http://127.0.0.1:5000"""
import os
import secrets
from datetime import date

import pyodbc
from flask import Flask, abort, flash, jsonify, redirect, render_template, request, session, url_for

from db import CONN_STR, execute, parse_error, query
from showtimes import FIELDS, search_showtimes, showtime_error, showtime_options

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET") or secrets.token_hex(32)

INSERT_SHOWTIME = "EXEC dbo.sp_SuatChieu_Them ?, ?, ?, ?, ?, ?, ?, ?"
UPDATE_SHOWTIME = "EXEC dbo.sp_SuatChieu_Sua ?, ?, ?, ?, ?, ?, ?, ?"
DELETE_SHOWTIME = "EXEC dbo.sp_SuatChieu_Xoa ?"


@app.context_processor
def form_token():
    if "csrf_token" not in session:
        session["csrf_token"] = secrets.token_urlsafe(32)
    return {"csrf_token": session["csrf_token"]}


@app.before_request
def check_form_token():
    if request.method == "POST":
        token = session.get("csrf_token")
        if not token or not secrets.compare_digest(token.encode(), request.form.get("csrf_token", "").encode()):
            abort(400, "Phiên gửi biểu mẫu đã hết hạn. Hãy tải lại trang và thử lại.")


@app.get("/")
def index():
    try:
        rows = search_showtimes(date.today(), date.max)
    except pyodbc.Error as error:
        return render_template("index.html", error=showtime_error(error)[1]), 503
    return render_template("index.html", rows=rows)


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
    date_ranges = [(day, day), (date.min, date.max)]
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
                return redirect(url_for("index"), code=303)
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
    try:
        execute(DELETE_SHOWTIME, (ma,))
    except pyodbc.Error as error:
        flash(showtime_error(error)[1], "danger")
        return redirect(url_for("edit_showtime", ma=ma, ngay=request.args.get("ngay")), code=303)
    flash(f"Đã xóa suất chiếu {ma}", "success")
    return redirect(url_for("index"), code=303)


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
