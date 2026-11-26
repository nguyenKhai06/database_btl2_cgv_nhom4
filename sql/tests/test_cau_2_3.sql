-- tests/test_cau_2_3.sql  (Người 3)
-- Kiểm tra sp_TraCuuSuatChieu và sp_ThongKeDoanhThuPhim.
-- Tự chèn dữ liệu riêng (mã *9xx, không trùng dữ liệu mẫu), chạy xong ROLLBACK, không để lại gì.
-- Chạy được sau khi 01_schema.sql có bảng thật; chạy được cả khi đã có hoặc chưa có 08_seed.sql.
-- Đơn đã thanh toán trong quá khứ được nạp bằng cờ NAP_LICH_SU giống 08_seed.sql (Hợp đồng mục 7).
USE CGV_Nhom4;
GO
-- sqlcmd bản ODBC mặc định tắt QUOTED_IDENTIFIER; DON_HANG có chỉ mục UNIQUE lọc nên phải bật
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
SET NOCOUNT ON;
BEGIN TRAN;

DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
DECLARE @NgayA  DATE = DATEADD(DAY, -14, @HomNay);   -- suất đã chiếu, có 2 vé đã bán
DECLARE @NgayB  DATE = DATEADD(DAY, -13, @HomNay);   -- suất đã chiếu, có 1 vé đã bán
DECLARE @NgayC  DATE = DATEADD(DAY,   3, @HomNay);   -- suất sắp chiếu, 1 vé đang giữ chỗ

-- Chi nhánh, phòng 2D, 3 ghế thường
INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi)
VALUES ('CN99', N'(Test 2.3) Rạp thử', N'(Test 2.3) 1 Đường Thử, TP.HCM');
INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('CN99', 'P01', '2D');
INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
VALUES ('CN99', 'P01', 'A01', 'THUONG'), ('CN99', 'P01', 'A02', 'THUONG'), ('CN99', 'P01', 'A03', 'THUONG');

-- Hai phim, cùng có định dạng 2D
INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
VALUES ('PH901', N'(Test 2.3) Phim Một', 120, DATEADD(DAY, -30, @HomNay), N'Tiếng Việt', 'P'),
       ('PH902', N'(Test 2.3) Phim Hai',  95, DATEADD(DAY, -30, @HomNay), N'Tiếng Anh',  'T13');
INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('PH901', '2D'), ('PH902', '2D');

-- Ba suất cùng phòng, khác ngày
INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
VALUES ('SC9901', @NgayA, '19:00', '2D', 'N', 'PH901', 'CN99', 'P01'),
       ('SC9902', @NgayB, '19:00', '2D', 'Y', 'PH902', 'CN99', 'P01'),
       ('SC9903', @NgayC, '20:00', '2D', 'N', 'PH901', 'CN99', 'P01');

-- Khách hàng
INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
VALUES ('ND901', 'x', N'(Test 2.3) Khách', '0999999901', 'test901@example.com');
INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('ND901');

-- Bảng giá ghế thường, 2D, người lớn, theo loại ngày của từng suất:
-- dùng dòng có sẵn trong dữ liệu mẫu nếu có, nếu chưa có thì tạo BG9xx.
DECLARE @bgA VARCHAR(10), @bgB VARCHAR(10), @bgC VARCHAR(10), @giaA INT, @giaB INT, @giaC INT;
INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
SELECT x.Ma, 75000 + CASE WHEN x.LoaiNgay = 'CUOI_TUAN' THEN 10000 ELSE 0 END,
       'THUONG', x.LoaiNgay, 'NGUOI_LON', '2D'
FROM (VALUES ('BG991', 'NGAY_THUONG'), ('BG992', 'CUOI_TUAN')) x (Ma, LoaiNgay)
WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b
                  WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = x.LoaiNgay
                    AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
SELECT @bgA = MaBangGia, @giaA = GiaNiemYet FROM dbo.BANG_GIA
WHERE LoaiGhe = 'THUONG' AND LoaiNgay = dbo.fn_LoaiNgay(@NgayA) AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';
SELECT @bgB = MaBangGia, @giaB = GiaNiemYet FROM dbo.BANG_GIA
WHERE LoaiGhe = 'THUONG' AND LoaiNgay = dbo.fn_LoaiNgay(@NgayB) AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';
SELECT @bgC = MaBangGia, @giaC = GiaNiemYet FROM dbo.BANG_GIA
WHERE LoaiGhe = 'THUONG' AND LoaiNgay = dbo.fn_LoaiNgay(@NgayC) AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

