"""Dữ liệu và thông báo dùng cho các màn suất chiếu."""
from datetime import date, timedelta
from pathlib import Path
import re

from db import parse_error, query

DUB_LABELS = {
    "Y": "Có lồng tiếng",
    "N": "Phụ đề",
}
WEEKDAY_LABELS = ("Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7", "Chủ nhật")
POSTER_COLORS = (
    "#881337",
    "#78350F",
    "#92400E",
    "#115E59",
    "#1E293B",
    "#14532D",
    "#3730A3",
    "#7C2D12",
)
POSTER_DIR = Path(__file__).resolve().parent / "static" / "posters"
VALID_FORMATS = ("2D", "3D", "IMAX")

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


def build_date_cards(start_day=None, count=7):
    base = start_day or date.today()
    cards = []
    for offset in range(count):
        day = base + timedelta(days=offset)
        cards.append({
            "iso": day.isoformat(),
            "weekday": WEEKDAY_LABELS[day.weekday()],
            "label": day.strftime("%d/%m"),
        })
    return cards


def film_poster(ma_phim, ten_phim=""):
    code = (ma_phim or "").strip()
    clean_title = re.sub(r"^\([^)]*\)\s*", "", (ten_phim or "").strip())
    words = re.findall(r"[A-Za-zÀ-ỹ0-9]+", clean_title)
    if len(words) == 1:
        abbr = words[0][:4].upper()
    elif words:
        abbr = "".join(word[0] for word in words[:4]).upper()
    else:
        abbr = (code[:4] or "PHIM").upper()
    if len(abbr) < 3:
        abbr = ("".join(words)[:4] or code[:4] or "PHIM").upper()

    color_idx = sum(ord(ch) for ch in code) % len(POSTER_COLORS) if code else 0
    has_image = bool(code) and (POSTER_DIR / f"{code}.jpg").is_file()
    return {
        "has_image": has_image,
        "filename": f"posters/{code}.jpg" if has_image else None,
        "abbr": abbr[:4],
        "color": POSTER_COLORS[color_idx],
    }


def dub_label(code):
    return DUB_LABELS.get((code or "").strip().upper(), code or "")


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
        "branches": query("SELECT MaChiNhanh, TenRap FROM dbo.CHI_NHANH ORDER BY MaChiNhanh"),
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


FULL_WEEKDAY_LABELS = (
    "Thứ Hai",
    "Thứ Ba",
    "Thứ Tư",
    "Thứ Năm",
    "Thứ Sáu",
    "Thứ Bảy",
    "Chủ Nhật",
)


def format_date_dmy(value) -> str:
    """Định dạng ngày sang dd/mm/yyyy để hiển thị thống nhất trên giao diện."""
    if value is None:
        return ""
    if isinstance(value, date):
        return value.strftime("%d/%m/%Y")
    text = str(value).strip()
    if not text:
        return ""
    try:
        parsed = date.fromisoformat(text[:10])
    except ValueError:
        return text
    return parsed.strftime("%d/%m/%Y")


def format_heading_date(day: date) -> str:
    return f"{FULL_WEEKDAY_LABELS[day.weekday()]}, {day.strftime('%d/%m/%Y')}"


def format_int_vn(value) -> str:
    return f"{int(value or 0):,}".replace(",", ".")


def fetch_room_seat_counts() -> dict[tuple[str, str], int]:
    """Đọc tổng số ghế của từng phòng từ bảng GHE (chỉ SELECT)."""
    schema = query("SELECT OBJECT_ID(N'dbo.GHE', N'U') AS Ghe")
    if not schema or not schema[0].get("Ghe"):
        return {}
    rows = query(
        "SELECT MaChiNhanh, MaPhong, COUNT(*) AS SoGhe "
        "FROM dbo.GHE GROUP BY MaChiNhanh, MaPhong"
    )
    return {
        (str(r["MaChiNhanh"]).strip(), str(r["MaPhong"]).strip()): int(r["SoGhe"] or 0)
        for r in rows
    }


