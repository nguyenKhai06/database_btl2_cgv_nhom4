"""Nghiệp vụ thống kê doanh thu (Phần A) và sơ đồ ghế / gợi ý ghế (Phần B) cho màn 3.3."""
import re

from db import execute, query

SEAT_TYPE_LABELS = {
    "THUONG": "Thường",
    "VIP": "VIP",
    "SWEETBOX": "Sweetbox",
}
SEAT_STATUS_LABELS = {
    "TRONG": "Trống",
    "DANG_GIU_CHO": "Đang giữ chỗ",
    "DA_BAN": "Đã bán",
}

REVENUE_PROC = "EXEC dbo.sp_ThongKeDoanhThuPhim ?, ?, ?, ?"
CLEANUP_EXPIRED_PROC = "EXEC dbo.sp_XuLyDonQuaHan"
SUGGEST_SEATS_SQL = "SELECT dbo.fn_GoiYGheLienTiep(?, ?) AS GoiY"

SEAT_MAP_SQL = """
SELECT
    g.SoGhe,
    g.LoaiGhe,
    CASE
        WHEN dh.TrangThai = 'DA_THANH_TOAN' THEN 'DA_BAN'
        WHEN dh.TrangThai = 'CHO_THANH_TOAN'
             AND DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat) > CAST(SYSDATETIME() AS DATETIME2(0))
             THEN 'DANG_GIU_CHO'
        ELSE 'TRONG'
    END AS TrangThaiGhe
FROM dbo.SUAT_CHIEU sc
JOIN dbo.GHE g
  ON g.MaChiNhanh = sc.MaChiNhanh
 AND g.MaPhong = sc.MaPhong
LEFT JOIN dbo.VE v
  ON v.MaSuatChieu = sc.MaSuatChieu
 AND v.MaChiNhanh = g.MaChiNhanh
 AND v.MaPhong = g.MaPhong
 AND v.SoGhe = g.SoGhe
LEFT JOIN dbo.DON_HANG dh
  ON dh.MaDonHang = v.MaDonHang
WHERE sc.MaSuatChieu = ?
ORDER BY g.SoGhe
"""

MAX_SQL_INT = 2_147_483_647
_SEAT_RANGE_RE = re.compile(r"^([A-Z])(\d{2})(?:\s*[-–]\s*([A-Z])(\d{2}))?$")


def parse_bounded_int(raw: str, min_value: int, max_value: int) -> int | None:
    """Chuyển chuỗi số nguyên trong [min_value, max_value], chặn chuỗi quá dài trước khi gọi int()."""
    text = (raw or "").strip()
    if not re.fullmatch(r"\d+", text):
        return None
    normalized = text.lstrip("0") or "0"
    if len(normalized) > len(str(max_value)):
        return None
    value = int(normalized)
    if min_value <= value <= max_value:
        return value
    return None


def format_vnd(amount) -> str:
    value = int(amount or 0)
    return f"{value:,}".replace(",", ".") + " đ"


def revenue_stats(from_date, to_date, branch=None, min_tickets=0) -> list[dict]:
    return query(REVENUE_PROC, (from_date, to_date, branch, min_tickets))


def cleanup_expired_orders() -> None:
    execute(CLEANUP_EXPIRED_PROC)


def suggest_seats(ma_suat_chieu: str, seat_count: int):
    rows = query(SUGGEST_SEATS_SQL, (ma_suat_chieu, seat_count))
    if not rows:
        return None
    first = rows[0]
    if "GoiY" in first:
        return first["GoiY"]
    return next(iter(first.values()), None)


def expand_seat_range(raw: str) -> tuple[set[str], str]:
    text = (raw or "").strip().upper()
    match = _SEAT_RANGE_RE.match(text)
    if not match:
        return set(), text
    row_start, num_start, row_end, num_end = match.groups()
    start_i = int(num_start)
    if not row_end:
        code = f"{row_start}{start_i:02d}"
        return {code}, code
    end_i = int(num_end)
    if row_start != row_end or end_i < start_i:
        return set(), text
    seats = {f"{row_start}{idx:02d}" for idx in range(start_i, end_i + 1)}
    display = f"{row_start}{start_i:02d}" if start_i == end_i else f"{row_start}{start_i:02d}–{row_end}{end_i:02d}"
    return seats, display


