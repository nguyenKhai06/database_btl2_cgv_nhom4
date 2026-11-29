-- trg_SuatChieu_HopLe: RB3 trên SUAT_CHIEU, câu 1.1 → 52101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_SuatChieu_HopLe
ON dbo.SUAT_CHIEU
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE(NgayChieu) OR UPDATE(MaPhim) OR UPDATE(DinhDangChieu)
                OR UPDATE(MaChiNhanh) OR UPDATE(MaPhong))
        RETURN;

    DECLARE @sc VARCHAR(10), @phim VARCHAR(10), @dd VARCHAR(4), @cn VARCHAR(10), @p VARCHAR(5),
            @lp VARCHAR(4), @ngay DATE, @kc DATE, @msg NVARCHAR(400);

    SELECT TOP (1) @sc = i.MaSuatChieu, @phim = i.MaPhim, @ngay = i.NgayChieu, @kc = bp.NgayKhoiChieu
    FROM inserted AS i
    JOIN dbo.BO_PHIM AS bp ON bp.MaPhim = i.MaPhim
    WHERE i.NgayChieu < bp.NgayKhoiChieu
    ORDER BY i.MaSuatChieu;
    IF @sc IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: ', @sc, N' chiếu ngày ', CONVERT(CHAR(10), @ngay, 103),
                          N' trước ngày khởi chiếu ', CONVERT(CHAR(10), @kc, 103), N' của phim ', @phim);
        ROLLBACK;
        THROW 52101, @msg, 1;
    END

    SELECT TOP (1) @sc = i.MaSuatChieu, @phim = i.MaPhim, @dd = i.DinhDangChieu
    FROM inserted AS i
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DINH_DANG_PHIM AS d
                      WHERE d.MaPhim = i.MaPhim AND d.DinhDang = i.DinhDangChieu)
    ORDER BY i.MaSuatChieu;
    IF @sc IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phim ', @phim, N' không có định dạng ', @dd, N' (suất ', @sc, N')');
        ROLLBACK;
        THROW 52101, @msg, 1;
    END

    SELECT TOP (1) @sc = i.MaSuatChieu, @dd = i.DinhDangChieu, @cn = i.MaChiNhanh, @p = i.MaPhong,
                   @lp = pc.LoaiPhong
    FROM inserted AS i
    JOIN dbo.PHONG_CHIEU AS pc ON pc.MaChiNhanh = i.MaChiNhanh AND pc.MaPhong = i.MaPhong
    WHERE i.DinhDangChieu <> pc.LoaiPhong
    ORDER BY i.MaSuatChieu;
    IF @sc IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: định dạng ', @dd, N' của suất ', @sc, N' không khớp phòng ',
                          @cn, N'-', @p, N' (', @lp, N')');
        ROLLBACK;
        THROW 52101, @msg, 1;
    END
END;
GO

EXEC sp_settriggerorder @triggername = N'dbo.trg_SuatChieu_HopLe', @order = N'First', @stmttype = N'INSERT';
EXEC sp_settriggerorder @triggername = N'dbo.trg_SuatChieu_HopLe', @order = N'First', @stmttype = N'UPDATE';
GO
