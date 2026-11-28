-- trg_KhachHang_RoiNhau: rời nhau NHAN_VIEN/KHACH_HANG trên KHACH_HANG, câu 1.1 → 52401
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_KhachHang_RoiNhau
ON dbo.KHACH_HANG
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @kh VARCHAR(10), @msg NVARCHAR(400);

    SELECT TOP (1) @kh = i.MaKhachHang
    FROM inserted AS i
    JOIN dbo.NHAN_VIEN AS nv ON nv.MaNhanVien = i.MaKhachHang
    ORDER BY i.MaKhachHang;
    IF @kh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Khách hàng: ', @kh, N' đang là nhân viên, không được đồng thời là khách hàng');
        ROLLBACK;
        THROW 52401, @msg, 1;
    END
END;
GO
