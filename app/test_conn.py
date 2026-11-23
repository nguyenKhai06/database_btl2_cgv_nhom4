"""Kiểm tra nhanh kết nối CSDL từ dòng lệnh: python test_conn.py"""
import sys

import pyodbc

from db import CONN_STR, parse_error, query

print("Driver ODBC đã cài:", pyodbc.drivers())
print("Chuỗi kết nối:", ";".join(p for p in CONN_STR.split(";") if not p.upper().startswith("PWD=")))
try:
    row = query("SELECT @@VERSION AS v, DB_NAME() AS csdl, (SELECT COUNT(*) FROM sys.tables) AS so_bang")[0]
except pyodbc.Error as e:
    ma, msg = parse_error(e)
    print("KẾT NỐI LỖI:", ma, msg)
    sys.exit(1)

print("KẾT NỐI OK")
print("CSDL:", row["csdl"], "| số bảng:", row["so_bang"])
print(row["v"].splitlines()[0])
