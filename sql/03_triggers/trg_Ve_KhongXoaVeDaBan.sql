-- trg_Ve_KhongXoaVeDaBan: RB8(g), không xóa vé của đơn đã thanh toán, câu 1.1 → 51006
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_Ve_KhongXoaVeDaBan
ON dbo.VE
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ve VARCHAR(10), @dh VARCHAR(10), @msg NVARCHAR(400);

    -- Không chặn đơn HET_HAN: trg_DonHang_TrangThai tự xóa vé của đơn hết hạn để trả ghế
    SELECT TOP (1) @ve = d.MaVe, @dh = d.MaDonHang
    FROM deleted AS d
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = d.MaDonHang
    WHERE dh.TrangThai = 'DA_THANH_TOAN';

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: không được xóa vé của đơn đã thanh toán (vé ', @ve, N', đơn ', @dh, N')');
        ROLLBACK;
        THROW 51006, @msg, 1;
    END
END;
GO
