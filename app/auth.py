"""Đăng nhập và phân quyền cho app của nhóm 4.

- Đăng nhập bằng email hoặc số điện thoại cùng mật khẩu (báo cáo BTL1, mục 1.2.1).
- NGUOI_DUNG.MatKhau lưu chuỗi băm SHA-256 dạng hex HOA. Seed của N3 băm chuỗi VARCHAR:
  CONVERT(VARCHAR(255), HASHBYTES('SHA2_256', 'Cgv@2026'), 2)
  nên app băm ngay trong SQL với CAST(? AS VARCHAR(255)) để ra đúng cùng chuỗi.
- Vai trò: mã có trong NHAN_VIEN là nhân viên, có trong KHACH_HANG là khách hàng.
  Trigger của N1 (lỗi 52401) bảo đảm một người không thể giữ cả hai vai trò.
- Nhân viên chỉ được thêm, sửa, xóa suất chiếu của chi nhánh mình (NHAN_VIEN.MaChiNhanh).
  Thủ tục của N2 không biết ai đang đăng nhập nên app tự kiểm tra ở phía server.
"""
from urllib.parse import urlsplit

from flask import session

from db import query

ROLE_STAFF = "NHAN_VIEN"
ROLE_CUSTOMER = "KHACH_HANG"
ROLE_LABELS = {ROLE_STAFF: "Nhân viên", ROLE_CUSTOMER: "Khách hàng"}

LOGIN_SQL = """
SELECT nd.MaNguoiDung, nd.Ten,
       CASE WHEN nv.MaNhanVien IS NOT NULL THEN 'NHAN_VIEN'
            WHEN kh.MaKhachHang IS NOT NULL THEN 'KHACH_HANG' END AS VaiTro,
       nv.MaChiNhanh, cn.TenRap,
       CASE WHEN cn.MaNVQuanLy = nd.MaNguoiDung THEN 1 ELSE 0 END AS LaQuanLy
FROM dbo.NGUOI_DUNG AS nd
LEFT JOIN dbo.NHAN_VIEN AS nv ON nv.MaNhanVien = nd.MaNguoiDung
LEFT JOIN dbo.KHACH_HANG AS kh ON kh.MaKhachHang = nd.MaNguoiDung
LEFT JOIN dbo.CHI_NHANH AS cn ON cn.MaChiNhanh = nv.MaChiNhanh
WHERE (nd.Email = ? OR nd.SDT = ?)
  AND nd.MatKhau = CONVERT(VARCHAR(255), HASHBYTES('SHA2_256', CAST(? AS VARCHAR(255))), 2)
"""

SCHEMA_SQL = (
    "SELECT OBJECT_ID(N'dbo.NGUOI_DUNG', N'U') AS NguoiDung, "
    "OBJECT_ID(N'dbo.NHAN_VIEN', N'U') AS NhanVien, "
    "OBJECT_ID(N'dbo.KHACH_HANG', N'U') AS KhachHang"
)


class LoginError(Exception):
    """Lỗi đăng nhập có câu thông báo hiển thị được cho người dùng."""


def authenticate(identifier: str, password: str) -> dict:
    """Trả về thông tin người dùng nếu đúng email/SĐT và mật khẩu, ngược lại ném LoginError."""
    identifier = (identifier or "").strip()
    if not identifier or not password:
        raise LoginError("Nhập email hoặc số điện thoại và mật khẩu.")
    if len(identifier) > 100 or len(password) > 255:
        raise LoginError("Email, số điện thoại hoặc mật khẩu không đúng.")

    schema = query(SCHEMA_SQL)[0]
    if not all(schema.values()):
        raise LoginError("CSDL chưa có bảng người dùng. Hãy chạy run_all.sql để tạo lược đồ và dữ liệu mẫu.")

    rows = query(LOGIN_SQL, (identifier, identifier, password))
    if not rows:
        raise LoginError("Email, số điện thoại hoặc mật khẩu không đúng.")
    row = rows[0]
    if row["VaiTro"] is None:
        raise LoginError("Tài khoản này chưa được gán vai trò nhân viên hay khách hàng.")
    return {
        "ma": str(row["MaNguoiDung"]).strip(),
        "ten": str(row["Ten"]).strip(),
        "vai_tro": row["VaiTro"],
        "chi_nhanh": str(row["MaChiNhanh"]).strip() if row["MaChiNhanh"] else None,
        "ten_chi_nhanh": str(row["TenRap"]).strip() if row["TenRap"] else None,
        "la_quan_ly": bool(row["LaQuanLy"]),
    }


def current_user() -> dict | None:
    return session.get("user")


def is_staff(user: dict | None = None) -> bool:
    user = user if user is not None else current_user()
    return bool(user) and user.get("vai_tro") == ROLE_STAFF


def can_manage_branch(branch_code, user: dict | None = None) -> bool:
    """Nhân viên chỉ quản lý suất chiếu của chi nhánh mình."""
    user = user if user is not None else current_user()
    if not is_staff(user):
        return False
    return (str(branch_code or "").strip().upper() == str(user.get("chi_nhanh") or "").strip().upper())


def safe_next_url(raw: str | None) -> str | None:
    """Chỉ cho chuyển về đường dẫn nội bộ, chặn chuyển hướng ra trang ngoài."""
    if not raw:
        return None
    try:
        parts = urlsplit(raw)
    except ValueError:  # ví dụ "http://[" làm urlsplit báo IPv6 sai dạng
        return None
    if parts.scheme or parts.netloc or not raw.startswith("/") or raw.startswith("//") or "\\" in raw:
        return None
    return raw
