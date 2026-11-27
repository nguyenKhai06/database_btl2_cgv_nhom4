"""Phần khách hàng: xem phim, rạp, suất chiếu (công khai) và đặt vé (phải đăng nhập).

Đặt vé đi đúng vòng đời đơn hàng của Hợp đồng chung:
  1. Tạo DON_HANG ở CHO_THANH_TOAN và các VE trong CÙNG một giao dịch.
     Trigger trg_Ve_RangBuoc kiểm RB1, RB5 (bảng giá khớp ghế/định dạng/loại ngày, GiaVe = giá niêm yết),
     RB8, RB9; trigger 2.2.2 của N1 tự tính DON_HANG.TongTien.
  2. Trong T phút (dbo.fn_ThoiHanGiuCho()), khách chọn phương thức và thanh toán:
     UPDATE DON_HANG sang DA_THANH_TOAN. trg_DonHang_TrangThai tự gán giờ in vé (51008 nếu quá hạn).
  3. Quá T phút mà chưa thanh toán: sp_XuLyDonQuaHan chuyển đơn sang HET_HAN, vé bị xóa, ghế mở lại.
Giờ suất chiếu chỉ lấy từ dbo.v_SuatChieuThoiGian.
"""
import re
from datetime import date

from db import execute_returning, query

TICKET_TYPES = {"NGUOI_LON": "Người lớn", "HSSV": "HSSV", "TRE_EM": "Trẻ em"}
PAYMENT_METHODS = {"TIEN_MAT": "Tiền mặt tại quầy", "THE": "Thẻ ngân hàng", "MOMO": "Ví MoMo", "ZALOPAY": "ZaloPay"}
ORDER_STATUS = {"CHO_THANH_TOAN": "Chờ thanh toán", "DA_THANH_TOAN": "Đã thanh toán", "HET_HAN": "Hết hạn"}
RATED_LABELS = {"P": "P", "K": "K", "T13": "T13", "T16": "T16", "T18": "T18", "C": "C"}
MAX_SEATS = 10
_SEAT_RE = re.compile(r"^[A-Z][0-9]{2}$")

FILMS_SQL = """
SELECT p.MaPhim, p.TenPhim, p.ThoiLuong, p.NgayKhoiChieu, p.NgonNgu, p.MoTaNgan, p.Rated,
       (SELECT STRING_AGG(t.TheLoai, N', ') FROM dbo.THE_LOAI_PHIM AS t WHERE t.MaPhim = p.MaPhim) AS TheLoai,
       (SELECT STRING_AGG(d.DinhDang, ', ') FROM dbo.DINH_DANG_PHIM AS d WHERE d.MaPhim = p.MaPhim) AS DinhDang,
       (SELECT COUNT(*) FROM dbo.v_SuatChieuThoiGian AS v
         WHERE v.MaPhim = p.MaPhim AND v.BatDau > CAST(SYSDATETIME() AS DATETIME2(0))) AS SoSuatSapToi
FROM dbo.BO_PHIM AS p
{where}
ORDER BY p.NgayKhoiChieu DESC, p.TenPhim
"""

FILM_PEOPLE_SQL = """
SELECT N'DAO_DIEN' AS Loai, TenDaoDien AS Ten FROM dbo.DAO_DIEN_PHIM WHERE MaPhim = ?
UNION ALL
SELECT N'DIEN_VIEN', TenDienVien FROM dbo.DIEN_VIEN_PHIM WHERE MaPhim = ?
"""

BRANCHES_SQL = """
SELECT cn.MaChiNhanh, cn.TenRap, cn.DiaChi,
       (SELECT STRING_AGG(s.SDT, ', ') FROM dbo.SDT_CHI_NHANH AS s WHERE s.MaChiNhanh = cn.MaChiNhanh) AS SDT,
       (SELECT COUNT(*) FROM dbo.PHONG_CHIEU AS pc WHERE pc.MaChiNhanh = cn.MaChiNhanh) AS SoPhong,
       (SELECT STRING_AGG(x.LoaiPhong, ', ') FROM (SELECT DISTINCT pc.LoaiPhong FROM dbo.PHONG_CHIEU AS pc
                                                  WHERE pc.MaChiNhanh = cn.MaChiNhanh) AS x) AS LoaiPhong
FROM dbo.CHI_NHANH AS cn
{where}
ORDER BY cn.MaChiNhanh
"""