-- Đơn DH9901 (2 vé suất SC9901) và DH9902 (1 vé suất SC9902): đặt trước giờ chiếu, rồi thanh toán
INSERT dbo.DON_HANG (MaDonHang, ThoiGianDat, MaKhachHang)
VALUES ('DH9901', DATEADD(HOUR, 18, CAST(@NgayA AS DATETIME2(0))), 'ND901'),
       ('DH9902', DATEADD(HOUR, 18, CAST(@NgayB AS DATETIME2(0))), 'ND901');
INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
VALUES ('VE99901', @giaA, 'SC9901', 'CN99', 'P01', 'A01', 'DH9901', @bgA),
       ('VE99902', @giaA, 'SC9901', 'CN99', 'P01', 'A02', 'DH9901', @bgA),
       ('VE99903', @giaB, 'SC9902', 'CN99', 'P01', 'A01', 'DH9902', @bgB);
EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO'
WHERE MaDonHang IN ('DH9901', 'DH9902');
EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;

-- Đơn DH9903 đang chờ thanh toán (đặt lúc này), giữ ghế A03 của suất SC9903
INSERT dbo.DON_HANG (MaDonHang, MaKhachHang) VALUES ('DH9903', 'ND901');
INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
VALUES ('VE99904', @giaC, 'SC9903', 'CN99', 'P01', 'A03', 'DH9903', @bgC);

DECLARE @Tu DATE = DATEADD(DAY, -20, @HomNay), @Den DATE = DATEADD(DAY, 7, @HomNay);

PRINT N'--- 2.3a (1) chi nhánh CN99: mong đợi 3 dòng SC9901, SC9902, SC9903; SoVeDaBan = 2, 1, 0';
PRINT N'           (vé giữ chỗ của đơn chờ không tính); GioKetThuc SC9901 = 21:00, SC9902 = 20:35';
EXEC dbo.sp_TraCuuSuatChieu @MaChiNhanh = 'CN99', @TuNgay = @Tu, @DenNgay = @Den;

PRINT N'--- 2.3a (2) lọc thêm phim PH901: mong đợi 2 dòng SC9901, SC9903';
EXEC dbo.sp_TraCuuSuatChieu @MaPhim = 'PH901', @MaChiNhanh = 'CN99', @TuNgay = @Tu, @DenNgay = @Den;

PRINT N'--- 2.3a (3) lọc định dạng IMAX ở CN99: mong đợi 0 dòng';
EXEC dbo.sp_TraCuuSuatChieu @MaChiNhanh = 'CN99', @DinhDang = 'IMAX', @TuNgay = @Tu, @DenNgay = @Den;

PRINT N'--- 2.3a (4) khoảng ngày đảo ngược (TuNgay > DenNgay): mong đợi 0 dòng, ứng dụng phải chặn trước';
EXEC dbo.sp_TraCuuSuatChieu @MaChiNhanh = 'CN99', @TuNgay = @Den, @DenNgay = @Tu;

PRINT N'--- 2.3b (1) CN99, ngưỡng 1 vé: mong đợi PH901 (1 suất, 2 vé) rồi PH902 (1 suất, 1 vé), xếp theo doanh thu giảm dần';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = @Tu, @DenNgay = @Den, @MaChiNhanh = 'CN99', @SoVeToiThieu = 1;
SELECT N'Doanh thu mong đợi' AS GhiChu, 2 * @giaA AS PH901, @giaB AS PH902;

PRINT N'--- 2.3b (2) CN99, ngưỡng 2 vé (HAVING): mong đợi chỉ còn PH901';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = @Tu, @DenNgay = @Den, @MaChiNhanh = 'CN99', @SoVeToiThieu = 2;

PRINT N'--- 2.3b (3) CN99, khoảng ngày chỉ chứa suất sắp chiếu (đơn chưa thanh toán): mong đợi 0 dòng';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = @HomNay, @DenNgay = @Den, @MaChiNhanh = 'CN99', @SoVeToiThieu = 0;

IF @@TRANCOUNT > 0 ROLLBACK;
GO
