-- 07_functions.sql  (Người 4)
-- Câu 2.4: fn_HangThanhVien, fn_GoiYGheLienTiep.
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 4b, 6c).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
USE CGV_Nhom4;
GO

-- ===================== BẢN KHUNG =====================
-- Hàm không được THROW, nên bản khung trả về chuỗi "Lỗi: ..." như quy ước.
-- Người 4 thay thân bằng con trỏ và IF/LOOP, GIỮ NGUYÊN tên, tham số và kiểu trả về.

-- Hạng thành viên theo chi tiêu trong năm: THUONG, VIP, VVIP hoặc "Lỗi: ...".
CREATE OR ALTER FUNCTION dbo.fn_HangThanhVien(@MaKhachHang VARCHAR(10), @Nam SMALLINT)
RETURNS NVARCHAR(50)
AS
BEGIN
    RETURN N'Lỗi: fn_HangThanhVien chưa làm (bản khung)';
END;
GO

-- Gợi ý dãy @SoGhe ghế trống liền nhau trong một hàng, ví dụ 'B03-B06'; NULL nếu không có.
CREATE OR ALTER FUNCTION dbo.fn_GoiYGheLienTiep(@MaSuatChieu VARCHAR(10), @SoGhe INT)
RETURNS NVARCHAR(50)
AS
BEGIN
    RETURN N'Lỗi: fn_GoiYGheLienTiep chưa làm (bản khung)';
END;
GO
