-- tests/test_fn_HangThanhVien.sql: kiểm hàm câu 2.4 fn_HangThanhVien (Người 4).
-- Chạy sau run_all.sql (cần lược đồ 25 bảng, trigger của Người 1, 02_helpers, 07_functions).
--   sqlcmd -S localhost -E -C -f 65001 -b -i tests\test_fn_HangThanhVien.sql
-- Mỗi dòng in ra phải bắt đầu bằng PASS. Có ca FAIL thì script THROW sau khi rollback, nên
-- sqlcmd -b trả mã lỗi. Dữ liệu thử nằm trong BEGIN TRAN … ROLLBACK, chạy xong không để lại gì.
--
-- Không dùng thủ tục tạm (#…): thủ tục tạm nằm trong tempdb, chuỗi trong đó mang collation của
-- tempdb và báo lỗi 457 khi trộn với Vietnamese_CI_AS. Mọi thứ chạy trong MỘT batch của CSDL này;
-- kết quả từng ca ghi vào biến bảng @KQ (biến bảng không bị ROLLBACK xóa) rồi in sau khi rollback.
--
-- Dữ liệu thử đi đúng đường nghiệp vụ: đơn mới CHO_THANH_TOAN → thêm vé → thêm combo để TongTien
-- đúng số tiền mong muốn → chuyển DA_THANH_TOAN (bật cờ NAP_LICH_SU vì đơn nằm trong quá khứ,
-- giống 08_seed.sql) hoặc HET_HAN. TongTien do trigger câu 2.2.2 tự tính; ca A0 kiểm lại.
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @KQ TABLE (STT INT IDENTITY(1, 1), Ca NVARCHAR(200), ThucTe NVARCHAR(50), MongDoi NVARCHAR(50));
DECLARE @LoiChay NVARCHAR(2048) = NULL;

-- Mỗi dòng là một đơn thử. TrangThai là trạng thái cuối cùng cần có.
DECLARE @Don TABLE (
    MaDon VARCHAR(10) PRIMARY KEY, MaKH VARCHAR(10), ThoiGianDat DATETIME2(0),
    MaSuat VARCHAR(10), SoGhe VARCHAR(4), TongTien INT, TrangThai VARCHAR(14));

INSERT @Don (MaDon, MaKH, ThoiGianDat, MaSuat, SoGhe, TongTien, TrangThai) VALUES
-- TKH401: đúng ngưỡng VIP (3 đơn, 1.000.000 đ)
('TD4101', 'TKH401', '2025-03-01T10:00:00', 'TSC40', 'A01',  400000, 'DA_THANH_TOAN'),
('TD4102', 'TKH401', '2025-04-01T10:00:00', 'TSC40', 'A02',  300000, 'DA_THANH_TOAN'),
('TD4103', 'TKH401', '2025-05-01T10:00:00', 'TSC40', 'A03',  300000, 'DA_THANH_TOAN'),
-- TKH402: đủ tiền VIP nhưng chỉ 2 đơn (1.300.000 đ)
('TD4201', 'TKH402', '2025-03-01T10:00:00', 'TSC40', 'A04',  700000, 'DA_THANH_TOAN'),
('TD4202', 'TKH402', '2025-03-02T10:00:00', 'TSC40', 'A05',  600000, 'DA_THANH_TOAN'),
-- TKH403: đủ 3 đơn nhưng thiếu 1 đồng (999.999 đ)
('TD4301', 'TKH403', '2025-03-01T10:00:00', 'TSC40', 'A06',  400000, 'DA_THANH_TOAN'),
('TD4302', 'TKH403', '2025-03-02T10:00:00', 'TSC40', 'A07',  300000, 'DA_THANH_TOAN'),
('TD4303', 'TKH403', '2025-03-03T10:00:00', 'TSC40', 'A08',  299999, 'DA_THANH_TOAN'),
-- TKH404: đúng ngưỡng VVIP (8 đơn × 500.000 = 4.000.000 đ), có hai đơn ở hai mép năm 2025.
--   Bỏ sót đơn 00:00:00 01/01 hoặc 23:59:59 31/12 thì còn 7 đơn → VIP.
('TD4401', 'TKH404', '2025-01-01T00:00:00', 'TSC40', 'A09',  500000, 'DA_THANH_TOAN'),
('TD4402', 'TKH404', '2025-02-01T10:00:00', 'TSC40', 'A10',  500000, 'DA_THANH_TOAN'),
('TD4403', 'TKH404', '2025-03-01T10:00:00', 'TSC40', 'B01',  500000, 'DA_THANH_TOAN'),
('TD4404', 'TKH404', '2025-04-01T10:00:00', 'TSC40', 'B02',  500000, 'DA_THANH_TOAN'),
('TD4405', 'TKH404', '2025-05-01T10:00:00', 'TSC40', 'B03',  500000, 'DA_THANH_TOAN'),
('TD4406', 'TKH404', '2025-05-15T10:00:00', 'TSC40', 'B04',  500000, 'DA_THANH_TOAN'),
('TD4407', 'TKH404', '2025-06-01T10:00:00', 'TSC40', 'B05',  500000, 'DA_THANH_TOAN'),
('TD4408', 'TKH404', '2025-12-31T23:59:59', 'TSC41', 'A01',  500000, 'DA_THANH_TOAN'),
-- TKH405: đủ tiền VVIP (4.000.000 đ) nhưng chỉ 7 đơn → VIP
('TD4501', 'TKH405', '2025-03-01T10:00:00', 'TSC40', 'B06',  600000, 'DA_THANH_TOAN'),
('TD4502', 'TKH405', '2025-03-02T10:00:00', 'TSC40', 'B07',  600000, 'DA_THANH_TOAN'),
('TD4503', 'TKH405', '2025-03-03T10:00:00', 'TSC40', 'B08',  600000, 'DA_THANH_TOAN'),
('TD4504', 'TKH405', '2025-03-04T10:00:00', 'TSC40', 'B09',  600000, 'DA_THANH_TOAN'),
('TD4505', 'TKH405', '2025-03-05T10:00:00', 'TSC40', 'B10',  600000, 'DA_THANH_TOAN'),
('TD4506', 'TKH405', '2025-03-06T10:00:00', 'TSC40', 'C01',  600000, 'DA_THANH_TOAN'),
('TD4507', 'TKH405', '2025-03-07T10:00:00', 'TSC40', 'C02',  400000, 'DA_THANH_TOAN'),
-- TKH406: đủ 8 đơn nhưng thiếu 1 đồng cho VVIP (3.999.999 đ) → VIP
('TD4601', 'TKH406', '2025-04-01T10:00:00', 'TSC40', 'C03',  500000, 'DA_THANH_TOAN'),
('TD4602', 'TKH406', '2025-04-02T10:00:00', 'TSC40', 'C04',  500000, 'DA_THANH_TOAN'),
('TD4603', 'TKH406', '2025-04-03T10:00:00', 'TSC40', 'C05',  500000, 'DA_THANH_TOAN'),
('TD4604', 'TKH406', '2025-04-04T10:00:00', 'TSC40', 'C06',  500000, 'DA_THANH_TOAN'),
('TD4605', 'TKH406', '2025-04-05T10:00:00', 'TSC40', 'C07',  500000, 'DA_THANH_TOAN'),
('TD4606', 'TKH406', '2025-04-06T10:00:00', 'TSC40', 'C08',  500000, 'DA_THANH_TOAN'),
('TD4607', 'TKH406', '2025-04-07T10:00:00', 'TSC40', 'C09',  500000, 'DA_THANH_TOAN'),
('TD4608', 'TKH406', '2025-04-08T10:00:00', 'TSC40', 'C10',  499999, 'DA_THANH_TOAN'),
-- TKH407: không có đơn nào
-- TKH408: lọc trạng thái. 2 đơn đã thanh toán (1.000.000 đ) → THUONG vì thiếu đơn.
--   Đếm nhầm đơn chờ HOẶC đơn hết hạn (TongTien vẫn còn số cũ) là đủ 3 đơn → VIP.
('TD4801', 'TKH408', '2025-06-01T10:00:00', 'TSC40', 'D01',  600000, 'DA_THANH_TOAN'),
('TD4802', 'TKH408', '2025-06-02T10:00:00', 'TSC40', 'D02',  400000, 'DA_THANH_TOAN'),
('TD4803', 'TKH408', '2025-06-03T10:00:00', 'TSC40', 'D03',  300000, 'CHO_THANH_TOAN'),
('TD4804', 'TKH408', '2025-06-04T10:00:00', 'TSC40', 'D04',  300000, 'HET_HAN'),
-- TKH409: lọc năm. Năm 2025 có 2 đơn (1.000.000 đ) → THUONG; đếm nhầm đơn 23:59:59 31/12/2024
--   HOẶC đơn 00:00:00 01/01/2026 là đủ 3 đơn → VIP. Năm 2026 có 3 đơn (gồm đơn 00:00:00 01/01) → VIP.
('TD4901', 'TKH409', '2024-12-31T23:59:59', 'TSC40', 'D05',  500000, 'DA_THANH_TOAN'),
('TD4902', 'TKH409', '2025-06-01T10:00:00', 'TSC40', 'D06',  500000, 'DA_THANH_TOAN'),
('TD4903', 'TKH409', '2025-06-02T10:00:00', 'TSC40', 'D07',  500000, 'DA_THANH_TOAN'),
('TD4904', 'TKH409', '2026-01-01T00:00:00', 'TSC41', 'A02',  500000, 'DA_THANH_TOAN'),
('TD4905', 'TKH409', '2026-02-01T10:00:00', 'TSC42', 'A01',  500000, 'DA_THANH_TOAN'),
('TD4906', 'TKH409', '2026-03-01T10:00:00', 'TSC42', 'A02',  500000, 'DA_THANH_TOAN');

BEGIN TRY
    BEGIN TRAN;

    /* ---------- Dựng dữ liệu thử ---------- */
    -- Rạp, phòng 40 ghế thường (A01–D10), phim 2D, ba suất (giữa 2025, đầu 2026, giữa 2026)
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN40', N'Rạp thử hạng TV', N'Địa chỉ thử hạng TV');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN40', 'TP40', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    SELECT 'TCN40', 'TP40', CONCAT(h.Hang, RIGHT(CONCAT('0', s.So), 2)), 'THUONG'
    FROM (VALUES ('A'), ('B'), ('C'), ('D')) AS h(Hang)
    CROSS JOIN (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10)) AS s(So);
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH40', N'Phim thử hạng TV', 120, '2024-12-01', N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH40', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC40', '2025-06-15', '20:00', '2D', 'N', 'TPH40', 'TCN40', 'TP40'),
           ('TSC41', '2026-01-10', '20:00', '2D', 'N', 'TPH40', 'TCN40', 'TP40'),
           ('TSC42', '2026-06-13', '20:00', '2D', 'N', 'TPH40', 'TCN40', 'TP40');

    -- Giá vé thường 2D cho loại ngày của các suất thử (dùng giá có sẵn nếu CSDL đã có dữ liệu mẫu)
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
    SELECT CONCAT('TBG4', ROW_NUMBER() OVER (ORDER BY x.LoaiNgay)), 75000, 'THUONG', x.LoaiNgay, 'NGUOI_LON', '2D'
    FROM (SELECT DISTINCT dbo.fn_LoaiNgay(NgayChieu) AS LoaiNgay
          FROM dbo.SUAT_CHIEU WHERE MaSuatChieu IN ('TSC40', 'TSC41', 'TSC42')) AS x
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA AS bg
                      WHERE bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = x.LoaiNgay
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D');

    -- Khách hàng thử TKH401–TKH409 và một người dùng KHÔNG phải khách hàng (TND499)
    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    SELECT k.Ma, 'x', CONCAT(N'Khách thử ', k.Ma), CONCAT('09994040', RIGHT(k.Ma, 2)), CONCAT('n4hang', RIGHT(k.Ma, 2), '@test.vn')
    FROM (VALUES ('TKH401'), ('TKH402'), ('TKH403'), ('TKH404'), ('TKH405'),
                 ('TKH406'), ('TKH407'), ('TKH408'), ('TKH409'), ('TND499')) AS k(Ma);
    INSERT dbo.KHACH_HANG (MaKhachHang)
    SELECT MaNguoiDung FROM dbo.NGUOI_DUNG WHERE MaNguoiDung LIKE 'TKH40[1-9]';

    -- Đơn (CHO_THANH_TOAN) → mỗi đơn 1 vé ghế thường
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    SELECT MaDon, MaKH, ThoiGianDat FROM @Don;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TV' + SUBSTRING(d.MaDon, 3, 8), bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong,
           d.SoGhe, d.MaDon, bg.MaBangGia
    FROM @Don AS d
    JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = d.MaSuat
    JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                             AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';

    IF EXISTS (SELECT 1 FROM @Don AS d JOIN dbo.VE AS v ON v.MaDonHang = d.MaDon WHERE d.TongTien < v.GiaVe)
        THROW 50000, N'Dữ liệu thử: TongTien mong muốn nhỏ hơn giá vé', 1;

    -- Combo bù để TongTien đúng số mong muốn (vé thêm trước combo, đúng thứ tự RB6 cần)
    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai)
    SELECT 'TC' + SUBSTRING(d.MaDon, 3, 8), N'Combo thử', d.TongTien - v.GiaVe, 'DON'
    FROM @Don AS d JOIN dbo.VE AS v ON v.MaDonHang = d.MaDon
    WHERE d.TongTien > v.GiaVe;
    INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho)
    SELECT 'TCN40', MaCombo, 10 FROM dbo.COMBO WHERE MaCombo LIKE 'TC4[0-9][0-9][0-9]';
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong)
    SELECT d.MaDon, 'TC' + SUBSTRING(d.MaDon, 3, 8), 1
    FROM @Don AS d JOIN dbo.VE AS v ON v.MaDonHang = d.MaDon
    WHERE d.TongTien > v.GiaVe;

    -- Chuyển trạng thái: thanh toán (nạp lịch sử) và hết hạn
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
    UPDATE dh SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO'
    FROM dbo.DON_HANG AS dh JOIN @Don AS d ON d.MaDon = dh.MaDonHang
    WHERE d.TrangThai = 'DA_THANH_TOAN';
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    UPDATE dh SET TrangThai = 'HET_HAN'
    FROM dbo.DON_HANG AS dh JOIN @Don AS d ON d.MaDon = dh.MaDonHang
    WHERE d.TrangThai = 'HET_HAN';

    -- A0. Dữ liệu thử đúng như mô tả: mọi đơn có đúng trạng thái và TongTien mong muốn
    DECLARE @SaiLech INT = (SELECT COUNT(*) FROM @Don AS d
                            LEFT JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = d.MaDon
                            WHERE dh.MaDonHang IS NULL OR dh.TrangThai <> d.TrangThai OR dh.TongTien <> d.TongTien);
    INSERT @KQ VALUES (N'A0 dữ liệu thử: số đơn sai trạng thái hoặc TongTien', CAST(@SaiLech AS NVARCHAR(50)), N'0');

    /* ---------- A. Câu hợp lệ ---------- */
    INSERT @KQ VALUES
    (N'A1 đúng ngưỡng VIP: 3 đơn, 1.000.000 đ',                         dbo.fn_HangThanhVien('TKH401', 2025), N'VIP'),
    (N'A2 đủ tiền VIP nhưng chỉ 2 đơn',                                  dbo.fn_HangThanhVien('TKH402', 2025), N'THUONG'),
    (N'A3 đủ 3 đơn nhưng 999.999 đ',                                     dbo.fn_HangThanhVien('TKH403', 2025), N'THUONG'),
    (N'A4 đúng ngưỡng VVIP: 8 đơn, 4.000.000 đ, gồm đơn 00:00:00 01/01 và 23:59:59 31/12',
                                                                         dbo.fn_HangThanhVien('TKH404', 2025), N'VVIP'),
    (N'A5 đủ tiền VVIP nhưng 7 đơn',                                     dbo.fn_HangThanhVien('TKH405', 2025), N'VIP'),
    (N'A6 đủ 8 đơn nhưng 3.999.999 đ',                                   dbo.fn_HangThanhVien('TKH406', 2025), N'VIP'),
    (N'A7 chỉ tính đơn đã thanh toán (bỏ đơn chờ, đơn hết hạn)',         dbo.fn_HangThanhVien('TKH408', 2025), N'THUONG'),
    (N'A8 không tính đơn 23:59:59 31/12/2024 và 00:00:00 01/01/2026',    dbo.fn_HangThanhVien('TKH409', 2025), N'THUONG'),
    (N'A9 năm 2026 tính đơn 00:00:00 01/01/2026',                        dbo.fn_HangThanhVien('TKH409', 2026), N'VIP'),
    (N'A10 khách chưa có đơn, năm hiện tại (biên trên hợp lệ)',          dbo.fn_HangThanhVien('TKH407', YEAR(SYSDATETIME())), N'THUONG'),
    (N'A11 năm 2000 (biên dưới hợp lệ)',                                 dbo.fn_HangThanhVien('TKH407', 2000), N'THUONG');

    /* ---------- B. Câu phải báo lỗi (hàm trả chuỗi "Lỗi: …", không THROW) ---------- */
    DECLARE @LoiNam NVARCHAR(50) = CONCAT(N'Lỗi: năm phải từ 2000 đến ', YEAR(SYSDATETIME()));
    INSERT @KQ VALUES
    (N'B1 mã khách rỗng',                       dbo.fn_HangThanhVien(NULL, 2025),     N'Lỗi: khách hàng không tồn tại'),
    (N'B2 mã khách không tồn tại',              dbo.fn_HangThanhVien('TKH499', 2025), N'Lỗi: khách hàng không tồn tại'),
    (N'B3 người dùng không phải khách hàng',    dbo.fn_HangThanhVien('TND499', 2025), N'Lỗi: khách hàng không tồn tại'),
    (N'B4 năm rỗng',                            dbo.fn_HangThanhVien('TKH401', NULL), @LoiNam),
    (N'B5 năm 1999 (dưới biên)',                dbo.fn_HangThanhVien('TKH401', 1999), @LoiNam),
    (N'B6 năm sau năm hiện tại',                dbo.fn_HangThanhVien('TKH401', YEAR(SYSDATETIME()) + 1), @LoiNam);

    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    SET @LoiChay = CONCAT(N'(', ERROR_NUMBER(), N') ', ERROR_MESSAGE());
END CATCH;

/* ---------- C. Không để lại dữ liệu ---------- */
DECLARE @ConDuLieu INT =
    CASE WHEN EXISTS (SELECT 1 FROM dbo.NGUOI_DUNG WHERE MaNguoiDung LIKE 'T[KN][HD]4[09][0-9]')
           OR EXISTS (SELECT 1 FROM dbo.CHI_NHANH WHERE MaChiNhanh = 'TCN40')
           OR EXISTS (SELECT 1 FROM dbo.COMBO WHERE MaCombo LIKE 'TC4[0-9][0-9][0-9]')
         THEN 1 ELSE 0 END;
INSERT @KQ VALUES (N'C1 dữ liệu thử còn lại sau rollback (1 = còn)', CAST(@ConDuLieu AS NVARCHAR(50)), N'0');

/* ---------- In kết quả; có ca FAIL thì THROW để sqlcmd -b dừng với mã lỗi ---------- */
PRINT N'--- test_fn_HangThanhVien ---';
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
    THROW 50000, N'test_fn_HangThanhVien: có ca FAIL', 1;
GO
