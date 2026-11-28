-- trg_DinhDangPhim_Xoa: RB3 khi bỏ định dạng của phim, câu 1.1 → 52101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DinhDangPhim_Xoa
ON dbo.DINH_DANG_PHIM
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    DECLARE @phim VARCHAR(10), @dd VARCHAR(4), @sc VARCHAR(10), @so INT, @msg NVARCHAR(400);

    SELECT TOP (1) @phim = s.MaPhim, @dd = s.DinhDangChieu, @sc = s.MaSuatChieu
    FROM dbo.SUAT_CHIEU AS s
    JOIN (SELECT DISTINCT MaPhim, DinhDang FROM deleted) AS d
      ON d.MaPhim = s.MaPhim AND d.DinhDang = s.DinhDangChieu
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DINH_DANG_PHIM AS x
                      WHERE x.MaPhim = s.MaPhim AND x.DinhDang = s.DinhDangChieu)
    ORDER BY s.MaPhim, s.DinhDangChieu, s.MaSuatChieu;

    IF @sc IS NOT NULL
    BEGIN
        SELECT @so = COUNT(*) FROM dbo.SUAT_CHIEU WHERE MaPhim = @phim AND DinhDangChieu = @dd;
        SET @msg = CONCAT(N'Định dạng phim: không bỏ được ', @dd, N' của phim ', @phim, N' vì còn ',
                          @so, N' suất dùng (ví dụ ', @sc, N')');
        ROLLBACK;
        THROW 52101, @msg, 1;
    END
END;
GO
