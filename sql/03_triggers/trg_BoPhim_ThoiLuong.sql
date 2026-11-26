-- 03_triggers/trg_BoPhim_ThoiLuong.sql  (Người 2)
-- Câu 2.2.1 (và 1.1): RB4 phía BO_PHIM. Tăng ThoiLuong làm giờ kết thúc mọi suất của phim lùi lại,
-- có thể lấn sang suất sau trong cùng phòng → 52201. Giảm thời lượng không thể gây chồng giờ.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_BoPhim_ThoiLuong
ON dbo.BO_PHIM
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) OR NOT UPDATE(ThoiLuong) RETURN;

    DECLARE @phim VARCHAR(10), @tlCu INT, @tlMoi INT,
            @a VARCHAR(10), @b VARCHAR(10), @cn VARCHAR(10), @p VARCHAR(5),
            @aBD DATETIME2(0), @aKT DATETIME2(0), @bBD DATETIME2(0), @bKT DATETIME2(0),
            @msg NVARCHAR(400);

    SELECT TOP (1)
           @phim = i.MaPhim, @tlCu = d.ThoiLuong, @tlMoi = i.ThoiLuong,
           @a = a.MaSuatChieu, @aBD = a.BatDau, @aKT = a.KetThuc,
           @b = b.MaSuatChieu, @bBD = b.BatDau, @bKT = b.KetThuc,
           @cn = a.MaChiNhanh, @p = a.MaPhong
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaPhim = i.MaPhim AND i.ThoiLuong > d.ThoiLuong
    JOIN dbo.v_SuatChieuThoiGian AS a ON a.MaPhim = i.MaPhim
    JOIN dbo.v_SuatChieuThoiGian AS b
      ON  b.MaChiNhanh  = a.MaChiNhanh
      AND b.MaPhong     = a.MaPhong
      AND b.MaSuatChieu <> a.MaSuatChieu
      AND a.BatDau < b.KetThuc
      AND b.BatDau < a.KetThuc
    ORDER BY i.MaPhim, a.MaSuatChieu, b.BatDau;

    IF @a IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Phim: tăng thời lượng ', @phim, N' từ ', @tlCu, N' lên ', @tlMoi,
                          N' phút làm suất ', @a, N' (', CONVERT(CHAR(10), @aBD, 103), N' ',
                          CONVERT(CHAR(5), @aBD, 108), N'–', CONVERT(CHAR(5), @aKT, 108),
                          N') chồng giờ với suất ', @b, N' (', CONVERT(CHAR(5), @bBD, 108), N'–',
                          CONVERT(CHAR(5), @bKT, 108), N') tại ', @cn, N'-', @p);
        ROLLBACK;
        THROW 52201, @msg, 1;
    END
END;
GO
