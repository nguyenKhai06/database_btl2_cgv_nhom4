"""Dữ liệu và thông báo dùng cho các màn suất chiếu."""
import re

from db import parse_error, query

FIELDS = {
    "MaSuatChieu": "Mã suất chiếu",
    "MaPhim": "Phim",
    "MaChiNhanh": "Chi nhánh",
    "MaPhong": "Phòng",
    "NgayChieu": "Ngày chiếu",
    "KhungGioChieu": "Giờ bắt đầu",
    "DinhDangChieu": "Định dạng",
    "LongTieng": "Lồng tiếng",
}
ERROR_FIELDS = {
    52002: ("MaSuatChieu",),
    52003: ("MaPhim",),
    52004: ("MaChiNhanh", "MaPhong"),
    52005: ("NgayChieu",),
    52006: ("DinhDangChieu",),
    52007: ("KhungGioChieu",),
}
CONSTRAINT_MESSAGES = {
    "PK_SuatChieu": "Mã suất chiếu đã tồn tại.",
    "FK_SuatChieu_BoPhim": "Phim đã chọn không còn trong danh mục.",
    "FK_SuatChieu_PhongChieu": "Phòng đã chọn không thuộc chi nhánh này.",
    "FK_Ve_SuatChieu": "Suất chiếu đang có vé nên không thể thay đổi hoặc xóa.",
    "UQ_NguoiDung_Email": "Email đã được dùng.",
}
PARAMETER = re.compile(r"(?<!\w)@?(" + "|".join(FIELDS) + r")\b", re.IGNORECASE)
PARAMETER_NAMES = {field.lower(): field for field in FIELDS}


def search_showtimes(from_date, to_date, film=None, branch=None, format_code=None):
    return query(
        "EXEC dbo.sp_TraCuuSuatChieu ?, ?, ?, ?, ?",
        (film, branch, format_code, from_date, to_date),
    )


def showtime_options():
    schema = query(
        "SELECT OBJECT_ID(N'dbo.BO_PHIM', N'U') AS Phim, "
        "OBJECT_ID(N'dbo.CHI_NHANH', N'U') AS ChiNhanh, "
        "OBJECT_ID(N'dbo.PHONG_CHIEU', N'U') AS Phong"
    )[0]
    if not all(schema.values()):
        # Dữ liệu của hai suất trong bản khung để kiểm thử khi chưa có lược đồ.
        return {
            "films": [
                {"MaPhim": "PH9001", "TenPhim": "(Dữ liệu giả) Phim A", "ThoiLuong": 130},
                {"MaPhim": "PH9002", "TenPhim": "(Dữ liệu giả) Phim B", "ThoiLuong": 150},
            ],
            "branches": [
                {"MaChiNhanh": "CN01", "TenRap": "(Dữ liệu giả) Rạp 1"},
                {"MaChiNhanh": "CN02", "TenRap": "(Dữ liệu giả) Rạp 2"},
            ],
            "rooms": [
                {"MaChiNhanh": "CN01", "MaPhong": "P01", "LoaiPhong": "2D"},
                {"MaChiNhanh": "CN02", "MaPhong": "P02", "LoaiPhong": "IMAX"},
            ],
        }
    return {
        "films": query("SELECT MaPhim, TenPhim, ThoiLuong FROM dbo.BO_PHIM ORDER BY TenPhim"),
        "branches": query("SELECT MaChiNhanh, TenRap FROM dbo.CHI_NHANH ORDER BY TenRap"),
        "rooms": query("SELECT MaChiNhanh, MaPhong, LoaiPhong FROM dbo.PHONG_CHIEU ORDER BY MaPhong"),
    }


def showtime_error(error):
    code, message = parse_error(error)
    if code in (547, 2627, 2601):
        for name, label in CONSTRAINT_MESSAGES.items():
            if name.lower() in message.lower():
                return (), label
        if code in (2627, 2601):
            return (), "Mã suất hoặc lịch chiếu đã trùng. Hãy kiểm tra mã, phòng và giờ bắt đầu."
        return (), "Không thể lưu thay đổi. Hãy kiểm tra phim, phòng và các vé của suất chiếu."
    special_messages = {
        52101: "Hãy kiểm tra ngày khởi chiếu và định dạng của phim so với loại phòng.",
        52201: "Giờ chiếu bị trùng với suất khác trong cùng phòng. Hãy chọn giờ khác.",
        52999: "Chức năng này đang chờ phần xử lý trên máy chủ. Vui lòng thử lại sau.",
    }
    if code in special_messages:
        return (), special_messages[code]
    if code is None or not 52001 <= code <= 52011:
        return (), "Không thể thực hiện thao tác. Hãy kiểm tra kết nối và thử lại."

    fields = ERROR_FIELDS.get(code, ())
    if code == 52001:
        match = PARAMETER.search(message)
        if match:
            fields = (PARAMETER_NAMES[match[1].lower()],)
        else:
            for field, label in sorted(FIELDS.items(), key=lambda item: len(item[1]), reverse=True):
                if label.lower() in message.lower():
                    fields = (field,)
                    break
        if fields == ("LongTieng",):
            message = re.sub(r"\bY\s*/\s*N\b", "Có lồng tiếng hoặc Phụ đề", message)
    message = re.sub(r"\b(?:dbo\.)?sp_SuatChieu_\w+\b", "Suất chiếu", message, flags=re.I)
    message = PARAMETER.sub(lambda match: FIELDS[PARAMETER_NAMES[match[1].lower()]].lower(), message)
    return fields, message
