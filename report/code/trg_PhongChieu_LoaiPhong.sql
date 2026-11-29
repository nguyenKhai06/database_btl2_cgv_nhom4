-- trg_PhongChieu_LoaiPhong: RB3 khi đổi LoaiPhong, câu 1.1 → 52101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_PhongChieu_LoaiPhong
ON dbo.PHONG_CHIEU
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) OR NOT UPDATE(LoaiPhong) RETURN;

    DECLARE @cn VARCHAR(10), @p VARCHAR(5), @lp VARCHAR(4), @sc VARCHAR(10), @dd VARCHAR(4), @so INT,
            @msg NVARCHAR(400);

    SELECT TOP (1) @cn = i.MaChiNhanh, @p = i.MaPhong, @lp = i.LoaiPhong, @sc = s.MaSuatChieu,
                   @dd = s.DinhDangChieu
    FROM inserted AS i
    JOIN dbo.SUAT_CHIEU AS s
      ON s.MaChiNhanh = i.MaChiNhanh AND s.MaPhong = i.MaPhong AND s.DinhDangChieu <> i.LoaiPhong
    ORDER BY i.MaChiNhanh, i.MaPhong, s.MaSuatChieu;

    IF @sc IS NOT NULL
    BEGIN
        SELECT @so = COUNT(*) FROM dbo.SUAT_CHIEU
        WHERE MaChiNhanh = @cn AND MaPhong = @p AND DinhDangChieu <> @lp;
        SET @msg = CONCAT(N'Phòng chiếu: không đổi ', @cn, N'-', @p, N' sang ', @lp, N' vì còn ', @so,
                          N' suất khác định dạng (ví dụ ', @sc, N' ', @dd, N')');
        ROLLBACK;
        THROW 52101, @msg, 1;
    END
END;
GO
