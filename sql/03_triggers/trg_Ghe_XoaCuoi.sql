-- trg_Ghe_XoaCuoi: toàn phần PHONG_CHIEU – GHE, câu 1.1 → 52501
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_Ghe_XoaCuoi
ON dbo.GHE
AFTER DELETE, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    IF EXISTS (SELECT 1 FROM inserted) AND NOT (UPDATE(MaChiNhanh) OR UPDATE(MaPhong)) RETURN;

    DECLARE @cn VARCHAR(10), @p VARCHAR(5), @msg NVARCHAR(400);

    SELECT TOP (1) @cn = d.MaChiNhanh, @p = d.MaPhong
    FROM deleted AS d
    WHERE EXISTS (SELECT 1 FROM dbo.PHONG_CHIEU AS pc
                  WHERE pc.MaChiNhanh = d.MaChiNhanh AND pc.MaPhong = d.MaPhong)
      AND NOT EXISTS (SELECT 1 FROM dbo.GHE AS g
                      WHERE g.MaChiNhanh = d.MaChiNhanh AND g.MaPhong = d.MaPhong)
    ORDER BY d.MaChiNhanh, d.MaPhong;
    IF @cn IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Ghế: phòng ', @cn, N'-', @p, N' không còn ghế nào (phòng phải có ít nhất một ghế)');
        ROLLBACK;
        THROW 52501, @msg, 1;
    END
END;
GO
