-- trg_DonHang_KhuyenMaiConHan: RB7(b) khi gắn khuyến mãi vào đơn, câu 1.1 → 53101
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DonHang_KhuyenMaiConHan
ON dbo.DON_HANG
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(MaKhuyenMai) AND NOT UPDATE(ThoiGianDat) RETURN;

    DECLARE @dh VARCHAR(10), @km VARCHAR(10), @tg DATETIME2(0), @bd DATE, @kt DATE, @msg NVARCHAR(400);

    SELECT TOP (1) @dh = i.MaDonHang, @km = i.MaKhuyenMai, @tg = i.ThoiGianDat,
                   @bd = km.NgayBatDau, @kt = km.NgayKetThuc
    FROM inserted AS i
    LEFT JOIN deleted     AS d  ON d.MaDonHang = i.MaDonHang
    JOIN dbo.KHUYEN_MAI   AS km ON km.MaKhuyenMai = i.MaKhuyenMai
    WHERE (d.MaDonHang IS NULL
           OR d.MaKhuyenMai IS NULL OR d.MaKhuyenMai <> i.MaKhuyenMai
           OR d.ThoiGianDat <> i.ThoiGianDat)
      AND CAST(i.ThoiGianDat AS DATE) NOT BETWEEN km.NgayBatDau AND km.NgayKetThuc;

    IF @dh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: khuyến mãi ', @km, N' chỉ dùng từ ', CONVERT(CHAR(10), @bd, 103),
                          N' đến ', CONVERT(CHAR(10), @kt, 103), N', đơn ', @dh, N' đặt ngày ',
                          CONVERT(CHAR(10), @tg, 103));
        ROLLBACK;
        THROW 53101, @msg, 1;
    END
END;
GO
