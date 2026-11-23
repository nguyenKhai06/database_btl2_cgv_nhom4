"""Ứng dụng Flask của nhóm 4. Chạy: python app.py rồi mở http://127.0.0.1:5000"""
import os

import pyodbc
from flask import Flask, jsonify, render_template

from db import CONN_STR, parse_error, query

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET", "doi-chuoi-nay-khi-nop")


@app.get("/")
def index():
    return render_template("index.html")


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