def fetch_showtime_spans(rows: list[dict]) -> dict[str, dict]:
    """Lấy giờ bắt đầu/kết thúc của các suất từ view dbo.v_SuatChieuThoiGian (không tính ở Python)."""
    codes = []
    seen = set()
    for r in rows:
        code = str(r.get("MaSuatChieu") or "").strip()
        if code and code not in seen:
            seen.add(code)
            codes.append(code)
    if not codes:
        return {}

    schema = query(
        "SELECT OBJECT_ID(N'dbo.SUAT_CHIEU', N'U') AS SuatChieu, "
        "OBJECT_ID(N'dbo.v_SuatChieuThoiGian', N'V') AS ViewTG"
    )
    has_real_view = bool(schema and schema[0].get("SuatChieu") and schema[0].get("ViewTG"))

    spans: dict[str, dict] = {}
    if has_real_view:
        placeholders = ", ".join("?" for _ in codes)
        tg_rows = query(
            f"SELECT tg.MaSuatChieu, "
            f"CONVERT(CHAR(5), tg.BatDau, 108) AS GioBatDau, "
            f"CONVERT(CHAR(5), tg.KetThuc, 108) AS GioKetThuc, "
            f"DATEDIFF(MINUTE, CAST(tg.NgayChieu AS DATETIME2(0)), tg.BatDau) AS PhutBatDau, "
            f"DATEDIFF(MINUTE, tg.BatDau, tg.KetThuc) AS ThoiLuongPhut "
            f"FROM dbo.v_SuatChieuThoiGian AS tg "
            f"WHERE tg.MaSuatChieu IN ({placeholders})",
            tuple(codes),
        )
        for item in tg_rows:
            code = str(item["MaSuatChieu"]).strip()
            spans[code] = {
                "GioBatDau": str(item["GioBatDau"]).strip(),
                "GioKetThuc": str(item["GioKetThuc"]).strip(),
                "PhutBatDau": int(item["PhutBatDau"] or 0),
                "ThoiLuongPhut": max(int(item["ThoiLuongPhut"] or 0), 15),
            }
        return spans

    # Khi CSDL mới nạp bản khung (chưa có bảng SUAT_CHIEU, v_SuatChieuThoiGian rỗng),
    # nhờ SQL Server đổi cột KhungGioChieu/GioKetThuc từ sp_TraCuuSuatChieu ra số phút.
    values_sql = []
    params = []
    for r in rows:
        code = str(r.get("MaSuatChieu") or "").strip()
        start_t = r.get("KhungGioChieu")
        end_t = r.get("GioKetThuc")
        if not code or code in spans or start_t is None or end_t is None:
            continue
        values_sql.append("(?, CAST(? AS TIME(0)), CAST(? AS TIME(0)))")
        params.extend([code, start_t, end_t])
    if not values_sql:
        return spans

    calc_rows = query(
        "SELECT v.MaSuatChieu, "
        "CONVERT(CHAR(5), v.BatDau, 108) AS GioBatDau, "
        "CONVERT(CHAR(5), v.KetThuc, 108) AS GioKetThuc, "
        "DATEDIFF(MINUTE, CAST('00:00:00' AS TIME(0)), v.BatDau) AS PhutBatDau, "
        "CASE WHEN v.KetThuc >= v.BatDau "
        "     THEN DATEDIFF(MINUTE, v.BatDau, v.KetThuc) "
        "     ELSE 1440 + DATEDIFF(MINUTE, v.BatDau, v.KetThuc) END AS ThoiLuongPhut "
        f"FROM (VALUES {', '.join(values_sql)}) AS v(MaSuatChieu, BatDau, KetThuc)",
        tuple(params),
    )
    for item in calc_rows:
        code = str(item["MaSuatChieu"]).strip()
        spans[code] = {
            "GioBatDau": str(item["GioBatDau"]).strip(),
            "GioKetThuc": str(item["GioKetThuc"]).strip(),
            "PhutBatDau": int(item["PhutBatDau"] or 0),
            "ThoiLuongPhut": max(int(item["ThoiLuongPhut"] or 0), 15),
        }
    return spans


def fetch_holding_counts(showtime_codes: list[str]) -> dict[str, int]:
    """Đếm số vé đang giữ chỗ còn hạn (lấy thời hạn từ dbo.fn_ThoiHanGiuCho())."""
    codes = [c.strip() for c in showtime_codes if c and c.strip()]
    if not codes:
        return {}
    schema = query(
        "SELECT OBJECT_ID(N'dbo.VE', N'U') AS Ve, "
        "OBJECT_ID(N'dbo.DON_HANG', N'U') AS DonHang, "
        "OBJECT_ID(N'dbo.fn_ThoiHanGiuCho', N'FN') AS FnGiuCho"
    )
    if not schema or not all(schema[0].values()):
        return {}

    placeholders = ", ".join("?" for _ in codes)
    rows = query(
        f"SELECT v.MaSuatChieu, "
        f"SUM(CASE WHEN dh.TrangThai = 'CHO_THANH_TOAN' "
        f"              AND DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat) > CAST(SYSDATETIME() AS DATETIME2(0)) "
        f"         THEN 1 ELSE 0 END) AS SoVeDangGiu "
        f"FROM dbo.VE AS v "
        f"JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = v.MaDonHang "
        f"WHERE v.MaSuatChieu IN ({placeholders}) "
        f"GROUP BY v.MaSuatChieu",
        tuple(codes),
    )
    return {str(r["MaSuatChieu"]).strip(): int(r["SoVeDangGiu"] or 0) for r in rows}


