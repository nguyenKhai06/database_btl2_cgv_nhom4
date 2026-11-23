-- 05_crud_suatchieu.sql  (Người 2)
-- Câu 2.1: sp_SuatChieu_Them, sp_SuatChieu_Sua, sp_SuatChieu_Xoa.
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 4a, 5, 6a).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
USE CGV_Nhom4;
GO

-- ===================== BẢN KHUNG =====================
-- Tên, thứ tự và kiểu tham số đã chốt theo Hợp đồng chung; ứng dụng (Người 4) gọi đúng như vậy.
-- Thân tạm thời chỉ báo lỗi 52999 để ứng dụng thử được đường hiển thị lỗi.
-- Người 2 thay phần thân bằng các kiểm tra và câu lệnh thật, GIỮ NGUYÊN tên và tham số.

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Them
    @MaSuatChieu   VARCHAR(10),
    @MaPhim        VARCHAR(10),
    @MaChiNhanh    VARCHAR(10),
    @MaPhong       VARCHAR(5),
    @NgayChieu     DATE,
    @KhungGioChieu TIME(0),
    @DinhDangChieu VARCHAR(4),
    @LongTieng     CHAR(1)
AS
BEGIN
    SET NOCOUNT ON;
    THROW 52999, N'sp_SuatChieu_Them: chưa làm (bản khung)', 1;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Sua
    @MaSuatChieu   VARCHAR(10),
    @MaPhim        VARCHAR(10),
    @MaChiNhanh    VARCHAR(10),
    @MaPhong       VARCHAR(5),
    @NgayChieu     DATE,
    @KhungGioChieu TIME(0),
    @DinhDangChieu VARCHAR(4),
    @LongTieng     CHAR(1)
AS
BEGIN
    SET NOCOUNT ON;
    THROW 52999, N'sp_SuatChieu_Sua: chưa làm (bản khung)', 1;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Xoa
    @MaSuatChieu VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    THROW 52999, N'sp_SuatChieu_Xoa: chưa làm (bản khung)', 1;
END;
GO