# Suất chưa bắt đầu, kèm số ghế còn trống (vé đã bán hoặc đang giữ chỗ còn hạn thì tính là đã có người).
UPCOMING_SQL = """
SELECT sc.MaSuatChieu, sc.NgayChieu, sc.KhungGioChieu, sc.DinhDangChieu, sc.LongTieng,
       sc.MaPhim, p.TenPhim, p.Rated, p.ThoiLuong, sc.MaChiNhanh, cn.TenRap, sc.MaPhong,
       t.BatDau, t.KetThuc,
       (SELECT COUNT(*) FROM dbo.GHE AS g WHERE g.MaChiNhanh = sc.MaChiNhanh AND g.MaPhong = sc.MaPhong) AS TongGhe,
       (SELECT COUNT(*) FROM dbo.VE AS v JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = v.MaDonHang
         WHERE v.MaSuatChieu = sc.MaSuatChieu
           AND (dh.TrangThai = 'DA_THANH_TOAN'
                OR (dh.TrangThai = 'CHO_THANH_TOAN'
                    AND DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat) > CAST(SYSDATETIME() AS DATETIME2(0)))))
           AS SoGheCoNguoi
FROM dbo.SUAT_CHIEU AS sc
JOIN dbo.v_SuatChieuThoiGian AS t ON t.MaSuatChieu = sc.MaSuatChieu
JOIN dbo.BO_PHIM AS p ON p.MaPhim = sc.MaPhim
JOIN dbo.CHI_NHANH AS cn ON cn.MaChiNhanh = sc.MaChiNhanh
WHERE t.BatDau > CAST(SYSDATETIME() AS DATETIME2(0))
  AND (? IS NULL OR sc.MaPhim = ?)
  AND (? IS NULL OR sc.MaChiNhanh = ?)
  AND (? IS NULL OR sc.NgayChieu = ?)
ORDER BY sc.NgayChieu, cn.TenRap, p.TenPhim, sc.KhungGioChieu
"""

SHOWTIME_SQL = """
SELECT sc.MaSuatChieu, sc.NgayChieu, sc.KhungGioChieu, sc.DinhDangChieu, sc.LongTieng,
       sc.MaPhim, p.TenPhim, p.Rated, p.ThoiLuong, sc.MaChiNhanh, cn.TenRap, cn.DiaChi, sc.MaPhong,
       t.BatDau, t.KetThuc, dbo.fn_LoaiNgay(sc.NgayChieu) AS LoaiNgay,
       CASE WHEN t.BatDau > CAST(SYSDATETIME() AS DATETIME2(0)) THEN 1 ELSE 0 END AS ConDatDuoc
FROM dbo.SUAT_CHIEU AS sc
JOIN dbo.v_SuatChieuThoiGian AS t ON t.MaSuatChieu = sc.MaSuatChieu
JOIN dbo.BO_PHIM AS p ON p.MaPhim = sc.MaPhim
JOIN dbo.CHI_NHANH AS cn ON cn.MaChiNhanh = sc.MaChiNhanh
WHERE sc.MaSuatChieu = ?
"""

PRICES_SQL = """
SELECT bg.LoaiGhe, bg.DoiTuongKhachHang, bg.GiaNiemYet
FROM dbo.SUAT_CHIEU AS sc
JOIN dbo.BANG_GIA AS bg
  ON bg.DinhDangChieu = sc.DinhDangChieu AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
WHERE sc.MaSuatChieu = ?
"""

