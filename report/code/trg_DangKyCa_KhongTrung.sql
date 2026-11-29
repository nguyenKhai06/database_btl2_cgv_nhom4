-- trg_DangKyCa_KhongTrung: RB13 khi đăng ký ca, câu 1.1 → 53301
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DangKyCa_KhongTrung
ON dbo.DANG_KY_CA
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @nv VARCHAR(10), @ca1 VARCHAR(10), @ca2 VARCHAR(10), @ngay DATE,
            @bd1 TIME(0), @kt1 TIME(0), @bd2 TIME(0), @kt2 TIME(0), @msg NVARCHAR(400);

    SELECT TOP (1) @nv = i.MaNhanVien, @ngay = a.NgayTruc,
                   @ca1 = a.MaCaTruc, @bd1 = a.GioBatDau, @kt1 = a.GioKetThuc,
                   @ca2 = b.MaCaTruc, @bd2 = b.GioBatDau, @kt2 = b.GioKetThuc
    FROM inserted AS i
    JOIN dbo.CA_TRUC    AS a ON a.MaCaTruc = i.MaCaTruc
    JOIN dbo.DANG_KY_CA AS k ON k.MaNhanVien = i.MaNhanVien AND k.MaCaTruc <> i.MaCaTruc
    JOIN dbo.CA_TRUC    AS b ON b.MaCaTruc = k.MaCaTruc
    WHERE b.NgayTruc = a.NgayTruc
      AND a.GioBatDau < b.GioKetThuc
      AND b.GioBatDau < a.GioKetThuc
    ORDER BY i.MaNhanVien, a.MaCaTruc, b.MaCaTruc;

    IF @nv IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đăng ký ca: nhân viên ', @nv, N' trùng ca ngày ', CONVERT(CHAR(10), @ngay, 103),
                          N': ', @ca1, N' (', CONVERT(CHAR(5), @bd1, 108), N'–', CONVERT(CHAR(5), @kt1, 108),
                          N') giao với ', @ca2, N' (', CONVERT(CHAR(5), @bd2, 108), N'–',
                          CONVERT(CHAR(5), @kt2, 108), N')');
        ROLLBACK;
        THROW 53301, @msg, 1;
    END
END;
GO
