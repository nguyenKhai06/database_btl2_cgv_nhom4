-- tests/test_fn_GoiYGheLienTiep.sql: kiểm hàm câu 2.4 fn_GoiYGheLienTiep (Người 4).
-- Chạy sau run_all.sql (cần lược đồ 25 bảng, trigger của Người 1, 02_helpers, 07_functions).
--   sqlcmd -S localhost -E -C -f 65001 -b -i tests\test_fn_GoiYGheLienTiep.sql
-- Mỗi dòng in ra phải bắt đầu bằng PASS. Có ca FAIL thì script THROW sau khi rollback, nên
-- sqlcmd -b trả mã lỗi. Dữ liệu thử nằm trong BEGIN TRAN … ROLLBACK, chạy xong không để lại gì.
-- Test KHÔNG gọi sp_XuLyDonQuaHan, để giữ lại một đơn chờ đã quá T phút mà chưa được dọn
-- (RB8d: ghế của đơn đó phải được coi là trống).
--
-- Không dùng thủ tục tạm (#…): thủ tục tạm nằm trong tempdb, chuỗi trong đó mang collation của
-- tempdb và báo lỗi 457 khi trộn với Vietnamese_CI_AS. Mọi thứ chạy trong MỘT batch của CSDL này;
-- kết quả từng ca ghi vào biến bảng @KQ (biến bảng không bị ROLLBACK xóa) rồi in sau khi rollback.
--
-- Sơ đồ phòng thử TP41 (toàn ghế thường) và trạng thái ghế của suất TSG41:
--   Hàng A:  A01 trống   A02 ĐÃ BÁN   A03 trống   A04 trống
--   Hàng B:  B01 trống   B02 trống    B03 ĐANG GIỮ B04 trống
--   Hàng C:  C01 chờ quá hạn (= trống) C02 trống  C03 trống  C04 ĐÃ BÁN
--   Hàng D:  D01 trống   D02 trống    (không có D03)  D04 trống  D05 trống
--   Ghế A01 đã bán cho suất KHÁC (TSG42) cùng phòng: với TSG41 vẫn trống.
-- Kết quả mong đợi:
--   1 ghế → A01-A01 (vé A01 của suất khác không làm bận ghế)
--   2 ghế → A03-A04 (A02 đã bán ngắt dãy A01)
--   3 ghế → C01-C03 (A03-A04 không được nối sang B01; B01-B02 bị B03 đang giữ ngắt;
--                    C01 của đơn chờ quá hạn tính là trống)
--   4 ghế → NULL    (D01-D02 và D04-D05 không liền nhau vì thiếu D03)
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @KQ TABLE (STT INT IDENTITY(1, 1), Ca NVARCHAR(200), ThucTe NVARCHAR(50), MongDoi NVARCHAR(50));
DECLARE @LoiChay NVARCHAR(2048) = NULL;

DECLARE @HomNay  DATE         = CAST(SYSDATETIME() AS DATE);
DECLARE @NgayMai DATE         = DATEADD(DAY, 1, @HomNay);
DECLARE @DaChieu DATETIME2(0) = DATEADD(MINUTE, -30, SYSDATETIME());   -- suất bắt đầu 30 phút trước
DECLARE @T       INT          = dbo.fn_ThoiHanGiuCho();

-- Mỗi dòng là một đơn một vé. PhutTruoc: đơn đặt cách đây bao nhiêu phút.
-- ThanhToan = 1: trả tiền ngay (còn trong T phút).
DECLARE @Ve TABLE (MaDon VARCHAR(10) PRIMARY KEY, MaSuat VARCHAR(10), SoGhe VARCHAR(4), PhutTruoc INT, ThanhToan BIT);
INSERT @Ve (MaDon, MaSuat, SoGhe, PhutTruoc, ThanhToan) VALUES
('TD4111', 'TSG41', 'A02', 0,      1),   -- đã bán
('TD4112', 'TSG41', 'B03', 2,      0),   -- đang giữ: đặt 2 phút trước, còn trong T phút
('TD4113', 'TSG41', 'C01', @T + 5, 0),   -- đơn chờ đã quá T phút, chưa được dọn
('TD4114', 'TSG41', 'C04', 0,      1),   -- đã bán
('TD4115', 'TSG42', 'A01', 0,      1);   -- đã bán nhưng cho suất KHÁC

BEGIN TRY
    BEGIN TRAN;

    /* ---------- Dựng dữ liệu thử ---------- */
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN41', N'Rạp thử gợi ý ghế', N'Địa chỉ thử gợi ý ghế');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN41', 'TP41', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    SELECT 'TCN41', 'TP41', g.SoGhe, 'THUONG'
    FROM (VALUES ('A01'), ('A02'), ('A03'), ('A04'), ('B01'), ('B02'), ('B03'), ('B04'),
                 ('C01'), ('C02'), ('C03'), ('C04'), ('D01'), ('D02'), ('D04'), ('D05')) AS g(SoGhe);
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH41', N'Phim thử gợi ý ghế', 100, DATEADD(DAY, -30, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH41', '2D');

    -- TSG41: suất chính (ngày mai 10:00); TSG42: suất khác cùng phòng (ngày mai 15:00);
    -- TSG43: suất đã bắt đầu 30 phút trước (đang chiếu)
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSG41', @NgayMai, '10:00', '2D', 'N', 'TPH41', 'TCN41', 'TP41'),
           ('TSG42', @NgayMai, '15:00', '2D', 'N', 'TPH41', 'TCN41', 'TP41'),
           ('TSG43', CAST(@DaChieu AS DATE), CAST(@DaChieu AS TIME(0)), '2D', 'N', 'TPH41', 'TCN41', 'TP41');

    -- Giá vé thường 2D cho ngày mai (dùng giá có sẵn nếu CSDL đã có dữ liệu mẫu)
    DECLARE @LoaiNgay VARCHAR(11) = dbo.fn_LoaiNgay(@NgayMai);
    IF NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay
                     AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D')
        INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
        VALUES ('TBG41', 75000, 'THUONG', @LoaiNgay, 'NGUOI_LON', '2D');

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH411', 'x', N'Khách thử gợi ý ghế', '0999404011', 'n4ghe11@test.vn');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH411');

    -- Đơn (CHO_THANH_TOAN) → mỗi đơn 1 vé → đơn ThanhToan = 1 trả tiền ngay
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    SELECT MaDon, 'TKH411', DATEADD(MINUTE, -PhutTruoc, SYSDATETIME()) FROM @Ve;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TV' + SUBSTRING(x.MaDon, 3, 8), bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong,
           x.SoGhe, x.MaDon, bg.MaBangGia
    FROM @Ve AS x
    JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = x.MaSuat
    JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                             AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';
    UPDATE dh SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO'
    FROM dbo.DON_HANG AS dh JOIN @Ve AS x ON x.MaDon = dh.MaDonHang
    WHERE x.ThanhToan = 1;

    -- A0. Dữ liệu thử đúng như sơ đồ: TSG41 có 4 vé, hai đơn chờ chưa bị dọn
    DECLARE @tt2 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TD4112'),
            @tt3 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TD4113'),
            @SoVe INT        = (SELECT COUNT(*) FROM dbo.VE WHERE MaSuatChieu = 'TSG41');
    INSERT @KQ VALUES (N'A0 dữ liệu thử (số vé TSG41 | trạng thái hai đơn chờ)',
                       CONCAT(@SoVe, N' | ', @tt2, N' | ', @tt3), N'4 | CHO_THANH_TOAN | CHO_THANH_TOAN');

    /* ---------- A. Câu hợp lệ ---------- */
    INSERT @KQ VALUES
    (N'A1 cần 1 ghế, vé A01 thuộc suất khác',                             dbo.fn_GoiYGheLienTiep('TSG41', 1),  N'A01-A01'),
    (N'A2 cần 2 ghế, A02 đã bán ngắt dãy',                                dbo.fn_GoiYGheLienTiep('TSG41', 2),  N'A03-A04'),
    (N'A3 cần 3 ghế: không nối hàng A sang B, B03 đang giữ, C01 chờ quá hạn là trống',
                                                                          dbo.fn_GoiYGheLienTiep('TSG41', 3),  N'C01-C03'),
    (N'A4 cần 4 ghế, thiếu D03 nên D01-D02 và D04-D05 không liền nhau',   dbo.fn_GoiYGheLienTiep('TSG41', 4),  NULL),
    (N'A5 cần 10 ghế (biên trên), mỗi hàng chỉ có 4 ghế',                 dbo.fn_GoiYGheLienTiep('TSG41', 10), NULL);

    -- A6. Khách bỏ chọn ghế B03 (xóa vé của đơn đang chờ) thì B03 trống lại
    DELETE FROM dbo.VE WHERE MaDonHang = 'TD4112';
    INSERT @KQ VALUES
    (N'A6 bỏ vé đang giữ B03 thì dãy 3 ghế đầu tiên là B01-B03',          dbo.fn_GoiYGheLienTiep('TSG41', 3),  N'B01-B03');

    /* ---------- B. Câu phải báo lỗi (hàm trả chuỗi "Lỗi: …", không THROW) ---------- */
    INSERT @KQ VALUES
    (N'B1 mã suất rỗng',                    dbo.fn_GoiYGheLienTiep(NULL, 2),     N'Lỗi: suất chiếu không tồn tại'),
    (N'B2 mã suất không tồn tại',           dbo.fn_GoiYGheLienTiep('TSG499', 2), N'Lỗi: suất chiếu không tồn tại'),
    (N'B3 suất đã bắt đầu 30 phút trước',   dbo.fn_GoiYGheLienTiep('TSG43', 2),  N'Lỗi: suất chiếu đã bắt đầu'),
    (N'B4 số ghế 0',                        dbo.fn_GoiYGheLienTiep('TSG41', 0),  N'Lỗi: số ghế phải từ 1 đến 10'),
    (N'B5 số ghế 11',                       dbo.fn_GoiYGheLienTiep('TSG41', 11), N'Lỗi: số ghế phải từ 1 đến 10'),
    (N'B6 số ghế rỗng',                     dbo.fn_GoiYGheLienTiep('TSG41', NULL), N'Lỗi: số ghế phải từ 1 đến 10');

    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SET @LoiChay = CONCAT(N'(', ERROR_NUMBER(), N') ', ERROR_MESSAGE());