def fetch_room_timeline(branch_code: str, room_code: str, show_date: date) -> list[dict]:
    """Đọc các suất đã có của một phòng trong ngày từ view dbo.v_SuatChieuThoiGian cho màn 3.1."""
    branch = (branch_code or "").strip()
    room = (room_code or "").strip()
    if not branch or not room or not isinstance(show_date, date):
        return []

    schema = query(
        "SELECT OBJECT_ID(N'dbo.SUAT_CHIEU', N'U') AS SuatChieu, "
        "OBJECT_ID(N'dbo.BO_PHIM', N'U') AS BoPhim, "
        "OBJECT_ID(N'dbo.v_SuatChieuThoiGian', N'V') AS ViewTG"
    )
    if schema and all(schema[0].values()):
        rows = query(
            "SELECT tg.MaSuatChieu, tg.MaPhim, p.TenPhim, tg.MaChiNhanh, tg.MaPhong, "
            "sc.DinhDangChieu, "
            "CONVERT(CHAR(5), tg.BatDau, 108) AS GioBatDau, "
            "CONVERT(CHAR(5), tg.KetThuc, 108) AS GioKetThuc, "
            "DATEDIFF(MINUTE, CAST(? AS DATETIME2(0)), tg.BatDau) AS PhutBatDau, "
            "DATEDIFF(MINUTE, tg.BatDau, tg.KetThuc) AS ThoiLuongPhut "
            "FROM dbo.v_SuatChieuThoiGian AS tg "
            "JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = tg.MaSuatChieu "
            "JOIN dbo.BO_PHIM AS p ON p.MaPhim = tg.MaPhim "
            "WHERE tg.MaChiNhanh = ? "
            "  AND tg.MaPhong = ? "
            "  AND tg.KetThuc > CAST(? AS DATETIME2(0)) "
            "  AND tg.BatDau < DATEADD(DAY, 1, CAST(? AS DATETIME2(0))) "
            "ORDER BY tg.BatDau",
            (show_date, branch, room, show_date, show_date),
        )
        return [
            {
                "MaSuatChieu": str(r["MaSuatChieu"]).strip(),
                "MaPhim": str(r["MaPhim"]).strip(),
                "TenPhim": str(r["TenPhim"]).strip(),
                "DinhDangChieu": str(r["DinhDangChieu"]).strip(),
                "GioBatDau": str(r["GioBatDau"]).strip(),
                "GioKetThuc": str(r["GioKetThuc"]).strip(),
                "PhutBatDau": int(r["PhutBatDau"] or 0),
                "ThoiLuongPhut": max(int(r["ThoiLuongPhut"] or 0), 15),
            }
            for r in rows
        ]

    # Bản khung (chưa tạo bảng): lấy từ sp_TraCuuSuatChieu cho phòng đang chọn
    fallback_rows = [
        r for r in search_showtimes(show_date, show_date, branch=branch)
        if str(r.get("MaPhong") or "").strip().upper() == room.upper()
    ]
    spans = fetch_showtime_spans(fallback_rows)
    items = []
    for r in fallback_rows:
        code = str(r["MaSuatChieu"]).strip()
        sp = spans.get(code)
        if not sp:
            continue
        items.append({
            "MaSuatChieu": code,
            "MaPhim": str(r["MaPhim"]).strip(),
            "TenPhim": str(r["TenPhim"]).strip(),
            "DinhDangChieu": str(r["DinhDangChieu"]).strip(),
            "GioBatDau": sp["GioBatDau"],
            "GioKetThuc": sp["GioKetThuc"],
            "PhutBatDau": sp["PhutBatDau"],
            "ThoiLuongPhut": sp["ThoiLuongPhut"],
        })
    return items