# Một lô lệnh, một giao dịch (app commit sau khi đọc kết quả, lỗi thì rollback cả lô).
# Mã đơn và mã vé nối tiếp mẫu của seed (DH0001, VE00001); UPDLOCK + HOLDLOCK giữ khóa tới lúc commit
# để hai khách đặt cùng lúc không lấy trùng mã.
CREATE_ORDER_SQL = """
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @KH VARCHAR(10) = ?, @SC VARCHAR(10) = ?, @DS VARCHAR(400) = ?;
DECLARE @Ghe TABLE (SoGhe VARCHAR(4) PRIMARY KEY, DoiTuong VARCHAR(9) NOT NULL, STT INT NOT NULL);

INSERT @Ghe (SoGhe, DoiTuong, STT)
SELECT LEFT(s.value, 3), SUBSTRING(s.value, 5, 9), ROW_NUMBER() OVER (ORDER BY LEFT(s.value, 3))
FROM STRING_SPLIT(@DS, ',') AS s;

IF NOT EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = @SC)
    THROW 54101, N'Đặt vé: suất chiếu không tồn tại', 1;

IF EXISTS (SELECT 1 FROM @Ghe AS g
           JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = @SC
           LEFT JOIN dbo.GHE AS gh ON gh.MaChiNhanh = sc.MaChiNhanh AND gh.MaPhong = sc.MaPhong AND gh.SoGhe = g.SoGhe
           WHERE gh.SoGhe IS NULL)
    THROW 54102, N'Đặt vé: có ghế không thuộc phòng của suất chiếu', 1;

IF EXISTS (SELECT 1 FROM @Ghe AS g
           JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = @SC
           JOIN dbo.GHE AS gh ON gh.MaChiNhanh = sc.MaChiNhanh AND gh.MaPhong = sc.MaPhong AND gh.SoGhe = g.SoGhe
           LEFT JOIN dbo.BANG_GIA AS bg
             ON bg.LoaiGhe = gh.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
            AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu) AND bg.DoiTuongKhachHang = g.DoiTuong
           WHERE bg.MaBangGia IS NULL)
    THROW 54103, N'Đặt vé: chưa có bảng giá cho loại ghế hoặc đối tượng đã chọn', 1;

DECLARE @n INT, @v INT, @MaDH VARCHAR(10);
SELECT @n = ISNULL(MAX(TRY_CAST(SUBSTRING(MaDonHang, 3, 8) AS INT)), 0) + 1
FROM dbo.DON_HANG WITH (UPDLOCK, HOLDLOCK);
SET @MaDH = 'DH' + IIF(@n > 9999, CAST(@n AS VARCHAR(8)), RIGHT('0000' + CAST(@n AS VARCHAR(8)), 4));

INSERT dbo.DON_HANG (MaDonHang, MaKhachHang) VALUES (@MaDH, @KH);

SELECT @v = ISNULL(MAX(TRY_CAST(SUBSTRING(MaVe, 3, 8) AS INT)), 0)
FROM dbo.VE WITH (UPDLOCK, HOLDLOCK);

INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
SELECT 'VE' + IIF(@v + g.STT > 99999, CAST(@v + g.STT AS VARCHAR(8)), RIGHT('00000' + CAST(@v + g.STT AS VARCHAR(8)), 5)),
       bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong, g.SoGhe, @MaDH, bg.MaBangGia
FROM @Ghe AS g
JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = @SC
JOIN dbo.GHE AS gh ON gh.MaChiNhanh = sc.MaChiNhanh AND gh.MaPhong = sc.MaPhong AND gh.SoGhe = g.SoGhe
JOIN dbo.BANG_GIA AS bg
  ON bg.LoaiGhe = gh.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
 AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu) AND bg.DoiTuongKhachHang = g.DoiTuong;

SELECT @MaDH AS MaDonHang;
"""