END CATCH;

/* ---------- C. Không để lại dữ liệu ---------- */
DECLARE @ConDuLieu INT =
    CASE WHEN EXISTS (SELECT 1 FROM dbo.CHI_NHANH WHERE MaChiNhanh = 'TCN41')
           OR EXISTS (SELECT 1 FROM dbo.NGUOI_DUNG WHERE MaNguoiDung = 'TKH411')
           OR EXISTS (SELECT 1 FROM dbo.DON_HANG WHERE MaDonHang LIKE 'TD411[1-5]')
         THEN 1 ELSE 0 END;
INSERT @KQ VALUES (N'C1 dữ liệu thử còn lại sau rollback (1 = còn)', CAST(@ConDuLieu AS NVARCHAR(50)), N'0');

/* ---------- In kết quả; có ca FAIL thì THROW để sqlcmd -b dừng với mã lỗi ---------- */
PRINT N'--- test_fn_GoiYGheLienTiep ---';
DECLARE @i INT = 1, @n INT = (SELECT COUNT(*) FROM @KQ), @Dat INT, @Dong NVARCHAR(400), @SoFail INT = 0;
WHILE @i <= @n
BEGIN
    SELECT @Dat  = CASE WHEN ThucTe = MongDoi OR (ThucTe IS NULL AND MongDoi IS NULL) THEN 1 ELSE 0 END,
           @Dong = CONCAT(Ca, N': ', ISNULL(ThucTe, N'NULL'), N' (mong đợi ', ISNULL(MongDoi, N'NULL'), N')')
    FROM @KQ WHERE STT = @i;
    PRINT CASE WHEN @Dat = 1 THEN N'PASS ' ELSE N'FAIL ' END + @Dong;
    SET @SoFail += 1 - @Dat;
    SET @i += 1;
END
IF @LoiChay IS NOT NULL
BEGIN
    PRINT N'FAIL dừng giữa chừng khi dựng dữ liệu hoặc gọi hàm: ' + @LoiChay;
    SET @SoFail += 1;
END
PRINT CONCAT(N'Tổng: ', @n - (@SoFail - IIF(@LoiChay IS NULL, 0, 1)), N'/', @n, N' ca PASS');
IF @SoFail > 0
    THROW 50000, N'test_fn_GoiYGheLienTiep: có ca FAIL', 1;
GO
