-- trg_BoPhim_NgayKhoiChieu: RB3 khi dời NgayKhoiChieu, câu 1.1 → 52101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_BoPhim_NgayKhoiChieu
ON dbo.BO_PHIM
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) OR NOT UPDATE(NgayKhoiChieu) RETURN;

    DECLARE @phim VARCHAR(10), @kc DATE, @sc VARCHAR(10), @ngay DATE, @msg NVARCHAR(400);

    SELECT TOP (1) @phim = i.MaPhim, @kc = i.NgayKhoiChieu, @sc = s.MaSuatChieu, @ngay = s.NgayChieu
    FROM inserted AS i
    JOIN deleted AS d ON d.MaPhim = i.MaPhim AND i.NgayKhoiChieu > d.NgayKhoiChieu
    JOIN dbo.SUAT_CHIEU AS s ON s.MaPhim = i.MaPhim AND s.NgayChieu < i.NgayKhoiChieu
    ORDER BY i.MaPhim, s.NgayChieu, s.MaSuatChieu;

    IF @sc IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Phim: dời ngày khởi chiếu ', @phim, N' sang ', CONVERT(CHAR(10), @kc, 103),
                          N' làm suất ', @sc, N' (', CONVERT(CHAR(10), @ngay, 103),
                          N') chiếu trước ngày khởi chiếu');
        ROLLBACK;
        THROW 52101, @msg, 1;
    END
END;
GO