def parse_seat_suggestion(raw_result, seat_count: int) -> dict:
    if raw_result is None or str(raw_result).strip() == "":
        return {
            "kind": "empty",
            "seats": set(),
            "title": f"Không còn dãy {seat_count} ghế trống liền nhau",
            "message": f"Không tìm thấy {seat_count} ghế trống liên tiếp trong cùng một hàng cho suất chiếu này.",
        }

    text = str(raw_result).strip()
    if text.lower().startswith("lỗi:") or text.lower().startswith("loi:"):
        detail = re.sub(r"^(?:lỗi|loi)\s*:\s*", "", text, flags=re.I).strip()
        if "chưa làm" in detail.lower() or "bản khung" in detail.lower():
            detail = "Chức năng gợi ý ghế đang chờ phần xử lý trên máy chủ. Vui lòng thử lại sau."
        else:
            detail = re.sub(r"\b(?:dbo\.)?fn_GoiYGheLienTiep\b", "Gợi ý ghế", detail, flags=re.I)
            if detail:
                detail = detail[0].upper() + detail[1:]
        return {
            "kind": "error",
            "seats": set(),
            "title": detail or "Không thể gợi ý ghế cho suất chiếu này",
            "message": "Không thể thực hiện gợi ý ghế cho suất chiếu đã chọn.",
        }

    seats, display = expand_seat_range(text)
    if seats:
        row_letter = next(iter(seats))[0]
        return {
            "kind": "found",
            "seats": seats,
            "title": f"Gợi ý: {display}",
            "message": f"Tìm thấy dãy {len(seats)} ghế trống liền nhau tại hàng {row_letter}.",
        }

    return {
        "kind": "error",
        "seats": set(),
        "title": text,
        "message": "Kết quả gợi ý không theo định dạng mã ghế hợp lệ.",
    }


def reconcile_suggestion_with_seats(suggestion: dict | None, seats: list[dict]) -> dict | None:
    """Đối chiếu toàn bộ dãy ghế gợi ý với sơ đồ vừa đọc; chỉ giữ gợi ý khi cả dãy đều còn TRONG."""
    if not suggestion or suggestion.get("kind") != "found":
        return suggestion
    status_by_code = {
        str(seat["SoGhe"]).strip().upper(): str(seat.get("TrangThaiGhe", "")).strip().upper()
        for seat in seats
    }
    if all(status_by_code.get(code) == "TRONG" for code in suggestion["seats"]):
        return suggestion
    return {
        "kind": "stale",
        "seats": set(),
        "title": "Tình trạng ghế vừa thay đổi",
        "message": "Một hoặc nhiều ghế trong dãy vừa gợi ý không còn trống. Hãy bấm Gợi ý để thử lại.",
    }


def sample_seat_map(room_code: str = "P01") -> list[dict]:
    """Sơ đồ ghế mẫu 3×6 (A01–C06) chỉ dùng khi CSDL chưa tạo bảng ghế/vé."""
    is_p03 = (room_code or "").strip().upper() == "P03"
    sold_codes = {"A01", "A02", "A06", "B01", "C02"}
    holding_codes = {"A04", "B02"}
    seats = []
    for row_letter in ("A", "B", "C"):
        for col_num in range(1, 7):
            code = f"{row_letter}{col_num:02d}"
            if row_letter in ("A", "B"):
                seat_type = "THUONG"
            elif is_p03 and col_num in (5, 6):
                seat_type = "SWEETBOX"
            else:
                seat_type = "VIP"
            if code in sold_codes:
                status = "DA_BAN"
            elif code in holding_codes:
                status = "DANG_GIU_CHO"
            else:
                status = "TRONG"
            seats.append({
                "SoGhe": code,
                "LoaiGhe": seat_type,
                "TrangThaiGhe": status,
            })
    return seats


def load_seat_map(ma_suat_chieu: str, room_code: str = "P01") -> tuple[list[dict], bool]:
    """Trả về (danh sách ghế, is_sample). Lỗi kết nối sẽ ném pyodbc.Error lên route xử lý."""
    schema = query(
        "SELECT OBJECT_ID(N'dbo.SUAT_CHIEU', N'U') AS SuatChieu, "
        "OBJECT_ID(N'dbo.GHE', N'U') AS Ghe, "
        "OBJECT_ID(N'dbo.VE', N'U') AS Ve, "
        "OBJECT_ID(N'dbo.DON_HANG', N'U') AS DonHang, "
        "OBJECT_ID(N'dbo.fn_ThoiHanGiuCho', N'FN') AS FnGiuCho"
    )[0]
    if not all(schema.values()):
        return sample_seat_map(room_code), True
    return query(SEAT_MAP_SQL, (ma_suat_chieu,)), False


def group_seat_rows(seats: list[dict], suggested_seats: set[str] | None = None) -> list[dict]:
    suggested = suggested_seats or set()
    by_row: dict[str, list[dict]] = {}
    for seat in seats:
        code = str(seat["SoGhe"]).strip().upper()
        row_letter = code[0] if code else "?"
        seat_type = str(seat.get("LoaiGhe", "THUONG")).strip().upper()
        status = str(seat.get("TrangThaiGhe", "TRONG")).strip().upper()
        is_suggested = code in suggested and status == "TRONG"
        type_label = SEAT_TYPE_LABELS.get(seat_type, seat_type)
        status_label = "Ghế được gợi ý" if is_suggested else SEAT_STATUS_LABELS.get(status, status)
        by_row.setdefault(row_letter, []).append({
            "code": code,
            "type": seat_type,
            "type_label": type_label,
            "status": status,
            "status_label": status_label,
            "is_suggested": is_suggested,
        })
    return [{"row": row_letter, "seats": by_row[row_letter]} for row_letter in sorted(by_row)]
