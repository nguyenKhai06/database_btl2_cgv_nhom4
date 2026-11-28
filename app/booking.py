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
import json
import re
from datetime import date
from time import sleep

import pyodbc

from db import execute_returning, parse_error, query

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
       dh.MaKhuyenMai, km.Ten AS TenKhuyenMai, km.ThongTinQua, km.LoaiVoucher, km.GiaTriUuDai,
       totals.TongVe, totals.TongCombo, totals.MucGiam,
       DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat) AS HanThanhToan,
       DATEDIFF(SECOND, CAST(SYSDATETIME() AS DATETIME2(0)),
                DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), dh.ThoiGianDat)) AS ConLaiGiay
FROM dbo.DON_HANG AS dh
JOIN dbo.v_TongTienDon AS totals ON totals.MaDonHang = dh.MaDonHang
LEFT JOIN dbo.KHUYEN_MAI AS km ON km.MaKhuyenMai = dh.MaKhuyenMai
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

# Chung cho các lệnh ghi: khóa đơn tới lúc commit, kiểm tra chủ sở hữu và hạn bằng giờ SQL.
ORDER_EDIT_GUARD = """
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @DH VARCHAR(10) = ?, @KH VARCHAR(10) = ?;
DECLARE @NgayDat DATETIME2(0), @TrangThai VARCHAR(14);
SELECT @NgayDat = ThoiGianDat, @TrangThai = TrangThai
FROM dbo.DON_HANG WITH (UPDLOCK, HOLDLOCK)
WHERE MaDonHang = @DH AND MaKhachHang = @KH;
IF @NgayDat IS NULL THROW 54104, N'Đơn hàng: không tìm thấy đơn của bạn', 1;
IF @TrangThai <> 'CHO_THANH_TOAN' THROW 54105, N'Đơn hàng: không còn chờ thanh toán', 1;
IF DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), @NgayDat) <= CAST(SYSDATETIME() AS DATETIME2(0))
    THROW 51008, N'Đơn hàng: đã hết thời gian giữ ghế', 1;
"""

# Khóa tồn kho theo mã combo trước khi trigger kiểm tra/trừ; hai đơn không cùng đọc phần cuối.
PAY_SQL = ORDER_EDIT_GUARD + """
DECLARE @PT VARCHAR(8) = ?, @DaXem INT = ?, @CN VARCHAR(10), @CB VARCHAR(10), @Ton INT;
SELECT @CN = MIN(MaChiNhanh) FROM dbo.VE WHERE MaDonHang = @DH;
DECLARE stock_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT MaCombo FROM dbo.CO_MUA_COMBO WHERE MaDonHang = @DH ORDER BY MaCombo;
OPEN stock_cursor;
FETCH NEXT FROM stock_cursor INTO @CB;
WHILE @@FETCH_STATUS = 0
BEGIN
    SELECT @Ton = SoLuongTonKho FROM dbo.DUOC_BAN_TAI WITH (UPDLOCK, HOLDLOCK)
    WHERE MaChiNhanh = @CN AND MaCombo = @CB;
    FETCH NEXT FROM stock_cursor INTO @CB;
END;
CLOSE stock_cursor;
-- Giữ giá combo và ưu đãi tới commit; trigger sửa giá có thể cần khóa đơn nên vẫn phải retry 1205.
DECLARE @Gia INT, @KM VARCHAR(10), @GiaTri INT, @Tong INT;
OPEN stock_cursor;
FETCH NEXT FROM stock_cursor INTO @CB;
WHILE @@FETCH_STATUS = 0
BEGIN
    SELECT @Gia = Gia FROM dbo.COMBO WITH (UPDLOCK, HOLDLOCK) WHERE MaCombo = @CB;
    FETCH NEXT FROM stock_cursor INTO @CB;
END;
CLOSE stock_cursor;
DEALLOCATE stock_cursor;
SELECT @KM = MaKhuyenMai FROM dbo.DON_HANG WHERE MaDonHang = @DH;
IF @KM IS NOT NULL
    SELECT @GiaTri = GiaTriUuDai FROM dbo.KHUYEN_MAI WITH (UPDLOCK, HOLDLOCK) WHERE MaKhuyenMai = @KM;
SELECT @Tong = TongTien FROM dbo.v_TongTienDon WHERE MaDonHang = @DH;
IF @Tong IS NULL OR @Tong <> @DaXem
    THROW 54108, N'Đơn hàng: giá đã thay đổi, hãy kiểm tra lại tổng tiền', 1;
DECLARE @kq TABLE (MaDonHang VARCHAR(10));
UPDATE dbo.DON_HANG
SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = @PT
OUTPUT inserted.MaDonHang INTO @kq (MaDonHang)
WHERE MaDonHang = @DH AND MaKhachHang = @KH AND TrangThai = 'CHO_THANH_TOAN';
SELECT COUNT(*) AS SoDon FROM @kq;
"""

