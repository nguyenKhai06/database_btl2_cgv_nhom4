-- 03_triggers/trg_DonHang_KhuyenMaiConHan.sql  (Người 3)
-- Câu 1.1: RB7(b) - khuyến mãi gắn vào đơn phải còn hạn vào ngày đặt đơn.
-- Quy ước: Hợp đồng chung mục 4d (trigger #21), 5 (mã 53101), 6b.
-- (RB7(a) khách phải sở hữu khuyến mãi: khóa ngoại ghép FK_DonHang_NhanKhuyenMai.
--  RB7(c) mỗi khuyến mãi dùng một lần: chỉ mục lọc UX_DonHang_KhuyenMai. Cả hai đã khai báo ở 01_schema.)
--
-- Điều kiện: NgayBatDau ≤ ngày của ThoiGianDat ≤ NgayKetThuc của khuyến mãi.
-- Chỉ xét đơn mới, hoặc đơn vừa đổi MaKhuyenMai hay ThoiGianDat; đơn cũ không đổi gì thì bỏ qua,
-- để việc sửa cột khác (TrangThai, TongTien) không bị chặn chỉ vì khuyến mãi nay đã hết hạn.
--
-- Các DML có thể vi phạm: INSERT DON_HANG có MaKhuyenMai; UPDATE DON_HANG.MaKhuyenMai;
-- UPDATE DON_HANG.ThoiGianDat (trg_DonHang_TrangThai đã khóa cột này, kiểm thêm cho chắc);
-- UPDATE KHUYEN_MAI.NgayBatDau/NgayKetThuc (do trg_KhuyenMai_ThoiHan kiểm).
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
    -- UPDATE không đụng MaKhuyenMai lẫn ThoiGianDat (ví dụ trigger TongTien ghi TongTien) thì thôi
    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(MaKhuyenMai) AND NOT UPDATE(ThoiGianDat) RETURN;

    DECLARE @dh VARCHAR(10), @km VARCHAR(10), @tg DATETIME2(0), @bd DATE, @kt DATE, @msg NVARCHAR(400);

    SELECT TOP (1) @dh = i.MaDonHang, @km = i.MaKhuyenMai, @tg = i.ThoiGianDat,
                   @bd = km.NgayBatDau, @kt = km.NgayKetThuc
    FROM inserted AS i
    LEFT JOIN deleted     AS d  ON d.MaDonHang = i.MaDonHang
    JOIN dbo.KHUYEN_MAI   AS km ON km.MaKhuyenMai = i.MaKhuyenMai      -- đơn không có khuyến mãi tự bị loại
    WHERE (d.MaDonHang IS NULL                                          -- đơn mới
           OR d.MaKhuyenMai IS NULL OR d.MaKhuyenMai <> i.MaKhuyenMai   -- vừa gắn hoặc đổi khuyến mãi
           OR d.ThoiGianDat <> i.ThoiGianDat)                           -- vừa đổi giờ đặt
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
