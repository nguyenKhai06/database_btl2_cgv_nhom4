"""Toàn bộ phần nói chuyện với SQL Server nằm ở file này.

Các file khác chỉ gọi query() để đọc dữ liệu và execute() để thêm/sửa/xóa.
Cấu hình lấy từ app/.env (xem .env.example).
"""
import os
import re
from pathlib import Path

import pyodbc
from dotenv import load_dotenv

load_dotenv(Path(__file__).with_name(".env"))


def build_conn_str() -> str:
    driver = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
    server = os.getenv("DB_SERVER", "localhost")
    database = os.getenv("DB_NAME", "CGV_Nhom4")
    user = os.getenv("DB_USER", "").strip()
    password = os.getenv("DB_PASSWORD", "")

    parts = [
        f"DRIVER={{{driver}}}",
        f"SERVER={server}",
        f"DATABASE={database}",
        "TrustServerCertificate=yes",  # SQL Server trên máy cá nhân dùng chứng chỉ tự ký
    ]
    if user:  # SQL Server Authentication (sa / mật khẩu)
        parts += [f"UID={user}", f"PWD={password}"]
    else:     # Windows Authentication: dùng tài khoản Windows đang đăng nhập
        parts.append("Trusted_Connection=yes")
    return ";".join(parts) + ";"


CONN_STR = build_conn_str()


def get_conn() -> pyodbc.Connection:
    return pyodbc.connect(CONN_STR, timeout=5)


def query(sql: str, params=()) -> list[dict]:
    """Chạy câu lệnh hoặc thủ tục trả về dòng; mỗi dòng là một dict {tên cột: giá trị}."""
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        if cur.description is None:  # thủ tục thiếu SET NOCOUNT ON hoặc không trả dòng nào
            return []
        cols = [c[0] for c in cur.description]
        return [dict(zip(cols, row)) for row in cur.fetchall()]
    finally:
        conn.close()


def execute(sql: str, params=()) -> None:
    """Chạy thủ tục thêm/sửa/xóa: commit khi thành công, rollback và ném lỗi khi thất bại."""
    conn = get_conn()
    try:
        conn.cursor().execute(sql, params)
        conn.commit()
    except pyodbc.Error:
        conn.rollback()
        raise
    finally:
        conn.close()


def execute_returning(sql: str, params=()) -> list[dict]:
    """Chạy một lô lệnh ghi dữ liệu có SELECT kết quả ở cuối, rồi commit.

    Đọc hết mọi result set trước khi commit, vì lỗi từ trigger có thể chỉ hiện ra khi
    chuyển sang result set kế tiếp. Lỗi thì rollback toàn bộ và ném lên cho route xử lý.
    """
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        rows: list[dict] = []
        while True:
            if cur.description is not None:
                cols = [c[0] for c in cur.description]
                rows = [dict(zip(cols, row)) for row in cur.fetchall()]
            if not cur.nextset():
                break
        conn.commit()
        return rows
    except pyodbc.Error:
        conn.rollback()
        raise
    finally:
        conn.close()


# Lỗi pyodbc có dạng:
# [42000] [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]Suất chiếu: ... (52007) (SQLExecDirectW)
_SQL_ERR = re.compile(r"\[SQL Server\](?P<msg>.*?)\s*\((?P<code>\d+)\)\s*\(SQL")


def parse_error(e: Exception) -> tuple[int | None, str]:
    """Trả về (mã lỗi, câu thông báo) để hiển thị cho người dùng."""
    raw = str(e.args[1]) if len(getattr(e, "args", ())) > 1 else str(e)
    m = _SQL_ERR.search(raw)
    if m:
        return int(m.group("code")), m.group("msg").strip()
    return None, raw
