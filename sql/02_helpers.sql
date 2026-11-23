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

-- ===================== BẢN KHUNG =====================
-- Hai view dưới đây tạm trả về tập rỗng, đúng tên và kiểu cột, để các file khác
-- tham chiếu được trước khi có bảng. Người 1 thay thân bằng truy vấn thật
-- (SUAT_CHIEU JOIN BO_PHIM; DON_HANG, VE, CO_MUA_COMBO, COMBO, KHUYEN_MAI) sau khi có 01_schema.sql.

CREATE OR ALTER VIEW dbo.v_SuatChieuThoiGian
AS
SELECT CAST(NULL AS VARCHAR(10))   AS MaSuatChieu,
       CAST(NULL AS VARCHAR(10))   AS MaPhim,
       CAST(NULL AS VARCHAR(10))   AS MaChiNhanh,
       CAST(NULL AS VARCHAR(5))    AS MaPhong,
       CAST(NULL AS DATE)          AS NgayChieu,
       CAST(NULL AS DATETIME2(0))  AS BatDau,
       CAST(NULL AS DATETIME2(0))  AS KetThuc
WHERE 1 = 0;
GO

CREATE OR ALTER VIEW dbo.v_TongTienDon
AS
SELECT CAST(NULL AS VARCHAR(10)) AS MaDonHang,
       CAST(NULL AS INT)         AS TongVe,
       CAST(NULL AS INT)         AS TongCombo,
       CAST(NULL AS INT)         AS MucGiam,
       CAST(NULL AS INT)         AS TongTien
WHERE 1 = 0;
GO
