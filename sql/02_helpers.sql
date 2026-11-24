-- 02_helpers.sql  (Người 1)
-- fn_ThoiHanGiuCho, fn_LoaiNgay, v_SuatChieuThoiGian, v_TongTienDon.
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 1c, 4b, 4c).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
USE CGV_Nhom4;
GO

-- Thời hạn giữ chỗ T (phút). Nguồn duy nhất của T, không viết cứng số 10 ở chỗ khác.
CREATE OR ALTER FUNCTION dbo.fn_ThoiHanGiuCho()
RETURNS INT
AS
BEGIN
    RETURN 10;
END;
GO

-- Ngày thường hay cuối tuần, không phụ thuộc SET DATEFIRST.
-- 01/01/1900 là thứ Hai, nên số dư 5 = thứ Bảy, 6 = Chủ nhật.
CREATE OR ALTER FUNCTION dbo.fn_LoaiNgay(@Ngay DATE)
RETURNS VARCHAR(11)
AS
BEGIN
    IF @Ngay IS NULL RETURN NULL;
    RETURN CASE WHEN DATEDIFF(DAY, '19000101', @Ngay) % 7 IN (5, 6)
                THEN 'CUOI_TUAN' ELSE 'NGAY_THUONG' END;
END;
GO

-- ===================== VIEW =====================
-- View = một câu SELECT được đặt tên, không lưu dữ liệu riêng; mỗi lần truy vấn
-- thì tính lại trên dữ liệu hiện tại của bảng gốc. Cả nhóm lấy giờ suất chiếu và
-- tổng tiền đơn từ hai view này, để công thức chỉ nằm ở MỘT chỗ.

-- Thời điểm bắt đầu và kết thúc của mỗi suất chiếu (dùng ở RB4, RB9, sp_SuatChieu_*,
-- sp_TraCuuSuatChieu, fn_GoiYGheLienTiep).
--   BatDau  = NgayChieu + KhungGioChieu
--   KetThuc = BatDau + ThoiLuong (phút) của phim
-- Dùng DATETIME2 (có cả ngày) chứ không dùng TIME, nên suất 23:00 dài 130 phút
-- kết thúc lúc 01:10 NGÀY HÔM SAU, không bị quay vòng về 01:10 cùng ngày.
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
-- CROSS APPLY dùng như "đặt tên cho một biểu thức" để khỏi viết lại công thức BatDau
CROSS APPLY (
    -- Ngày (00:00) cộng thêm số giây của khung giờ
    SELECT DATEADD(SECOND,
                   DATEDIFF(SECOND, CAST('00:00:00' AS TIME(0)), sc.KhungGioChieu),
                   CAST(sc.NgayChieu AS DATETIME2(0))) AS BatDau
) AS t;
GO

-- Tổng tiền của mỗi đơn theo RB10 (dùng trong 5 trigger câu 2.2.2).
--   TongVe    = tổng GiaVe các vé của đơn
--   TongCombo = tổng SoLuong x Gia các combo của đơn
--   S         = TongVe + TongCombo (tổng trước giảm)
--   MucGiam   = voucher PHAN_TRAM    : FLOOR(S x GiaTriUuDai / 100)
--               voucher TIEN_CO_DINH : MIN(GiaTriUuDai, S)   (không giảm quá số tiền phải trả)
--               thẻ quà / không có KM: 0
--   TongTien  = S - MucGiam  (luôn >= 0)
-- Đơn chưa có vé hay combo nào vẫn có dòng, với mọi số tiền = 0.
-- Lưu ý: view tính theo giá combo HIỆN TẠI. Đơn đã thanh toán thì số tiền chốt nằm ở
-- DON_HANG.TongTien; trigger không tính lại đơn đã thanh toán khi giá combo đổi.
CREATE OR ALTER VIEW dbo.v_TongTienDon
AS
SELECT dh.MaDonHang,
       ve.TongVe,
       cb.TongCombo,
       g.MucGiam,
       s.S - g.MucGiam AS TongTien
FROM dbo.DON_HANG AS dh
-- Tổng tiền vé của đơn (không có vé thì SUM ra NULL, ISNULL đổi thành 0)
CROSS APPLY (
    SELECT ISNULL(SUM(v.GiaVe), 0) AS TongVe
    FROM dbo.VE AS v
    WHERE v.MaDonHang = dh.MaDonHang
) AS ve
-- Tổng tiền combo của đơn
CROSS APPLY (
    SELECT ISNULL(SUM(c.SoLuong * co.Gia), 0) AS TongCombo
    FROM dbo.CO_MUA_COMBO AS c
    JOIN dbo.COMBO        AS co ON co.MaCombo = c.MaCombo
    WHERE c.MaDonHang = dh.MaDonHang
) AS cb
CROSS APPLY (SELECT ve.TongVe + cb.TongCombo AS S) AS s
-- LEFT JOIN vì đơn có thể không dùng khuyến mãi (MaKhuyenMai rỗng)
LEFT JOIN dbo.KHUYEN_MAI AS km ON km.MaKhuyenMai = dh.MaKhuyenMai
CROSS APPLY (
    SELECT CAST(CASE km.LoaiVoucher
                    -- Chia số nguyên cho số nguyên dương = làm tròn xuống (FLOOR).
                    -- Đổi sang BIGINT trước khi nhân để S x GiaTriUuDai không tràn INT.
                    WHEN 'PHAN_TRAM'    THEN CAST(s.S AS BIGINT) * km.GiaTriUuDai / 100
                    WHEN 'TIEN_CO_DINH' THEN IIF(km.GiaTriUuDai < s.S, km.GiaTriUuDai, s.S)
                    ELSE 0              -- thẻ quà (LoaiVoucher rỗng) hoặc không có KM
                END AS INT) AS MucGiam
) AS g;
GO
