-- 02_helpers.sql: hàm và view dùng chung cho câu 1.1, 2.1, 2.2, 2.3, 2.4
USE CGV_Nhom4;
GO

-- RB8: thời hạn giữ chỗ T (phút)
CREATE OR ALTER FUNCTION dbo.fn_ThoiHanGiuCho()
RETURNS INT
AS
BEGIN
    RETURN 10;
END;
GO

-- RB5: loại ngày của suất chiếu để tra bảng giá
CREATE OR ALTER FUNCTION dbo.fn_LoaiNgay(@Ngay DATE)
RETURNS VARCHAR(11)
AS
BEGIN
    IF @Ngay IS NULL RETURN NULL;
    RETURN CASE WHEN DATEDIFF(DAY, '19000101', @Ngay) % 7 IN (5, 6)
                THEN 'CUOI_TUAN' ELSE 'NGAY_THUONG' END;
END;
GO

-- RB4, RB9: giờ bắt đầu và kết thúc của suất chiếu
CREATE OR ALTER VIEW dbo.v_SuatChieuThoiGian
AS
SELECT sc.MaSuatChieu,
       sc.MaPhim,
       sc.MaChiNhanh,
       sc.MaPhong,
       sc.NgayChieu,
       t.BatDau,
       DATEADD(MINUTE, p.ThoiLuong, t.BatDau) AS KetThuc
FROM dbo.SUAT_CHIEU AS sc
JOIN dbo.BO_PHIM    AS p ON p.MaPhim = sc.MaPhim
CROSS APPLY (
    SELECT DATEADD(SECOND,
                   DATEDIFF(SECOND, CAST('00:00:00' AS TIME(0)), sc.KhungGioChieu),
                   CAST(sc.NgayChieu AS DATETIME2(0))) AS BatDau
) AS t;
GO

-- Câu 2.2.2 (RB10): công thức TongTien của đơn
CREATE OR ALTER VIEW dbo.v_TongTienDon
AS
SELECT dh.MaDonHang,
       ve.TongVe,
       cb.TongCombo,
       g.MucGiam,
       s.S - g.MucGiam AS TongTien
FROM dbo.DON_HANG AS dh
CROSS APPLY (
    SELECT ISNULL(SUM(v.GiaVe), 0) AS TongVe
    FROM dbo.VE AS v
    WHERE v.MaDonHang = dh.MaDonHang
) AS ve
CROSS APPLY (
    SELECT ISNULL(SUM(c.SoLuong * co.Gia), 0) AS TongCombo
    FROM dbo.CO_MUA_COMBO AS c
    JOIN dbo.COMBO        AS co ON co.MaCombo = c.MaCombo
    WHERE c.MaDonHang = dh.MaDonHang
) AS cb
CROSS APPLY (SELECT ve.TongVe + cb.TongCombo AS S) AS s
LEFT JOIN dbo.KHUYEN_MAI AS km ON km.MaKhuyenMai = dh.MaKhuyenMai
CROSS APPLY (
    SELECT CAST(CASE km.LoaiVoucher
                    WHEN 'PHAN_TRAM'    THEN CAST(s.S AS BIGINT) * km.GiaTriUuDai / 100
                    WHEN 'TIEN_CO_DINH' THEN IIF(km.GiaTriUuDai < s.S, km.GiaTriUuDai, s.S)
                    ELSE 0
                END AS INT) AS MucGiam
) AS g;
GO
