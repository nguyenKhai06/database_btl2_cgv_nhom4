-- 03_triggers/trg_CaTruc_KhongTrung.sql  (Người 3)
-- Câu 1.1: RB13 phía bảng CA_TRUC - sửa ngày hoặc giờ của một ca không được làm nhân viên đã đăng ký
-- ca đó bị trùng với ca khác của chính họ.
-- Quy ước: Hợp đồng chung mục 4d (trigger #25), 5 (mã 53301), 6b.
--
-- Cùng điều kiện giao nhau như trg_DangKyCa_KhongTrung. Bảng CA_TRUC lúc trigger chạy đã mang giờ mới
-- của mọi ca bị sửa trong câu lệnh, nên sửa nhiều ca một lúc cũng được kiểm đúng.
--
-- DML kích hoạt: UPDATE CA_TRUC (NgayTruc, GioBatDau, GioKetThuc). INSERT CA_TRUC không cần kiểm vì ca mới
-- chưa có ai đăng ký.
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
    FROM inserted AS a                                                     -- ca vừa sửa (giờ mới)
    JOIN dbo.DANG_KY_CA AS k1 ON k1.MaCaTruc = a.MaCaTruc                  -- người đã đăng ký ca đó
    JOIN dbo.DANG_KY_CA AS k2 ON k2.MaNhanVien = k1.MaNhanVien AND k2.MaCaTruc <> a.MaCaTruc
    JOIN dbo.CA_TRUC    AS b  ON b.MaCaTruc = k2.MaCaTruc                  -- ca khác của người đó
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
