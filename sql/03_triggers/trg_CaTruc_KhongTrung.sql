-- trg_CaTruc_KhongTrung: RB13 khi sửa giờ ca trực, câu 1.1 → 53301
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_CaTruc_KhongTrung
ON dbo.CA_TRUC
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(NgayTruc) OR UPDATE(GioBatDau) OR UPDATE(GioKetThuc)) RETURN;

    DECLARE @nv VARCHAR(10), @ca1 VARCHAR(10), @ca2 VARCHAR(10), @ngay DATE,
            @bd1 TIME(0), @kt1 TIME(0), @bd2 TIME(0), @kt2 TIME(0), @msg NVARCHAR(400);

    SELECT TOP (1) @nv = k1.MaNhanVien, @ngay = a.NgayTruc,
                   @ca1 = a.MaCaTruc, @bd1 = a.GioBatDau, @kt1 = a.GioKetThuc,
                   @ca2 = b.MaCaTruc, @bd2 = b.GioBatDau, @kt2 = b.GioKetThuc
    FROM inserted AS a
    JOIN dbo.DANG_KY_CA AS k1 ON k1.MaCaTruc = a.MaCaTruc
    JOIN dbo.DANG_KY_CA AS k2 ON k2.MaNhanVien = k1.MaNhanVien AND k2.MaCaTruc <> a.MaCaTruc
    JOIN dbo.CA_TRUC    AS b  ON b.MaCaTruc = k2.MaCaTruc
    WHERE b.NgayTruc = a.NgayTruc
      AND a.GioBatDau < b.GioKetThuc
      AND b.GioBatDau < a.GioKetThuc
    ORDER BY a.MaCaTruc, k1.MaNhanVien, b.MaCaTruc;

    IF @nv IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Ca trực: đổi giờ ', @ca1, N' thành ', CONVERT(CHAR(10), @ngay, 103), N' ',
                          CONVERT(CHAR(5), @bd1, 108), N'–', CONVERT(CHAR(5), @kt1, 108),
                          N' làm nhân viên ', @nv, N' trùng với ca ', @ca2, N' (',
                          CONVERT(CHAR(5), @bd2, 108), N'–', CONVERT(CHAR(5), @kt2, 108), N')');
        ROLLBACK;
        THROW 53301, @msg, 1;
    END
END;
GO
