-- trg_ChiNhanh_QuanLy: RB12 trên CHI_NHANH.MaNVQuanLy, câu 1.1 → 52302
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_ChiNhanh_QuanLy
ON dbo.CHI_NHANH
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(MaNVQuanLy) RETURN;

    DECLARE @cn VARCHAR(10), @ql VARCHAR(10), @cnNV VARCHAR(10), @msg NVARCHAR(400);

    SELECT TOP (1) @cn = i.MaChiNhanh, @ql = i.MaNVQuanLy, @cnNV = nv.MaChiNhanh
    FROM inserted AS i
    JOIN dbo.NHAN_VIEN AS nv ON nv.MaNhanVien = i.MaNVQuanLy
    WHERE nv.MaChiNhanh <> i.MaChiNhanh
    ORDER BY i.MaChiNhanh;
    IF @cn IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Chi nhánh: người quản lý ', @ql, N' của ', @cn, N' không làm tại ', @cn,
                          N' (đang làm ở ', @cnNV, N')');
        ROLLBACK;
        THROW 52302, @msg, 1;
    END

    UPDATE nv
    SET MaQuanLy = IIF(nv.MaNhanVien = i.MaNVQuanLy, NULL, i.MaNVQuanLy)
    FROM dbo.NHAN_VIEN AS nv
    JOIN inserted AS i ON i.MaChiNhanh = nv.MaChiNhanh AND i.MaNVQuanLy IS NOT NULL
    LEFT JOIN deleted AS d ON d.MaChiNhanh = i.MaChiNhanh
    WHERE (d.MaChiNhanh IS NULL OR d.MaNVQuanLy IS NULL OR d.MaNVQuanLy <> i.MaNVQuanLy)
      AND (nv.MaNhanVien = i.MaNVQuanLy OR nv.MaQuanLy IS NULL);
END;
GO
