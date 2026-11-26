-- 03_triggers/trg_KhuyenMai_ThoiHan.sql  (Người 3)
-- Câu 1.1: RB7(b) phía bảng KHUYEN_MAI - đổi thời hạn khuyến mãi không được làm một đơn đang dùng
-- khuyến mãi đó rơi ra ngoài thời hạn.
-- Quy ước: Hợp đồng chung mục 4d (trigger #22), 5 (mã 53101), 6b.
--
-- Đơn "đang dùng" khuyến mãi: đơn CHO_THANH_TOAN (đang giữ) và DA_THANH_TOAN (đã dùng). Đơn HET_HAN
-- đã trả khuyến mãi lại cho khách (giống chỉ mục UX_DonHang_KhuyenMai bỏ qua đơn HET_HAN) nên không xét.
-- Xét cả đơn đã thanh toán vì RB7(b) là điều kiện lúc đặt: rút ngắn thời hạn về sau mà làm một hóa đơn
-- cũ "dùng khuyến mãi khi chưa có hiệu lực" thì dữ liệu lịch sử thành sai.
--
-- DML kích hoạt: UPDATE KHUYEN_MAI.NgayBatDau, NgayKetThuc.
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
    ORDER BY CASE WHEN dh.TrangThai = 'CHO_THANH_TOAN' THEN 0 ELSE 1 END, dh.MaDonHang;   -- báo đơn chờ trước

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