COMBO_CATALOG_SQL = """
SELECT co.MaCombo, co.Ten, co.Gia, co.Loai, b.SoLuongTonKho,
       ISNULL(c.SoLuong, 0) AS SoLuong
FROM dbo.DON_HANG AS dh
CROSS APPLY (SELECT MIN(MaChiNhanh) AS CN FROM dbo.VE WHERE MaDonHang = dh.MaDonHang) AS v
JOIN dbo.DUOC_BAN_TAI AS b ON b.MaChiNhanh = v.CN
JOIN dbo.COMBO AS co ON co.MaCombo = b.MaCombo
LEFT JOIN dbo.CO_MUA_COMBO AS c ON c.MaDonHang = dh.MaDonHang AND c.MaCombo = co.MaCombo
WHERE dh.MaDonHang = ? AND dh.MaKhachHang = ?
ORDER BY co.MaCombo
"""

ORDER_COMBOS_SQL = """
SELECT c.MaCombo, c.SoLuong, co.Ten, co.Gia, CONVERT(BIGINT, c.SoLuong) * co.Gia AS ThanhTien
FROM dbo.CO_MUA_COMBO AS c JOIN dbo.COMBO AS co ON co.MaCombo = c.MaCombo
WHERE c.MaDonHang = ? ORDER BY c.MaCombo
"""

SAVE_COMBOS_SQL = ORDER_EDIT_GUARD + """
DECLARE @JSON NVARCHAR(MAX) = ?, @CN VARCHAR(10);
DECLARE @Chon TABLE (MaCombo VARCHAR(10) PRIMARY KEY, SoLuong INT NOT NULL);
INSERT @Chon SELECT MaCombo, SoLuong FROM OPENJSON(@JSON)
    WITH (MaCombo VARCHAR(10), SoLuong INT);
SELECT @CN = MIN(MaChiNhanh) FROM dbo.VE WHERE MaDonHang = @DH;
IF EXISTS (SELECT 1 FROM @Chon AS c LEFT JOIN dbo.DUOC_BAN_TAI AS b
           ON b.MaChiNhanh = @CN AND b.MaCombo = c.MaCombo WHERE b.MaCombo IS NULL)
    THROW 53001, N'Combo: không bán tại chi nhánh của suất chiếu', 1;
IF EXISTS (SELECT 1 FROM @Chon AS c JOIN dbo.DUOC_BAN_TAI AS b
           ON b.MaChiNhanh = @CN AND b.MaCombo = c.MaCombo
           WHERE c.SoLuong <= 0 OR c.SoLuong > b.SoLuongTonKho)
    THROW 53002, N'Combo: số lượng vượt tồn kho hiện tại', 1;
DELETE FROM dbo.CO_MUA_COMBO WHERE MaDonHang = @DH;
INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong)
SELECT @DH, MaCombo, SoLuong FROM @Chon;
SELECT @DH AS MaDonHang;
"""

PROMOTIONS_SQL = """
SELECT km.MaKhuyenMai, km.Ten, km.MoTa, km.LoaiVoucher, km.GiaTriUuDai, km.ThongTinQua,
       km.NgayBatDau, km.NgayKetThuc,
       CASE WHEN CAST(dh.ThoiGianDat AS DATE) NOT BETWEEN km.NgayBatDau AND km.NgayKetThuc
            THEN N'Không còn hạn vào ngày đặt đơn'
            WHEN EXISTS (SELECT 1 FROM dbo.DON_HANG AS used
                         WHERE used.MaKhachHang = dh.MaKhachHang AND used.MaKhuyenMai = km.MaKhuyenMai
                           AND used.MaDonHang <> dh.MaDonHang AND used.TrangThai <> 'HET_HAN')
            THEN N'Đã dùng hoặc đang áp dụng cho đơn khác' ELSE N'' END AS LyDo
FROM dbo.DON_HANG AS dh
JOIN dbo.NHAN_KHUYEN_MAI AS nk ON nk.MaKhachHang = dh.MaKhachHang
JOIN dbo.KHUYEN_MAI AS km ON km.MaKhuyenMai = nk.MaKhuyenMai
WHERE dh.MaDonHang = ? AND dh.MaKhachHang = ? ORDER BY km.MaKhuyenMai
"""

