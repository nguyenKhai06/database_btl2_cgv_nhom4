-- trg_KhuyenMai_ThoiHan: RB7(b) khi đổi thời hạn khuyến mãi, câu 1.1 → 53101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_KhuyenMai_ThoiHan
ON dbo.KHUYEN_MAI
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(NgayBatDau) AND NOT UPDATE(NgayKetThuc) RETURN;

    DECLARE @km VARCHAR(10), @dh VARCHAR(10), @tt VARCHAR(14), @tg DATETIME2(0),
            @bd DATE, @kt DATE, @msg NVARCHAR(400);

    SELECT TOP (1) @km = i.MaKhuyenMai, @bd = i.NgayBatDau, @kt = i.NgayKetThuc,
                   @dh = dh.MaDonHang, @tt = dh.TrangThai, @tg = dh.ThoiGianDat
    FROM inserted AS i
    JOIN dbo.DON_HANG AS dh ON dh.MaKhuyenMai = i.MaKhuyenMai
    WHERE dh.TrangThai IN ('CHO_THANH_TOAN', 'DA_THANH_TOAN')
      AND CAST(dh.ThoiGianDat AS DATE) NOT BETWEEN i.NgayBatDau AND i.NgayKetThuc
    ORDER BY CASE WHEN dh.TrangThai = 'CHO_THANH_TOAN' THEN 0 ELSE 1 END, dh.MaDonHang;

    IF @km IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Khuyến mãi: thời hạn mới của ', @km, N' (', CONVERT(CHAR(10), @bd, 103), N' – ',
                          CONVERT(CHAR(10), @kt, 103), N') không còn chứa ngày đặt của đơn ', @dh,
                          N' (', @tt, N', đặt ngày ', CONVERT(CHAR(10), @tg, 103), N')');
        ROLLBACK;
        THROW 53101, @msg, 1;
    END
END;
GO
