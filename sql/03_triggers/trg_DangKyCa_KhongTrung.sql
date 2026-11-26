-- 03_triggers/trg_DangKyCa_KhongTrung.sql  (Người 3)
-- Câu 1.1: RB13 - một nhân viên không đăng ký hai ca trực giao nhau về thời gian trong cùng ngày.
-- Quy ước: Hợp đồng chung mục 4d (trigger #24), 5 (mã 53301), 6b.
--
-- Hai ca a, b cùng ngày giao nhau khi a.GioBatDau < b.GioKetThuc VÀ b.GioBatDau < a.GioKetThuc.
-- Ca kề nhau (ca trước hết 14:00, ca sau bắt đầu 14:00) KHÔNG tính là giao.
-- (CHECK GioBatDau < GioKetThuc ở 01_schema bảo đảm ca không qua nửa đêm, nên chỉ cần so trong một ngày.)
-- Bảng DANG_KY_CA lúc trigger chạy đã chứa cả dòng mới, nên một câu INSERT nhiều dòng tự đăng ký
-- hai ca giao nhau cho cùng một người cũng bị bắt.
--
-- Các DML có thể vi phạm: INSERT DANG_KY_CA; UPDATE DANG_KY_CA (MaCaTruc, MaNhanVien);
-- UPDATE CA_TRUC (NgayTruc, GioBatDau, GioKetThuc) do trg_CaTruc_KhongTrung kiểm.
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
    JOIN dbo.DANG_KY_CA AS k ON k.MaNhanVien = i.MaNhanVien AND k.MaCaTruc <> i.MaCaTruc   -- ca khác của cùng người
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