ORDER_SQL = """
SELECT dh.MaDonHang, dh.TrangThai, dh.ThoiGianDat, dh.PhuongThucThanhToan, dh.TongTien, dh.MaKhachHang,
       DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat) AS HanThanhToan,
       DATEDIFF(SECOND, CAST(SYSDATETIME() AS DATETIME2(0)),
                DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat)) AS ConLaiGiay
FROM dbo.DON_HANG AS dh
WHERE dh.MaDonHang = ? AND dh.MaKhachHang = ?
"""

ORDER_TICKETS_SQL = """
SELECT v.MaVe, v.SoGhe, v.GiaVe, v.ThoiGianInVe, bg.LoaiGhe, bg.DoiTuongKhachHang,
       v.MaSuatChieu
FROM dbo.VE AS v
JOIN dbo.BANG_GIA AS bg ON bg.MaBangGia = v.MaBangGia
WHERE v.MaDonHang = ?
ORDER BY v.SoGhe
"""

MY_ORDERS_SQL = """
SELECT dh.MaDonHang, dh.TrangThai, dh.ThoiGianDat, dh.PhuongThucThanhToan, dh.TongTien,
       DATEDIFF(SECOND, CAST(SYSDATETIME() AS DATETIME2(0)),
                DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat)) AS ConLaiGiay,
       x.MaSuatChieu, x.SoVe, x.DanhSachGhe,
       p.TenPhim, sc.NgayChieu, sc.KhungGioChieu, sc.DinhDangChieu, sc.MaPhong, cn.TenRap
FROM dbo.DON_HANG AS dh
OUTER APPLY (
    SELECT MIN(v.MaSuatChieu) AS MaSuatChieu, COUNT(*) AS SoVe,
           STRING_AGG(v.SoGhe, ', ') WITHIN GROUP (ORDER BY v.SoGhe) AS DanhSachGhe
    FROM dbo.VE AS v WHERE v.MaDonHang = dh.MaDonHang
) AS x
LEFT JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = x.MaSuatChieu
LEFT JOIN dbo.BO_PHIM AS p ON p.MaPhim = sc.MaPhim
LEFT JOIN dbo.CHI_NHANH AS cn ON cn.MaChiNhanh = sc.MaChiNhanh
WHERE dh.MaKhachHang = ?
ORDER BY dh.ThoiGianDat DESC, dh.MaDonHang DESC
"""

# OUTPUT ... INTO thay cho @@ROWCOUNT, vì bảng có trigger và trigger còn ghi tiếp vào VE, DON_HANG.
PAY_SQL = """
SET NOCOUNT ON;
DECLARE @kq TABLE (MaDonHang VARCHAR(10));
UPDATE dbo.DON_HANG
SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = ?
OUTPUT inserted.MaDonHang INTO @kq (MaDonHang)
WHERE MaDonHang = ? AND MaKhachHang = ? AND TrangThai = 'CHO_THANH_TOAN';
SELECT COUNT(*) AS SoDon FROM @kq;
"""


class BookingError(Exception):
    """Lỗi đặt vé có câu thông báo hiển thị được cho người dùng."""


def list_films(film_code: str | None = None) -> list[dict]:
    where = "WHERE p.MaPhim = ?" if film_code else ""
    params = (film_code,) if film_code else ()
    return query(FILMS_SQL.format(where=where), params)


def film_people(film_code: str) -> dict:
    rows = query(FILM_PEOPLE_SQL, (film_code, film_code))
    return {
        "dao_dien": [r["Ten"] for r in rows if r["Loai"] == "DAO_DIEN"],
        "dien_vien": [r["Ten"] for r in rows if r["Loai"] == "DIEN_VIEN"],
    }


def list_branches(branch_code: str | None = None) -> list[dict]:
    where = "WHERE cn.MaChiNhanh = ?" if branch_code else ""
    params = (branch_code,) if branch_code else ()
    return query(BRANCHES_SQL.format(where=where), params)


def upcoming_showtimes(film: str | None = None, branch: str | None = None, day: date | None = None) -> list[dict]:
    rows = query(UPCOMING_SQL, (film, film, branch, branch, day, day))
    for r in rows:
        total = int(r["TongGhe"] or 0)
        r["GheTrong"] = max(total - int(r["SoGheCoNguoi"] or 0), 0)
    return rows