APPLY_PROMOTION_SQL = ORDER_EDIT_GUARD + """
DECLARE @KM VARCHAR(10) = ?;
IF @KM IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.NHAN_KHUYEN_MAI WHERE MaKhachHang = @KH AND MaKhuyenMai = @KM)
        THROW 54106, N'Ưu đãi: không thuộc tài khoản của bạn', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.KHUYEN_MAI WHERE MaKhuyenMai = @KM
                   AND CAST(@NgayDat AS DATE) BETWEEN NgayBatDau AND NgayKetThuc)
        THROW 53101, N'Ưu đãi: không còn hạn vào ngày đặt đơn', 1;
    IF EXISTS (SELECT 1 FROM dbo.DON_HANG WHERE MaKhachHang = @KH AND MaKhuyenMai = @KM
                AND MaDonHang <> @DH AND TrangThai <> 'HET_HAN')
        THROW 54107, N'Ưu đãi: đã dùng hoặc đang áp dụng cho đơn khác', 1;
END;
UPDATE dbo.DON_HANG SET MaKhuyenMai = @KM WHERE MaDonHang = @DH;
SELECT @DH AS MaDonHang;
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
    order["combos"] = query(ORDER_COMBOS_SQL, (order_code,))
    order["ConLaiGiay"] = max(int(order["ConLaiGiay"] or 0), 0)
    return order


def _execute_checkout(sql: str, params: tuple) -> list[dict]:
    # 1205 đã rollback toàn giao dịch; execute_returning mở kết nối mới và chạy lại cả guard.
    for attempt in range(3):
        try:
            return execute_returning(sql, params)
        except pyodbc.Error as error:
            if parse_error(error)[0] != 1205 or attempt == 2:
                raise
            sleep(0.05 * (attempt + 1))


def pay_order(order_code: str, customer_code: str, method: str, expected_total) -> None:
    if method not in PAYMENT_METHODS:
        raise BookingError("Hãy chọn phương thức thanh toán.")
    raw = str(expected_total).strip()
    if not re.fullmatch(r'[0-9]{1,10}', raw) or int(raw) > 2147483647:
        raise BookingError('Vui lòng tải lại trang để xác nhận tổng tiền thanh toán.')
    rows = _execute_checkout(PAY_SQL, (order_code, customer_code, method, int(raw)))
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
    if code == 1205:
        return 'Hệ thống đang bận, hãy thử lại.'
    if code == 54108:
        return 'Giá đã thay đổi, hãy kiểm tra lại tổng tiền trước khi thanh toán.'
    if 'UX_DonHang_KhuyenMai' in text or code == 54107:
        return 'Ưu đãi đã dùng hoặc đang áp dụng cho đơn khác. Hãy chọn ưu đãi khác.'
    if code == 53001:
        return 'Combo không bán tại chi nhánh này. Hãy tải lại danh sách combo.'
    if code == 53002:
        return 'Combo không đủ tồn kho. Hãy giảm số lượng hoặc chọn combo khác.'
    if code in (53003, 54105):
        return 'Đơn không còn chờ thanh toán, không thể thay đổi.'
    if code == 53101:
        return 'Ưu đãi không còn hạn vào ngày đặt đơn.'
    if code == 54106:
        return 'Ưu đãi không thuộc tài khoản của bạn.'
    if "UQ_Ve_GheSuat" in text or code in (2627, 2601):
        return "Có ghế vừa được người khác giữ hoặc mua. Hãy chọn ghế khác."
    if code == 51005:
        return "Suất chiếu đã bắt đầu, không đặt vé được nữa."
    if code == 51008:
        return "Đã quá thời gian giữ chỗ nên không thanh toán được. Ghế sẽ được mở lại, bạn hãy đặt lại."
    return text


def combo_catalog(order_code: str, customer_code: str) -> list[dict]:
    return query(COMBO_CATALOG_SQL, (order_code, customer_code))


def owned_promotions(order_code: str, customer_code: str) -> list[dict]:
    return query(PROMOTIONS_SQL, (order_code, customer_code))


def save_combos(order_code: str, customer_code: str, form) -> None:
    choices = []
    seen = set()
    for key in form:
        if not key.startswith('combo_'):
            continue
        code = key[6:].upper()
        raw = form.get(key, '').strip()
        if not re.fullmatch(r'[A-Za-z0-9]{1,10}', code):
            raise BookingError('Mã combo không hợp lệ.')
        if code in seen:
            raise BookingError('Danh sách combo bị trùng mã.')
        seen.add(code)
        if len(form.getlist(key)) != 1 or not re.fullmatch(r'[0-9]{1,10}', raw) or int(raw) > 2147483647:
            raise BookingError('Số lượng combo phải là số nguyên không âm hợp lệ.')
        if int(raw):
            choices.append(dict(MaCombo=code, SoLuong=int(raw)))
    _execute_checkout(SAVE_COMBOS_SQL, (order_code, customer_code, json.dumps(choices)))


def apply_promotion(order_code: str, customer_code: str, code: str) -> None:
    code = code.strip()
    if code and not re.fullmatch(r'[A-Za-z0-9]{1,10}', code):
        raise BookingError('Mã ưu đãi không hợp lệ.')
    _execute_checkout(APPLY_PROMOTION_SQL, (order_code, customer_code, code or None))
