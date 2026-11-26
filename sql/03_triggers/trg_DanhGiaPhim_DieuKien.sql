-- 03_triggers/trg_DanhGiaPhim_DieuKien.sql  (Người 3)
-- Câu 1.1: RB11 - khách chỉ được đánh giá phim đã mua vé, và chỉ từ ngày chiếu của suất đã mua.
-- Quy ước: Hợp đồng chung mục 4d (trigger #23), 5 (mã 53201), 6b.
--
-- "Đã mua vé": có vé thuộc một đơn DA_THANH_TOAN của chính khách đó, vé thuộc một suất của phim đó.
-- Điều kiện ngày: NgayDanhGia ≥ ngày chiếu của ÍT NHẤT MỘT suất đã mua (khách xem nhiều suất thì
-- chỉ cần đã qua suất sớm nhất).
-- Hai lỗi cùng mã 53201 nhưng thông báo khác nhau để người dùng biết vì sao.
--
-- Các DML có thể vi phạm: INSERT DANH_GIA_PHIM; UPDATE DANH_GIA_PHIM (MaKhachHang, MaPhim, NgayDanhGia).
-- Sửa SoSao, NoiDungNhanXet không ảnh hưởng nên trigger bỏ qua.
-- Giới hạn đã biết: chiều ngược lại (xóa vé đã thanh toán làm một đánh giá cũ mất căn cứ) không chặn ở
-- đây; vé của đơn đã thanh toán là dữ liệu đã chốt, hệ thống không hỗ trợ hủy vé (giả định BTL1).
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DanhGiaPhim_DieuKien
ON dbo.DANH_GIA_PHIM
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE(MaKhachHang) OR UPDATE(MaPhim) OR UPDATE(NgayDanhGia)) RETURN;

    DECLARE @kh VARCHAR(10), @ph VARCHAR(10), @ngay DATE, @chieu DATE, @msg NVARCHAR(400);

    -- Ngày chiếu sớm nhất trong các suất khách đã mua vé (đơn đã thanh toán), theo từng đánh giá
    DECLARE @DaMua TABLE (MaKhachHang VARCHAR(10), MaPhim VARCHAR(10), NgayChieuSomNhat DATE,
                          PRIMARY KEY (MaKhachHang, MaPhim));
    INSERT @DaMua (MaKhachHang, MaPhim, NgayChieuSomNhat)
    SELECT i.MaKhachHang, i.MaPhim, MIN(sc.NgayChieu)
    FROM inserted AS i
    JOIN dbo.DON_HANG   AS dh ON dh.MaKhachHang = i.MaKhachHang AND dh.TrangThai = 'DA_THANH_TOAN'
    JOIN dbo.VE         AS v  ON v.MaDonHang = dh.MaDonHang
    JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = v.MaSuatChieu AND sc.MaPhim = i.MaPhim
    GROUP BY i.MaKhachHang, i.MaPhim;

    /* (1) Chưa mua vé phim này */
    SELECT TOP (1) @kh = i.MaKhachHang, @ph = i.MaPhim
    FROM inserted AS i
    WHERE NOT EXISTS (SELECT 1 FROM @DaMua AS m WHERE m.MaKhachHang = i.MaKhachHang AND m.MaPhim = i.MaPhim);

    IF @kh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đánh giá phim: khách ', @kh, N' chưa có vé đã thanh toán của phim ', @ph,
                          N' nên chưa được đánh giá');
        ROLLBACK;
        THROW 53201, @msg, 1;
    END

    /* (2) Đánh giá trước ngày chiếu */
    SELECT TOP (1) @kh = i.MaKhachHang, @ph = i.MaPhim, @ngay = i.NgayDanhGia, @chieu = m.NgayChieuSomNhat
    FROM inserted AS i
    JOIN @DaMua AS m ON m.MaKhachHang = i.MaKhachHang AND m.MaPhim = i.MaPhim
    WHERE i.NgayDanhGia < m.NgayChieuSomNhat;

    IF @kh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đánh giá phim: khách ', @kh, N' đánh giá phim ', @ph, N' ngày ',
                          CONVERT(CHAR(10), @ngay, 103), N', trước ngày chiếu của suất đã mua (',
                          CONVERT(CHAR(10), @chieu, 103), N')');
        ROLLBACK;
        THROW 53201, @msg, 1;
    END
END;
GO