def get_showtime(code: str) -> dict | None:
    rows = query(SHOWTIME_SQL, (code,))
    return rows[0] if rows else None


def price_table(code: str) -> dict:
    """{LoaiGhe: {DoiTuong: giá}} cho suất chiếu, theo định dạng và loại ngày của suất."""
    table: dict[str, dict[str, int]] = {}
    for r in query(PRICES_SQL, (code,)):
        table.setdefault(r["LoaiGhe"], {})[r["DoiTuongKhachHang"]] = int(r["GiaNiemYet"])
    return table


def parse_seat_choices(seats_raw: str, types: dict[str, str]) -> list[tuple[str, str]]:
    """Kiểm dữ liệu ghế khách gửi lên: mã ghế dạng A01, 1–10 ghế, không trùng, đối tượng hợp lệ."""
    seats = [s.strip().upper() for s in (seats_raw or "").split(",") if s.strip()]
    if not seats:
        raise BookingError("Hãy chọn ít nhất một ghế.")
    if len(seats) > MAX_SEATS:
        raise BookingError(f"Mỗi đơn đặt tối đa {MAX_SEATS} ghế.")
    if len(set(seats)) != len(seats):
        raise BookingError("Danh sách ghế bị trùng.")
    result = []
    for seat in seats:
        if not _SEAT_RE.match(seat):
            raise BookingError(f"Mã ghế {seat} không hợp lệ.")
        ticket_type = (types.get(seat) or "NGUOI_LON").strip().upper()
        if ticket_type not in TICKET_TYPES:
            raise BookingError(f"Loại vé của ghế {seat} không hợp lệ.")
        result.append((seat, ticket_type))
    return result


def create_order(customer_code: str, showtime_code: str, choices: list[tuple[str, str]]) -> str:
    seat_list = ",".join(f"{seat}:{ticket_type}" for seat, ticket_type in choices)
    rows = execute_returning(CREATE_ORDER_SQL, (customer_code, showtime_code, seat_list))
    if not rows or not rows[0].get("MaDonHang"):
        raise BookingError("Không tạo được đơn hàng.")
    return str(rows[0]["MaDonHang"]).strip()


def get_order(order_code: str, customer_code: str) -> dict | None:
    rows = query(ORDER_SQL, (order_code, customer_code))
    if not rows:
        return None
    order = rows[0]
    order["tickets"] = query(ORDER_TICKETS_SQL, (order_code,))
    order["ConLaiGiay"] = max(int(order["ConLaiGiay"] or 0), 0)
    return order


def pay_order(order_code: str, customer_code: str, method: str) -> None:
    if method not in PAYMENT_METHODS:
        raise BookingError("Hãy chọn phương thức thanh toán.")
    rows = execute_returning(PAY_SQL, (method, order_code, customer_code))
    if not rows or int(rows[0]["SoDon"] or 0) == 0:
        raise BookingError("Đơn hàng không còn ở trạng thái chờ thanh toán.")


def my_orders(customer_code: str) -> list[dict]:
    rows = query(MY_ORDERS_SQL, (customer_code,))
    for r in rows:
        r["ConLaiGiay"] = max(int(r["ConLaiGiay"] or 0), 0)
    return rows


def friendly_booking_error(code: int | None, message: str) -> str:
    """Đổi lỗi SQL thường gặp khi đặt vé sang câu dễ hiểu cho khách."""
    text = message or ""
    if "UQ_Ve_GheSuat" in text or code in (2627, 2601):
        return "Có ghế vừa được người khác giữ hoặc mua. Hãy chọn ghế khác."
    if code == 51005:
        return "Suất chiếu đã bắt đầu, không đặt vé được nữa."
    if code == 51008:
        return "Đã quá thời gian giữ chỗ nên không thanh toán được. Ghế sẽ được mở lại, bạn hãy đặt lại."
    return text
