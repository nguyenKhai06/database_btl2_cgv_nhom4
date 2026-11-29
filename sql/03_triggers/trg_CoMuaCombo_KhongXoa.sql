-- trg_CoMuaCombo_KhongXoa: RB8(g), không xóa combo của đơn đã thanh toán, câu 1.1 → 53003
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_CoMuaCombo_KhongXoa
ON dbo.CO_MUA_COMBO
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cb VARCHAR(10), @dh VARCHAR(10), @msg NVARCHAR(400);

    SELECT TOP (1) @cb = d.MaCombo, @dh = d.MaDonHang
    FROM deleted AS d
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = d.MaDonHang
    WHERE dh.TrangThai = 'DA_THANH_TOAN';

    IF @cb IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Combo: không được xóa combo của đơn đã thanh toán (đơn ', @dh, N', combo ', @cb, N')');
        ROLLBACK;
        THROW 53003, @msg, 1;
    END
END;
GO
