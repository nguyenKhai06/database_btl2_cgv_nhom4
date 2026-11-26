-- 03_triggers/trg_SuatChieu_KhongChongLap.sql  (Người 2)
-- Câu 2.2.1 (và 1.1): RB4, hai suất chiếu cùng phòng không được giao nhau về thời gian → 52201.
-- DML có thể vi phạm: INSERT SUAT_CHIEU; UPDATE SUAT_CHIEU (NgayChieu, KhungGioChieu, MaPhim,
-- MaChiNhanh, MaPhong); UPDATE BO_PHIM.ThoiLuong (xem trg_BoPhim_ThoiLuong).
-- Giờ bắt đầu, kết thúc lấy từ v_SuatChieuThoiGian (DATETIME2, nên suất qua nửa đêm vẫn đúng).
-- Suất sau bắt đầu đúng lúc suất trước kết thúc là hợp lệ.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_SuatChieu_KhongChongLap
ON dbo.SUAT_CHIEU
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE(NgayChieu) OR UPDATE(KhungGioChieu) OR UPDATE(MaPhim)
                OR UPDATE(MaChiNhanh) OR UPDATE(MaPhong))
        RETURN;

    DECLARE @a VARCHAR(10), @b VARCHAR(10), @cn VARCHAR(10), @p VARCHAR(5),
            @aBD DATETIME2(0), @aKT DATETIME2(0), @bBD DATETIME2(0), @bKT DATETIME2(0),
            @msg NVARCHAR(400);

    -- Bảng SUAT_CHIEU lúc này đã chứa các dòng mới, nên so mỗi suất vừa ghi với mọi suất khác
    -- cùng phòng là bắt được cả hai dòng mới chồng nhau trong cùng một câu lệnh.
    SELECT TOP (1)
           @a = a.MaSuatChieu, @aBD = a.BatDau, @aKT = a.KetThuc,
           @b = b.MaSuatChieu, @bBD = b.BatDau, @bKT = b.KetThuc,
           @cn = a.MaChiNhanh, @p = a.MaPhong
    FROM inserted AS i
    JOIN dbo.v_SuatChieuThoiGian AS a ON a.MaSuatChieu = i.MaSuatChieu
    JOIN dbo.v_SuatChieuThoiGian AS b
      ON  b.MaChiNhanh  = a.MaChiNhanh
      AND b.MaPhong     = a.MaPhong
      AND b.MaSuatChieu <> a.MaSuatChieu
      AND a.BatDau < b.KetThuc
      AND b.BatDau < a.KetThuc
    ORDER BY a.MaSuatChieu, b.BatDau;

    IF @a IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: ', @a, N' (', CONVERT(CHAR(10), @aBD, 103), N' ',
                          CONVERT(CHAR(5), @aBD, 108), N'–', CONVERT(CHAR(5), @aKT, 108),
                          N') chồng giờ với suất ', @b, N' (', CONVERT(CHAR(10), @bBD, 103), N' ',
                          CONVERT(CHAR(5), @bBD, 108), N'–', CONVERT(CHAR(5), @bKT, 108),
                          N') tại ', @cn, N'-', @p);
        ROLLBACK;
        THROW 52201, @msg, 1;
    END
END;
GO
