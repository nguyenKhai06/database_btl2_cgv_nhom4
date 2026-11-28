-- trg_PhongChieu_XoaCuoi: toàn phần CHI_NHANH – PHONG_CHIEU, câu 1.1 → 52501
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_PhongChieu_XoaCuoi
ON dbo.PHONG_CHIEU
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cn VARCHAR(10), @p VARCHAR(5), @msg NVARCHAR(400);

    SELECT TOP (1) @cn = d.MaChiNhanh, @p = d.MaPhong
    FROM deleted AS d
    WHERE EXISTS (SELECT 1 FROM dbo.CHI_NHANH WHERE MaChiNhanh = d.MaChiNhanh)
      AND NOT EXISTS (SELECT 1 FROM dbo.PHONG_CHIEU WHERE MaChiNhanh = d.MaChiNhanh)
    ORDER BY d.MaChiNhanh, d.MaPhong;
    IF @cn IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Phòng chiếu: không xóa được phòng cuối cùng của chi nhánh ', @cn, N' (', @p, N')');
        ROLLBACK;
        THROW 52501, @msg, 1;
    END
END;
GO
