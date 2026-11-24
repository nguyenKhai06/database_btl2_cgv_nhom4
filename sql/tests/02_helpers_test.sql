-- tests/02_helpers_test.sql: kiểm 2 hàm phụ và 2 view của 02_helpers.sql.
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS.
-- Dữ liệu thử tạo trong một giao dịch rồi ROLLBACK, không để lại gì.
-- Dữ liệu được chọn để thỏa cả các trigger viết sau (ngày chiếu ở tương lai, phim có định dạng
-- 2D, phòng 2D, giá vé lấy đúng từ BANG_GIA, khuyến mãi còn hạn, combo có bán và còn kho),
-- nên test vẫn đúng khi nhóm đã thêm trigger.
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT N'--- 1. Hàm phụ ---';
DECLARE @T INT = dbo.fn_ThoiHanGiuCho();
DECLARE @t7 VARCHAR(11) = dbo.fn_LoaiNgay('2026-11-28'),   -- thứ Bảy
        @cn VARCHAR(11) = dbo.fn_LoaiNgay('2026-11-29'),   -- Chủ nhật
        @t2 VARCHAR(11) = dbo.fn_LoaiNgay('2026-11-30');   -- thứ Hai
PRINT CASE WHEN @T = 10 THEN N'PASS' ELSE N'FAIL' END + N' fn_ThoiHanGiuCho = ' + CAST(@T AS VARCHAR);
PRINT CASE WHEN @t7 = 'CUOI_TUAN' AND @cn = 'CUOI_TUAN' AND @t2 = 'NGAY_THUONG'
           THEN N'PASS' ELSE N'FAIL' END + N' fn_LoaiNgay: T7=' + @t7 + N', CN=' + @cn + N', T2=' + @t2;
GO

PRINT N'--- 2. v_SuatChieuThoiGian và v_TongTienDon ---';
BEGIN TRY
    BEGIN TRAN;

    -- Ngày chiếu: 7 ngày sau hôm nay (tương lai, sau ngày khởi chiếu)
    DECLARE @Ngay DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);

    -- Chi nhánh, phòng, ghế
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử view', N'Địa chỉ thử view');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1', 'TP1', 'A01', 'THUONG'), ('TCN1', 'TP1', 'A02', 'THUONG'),
           ('TCN1', 'TP1', 'A03', 'THUONG'), ('TCN1', 'TP1', 'A04', 'THUONG'),
           ('TCN1', 'TP1', 'A05', 'THUONG');

    -- Phim dài 130 phút, có định dạng 2D; 2 suất: 19:30 và 23:00 (qua nửa đêm)
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử view', 130, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @Ngay, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC2', @Ngay, '23:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1');

    -- (a) Suất thường: 19:30 + 130 phút = 21:40 cùng ngày
    DECLARE @bd1 DATETIME2(0), @kt1 DATETIME2(0), @bd2 DATETIME2(0), @kt2 DATETIME2(0);
    SELECT @bd1 = BatDau, @kt1 = KetThuc FROM dbo.v_SuatChieuThoiGian WHERE MaSuatChieu = 'TSC1';
    SELECT @bd2 = BatDau, @kt2 = KetThuc FROM dbo.v_SuatChieuThoiGian WHERE MaSuatChieu = 'TSC2';
    PRINT CASE WHEN @bd1 = DATEADD(MINUTE, 19*60+30, CAST(@Ngay AS DATETIME2(0)))
                AND @kt1 = DATEADD(MINUTE, 21*60+40, CAST(@Ngay AS DATETIME2(0)))
               THEN N'PASS' ELSE N'FAIL' END
          + N' suất 19:30: ' + CONVERT(VARCHAR(16), @bd1, 120) + N' → ' + CONVERT(VARCHAR(16), @kt1, 120);
    -- (b) Suất qua nửa đêm: 23:00 + 130 phút = 01:10 NGÀY HÔM SAU
    PRINT CASE WHEN @kt2 = DATEADD(MINUTE, 70, CAST(DATEADD(DAY, 1, @Ngay) AS DATETIME2(0)))
               THEN N'PASS' ELSE N'FAIL' END
          + N' suất 23:00 qua nửa đêm: ' + CONVERT(VARCHAR(16), @bd2, 120) + N' → ' + CONVERT(VARCHAR(16), @kt2, 120);

    -- Giá vé: lấy đúng dòng BANG_GIA theo tiêu chí (dữ liệu mẫu có thể đã có dòng này)
    DECLARE @LoaiNgay VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay);
    IF NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay
                     AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D')
        INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
        VALUES ('TBG1', 75000, 'THUONG', @LoaiNgay, 'NGUOI_LON', '2D');
    DECLARE @MaBG VARCHAR(10), @Gia INT;
    SELECT @MaBG = MaBangGia, @Gia = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    -- Khách hàng, combo (giá 45.555 để thấy làm tròn xuống), 3 khuyến mãi còn hạn
    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử view', '0999000111', 'thuview@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai) VALUES ('TCB1', N'Combo thử', 45555, 'DON');
    INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho) VALUES ('TCN1', 'TCB1', 100);
    INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai, ThongTinQua)
    VALUES ('TKM1', N'Giảm 15%',      DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), 'PHAN_TRAM',    15,      NULL),
           ('TKM2', N'Giảm 1 triệu',  DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), 'TIEN_CO_DINH', 1000000, NULL),
           ('TKM3', N'Thẻ quà',       DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), NULL,           NULL,    N'Bắp miễn phí');
    INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai) VALUES ('TKH1', 'TKM1'), ('TKH1', 'TKM2'), ('TKH1', 'TKM3');

    -- 5 đơn chờ thanh toán
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai)
    VALUES ('TDH1', 'TKH1', NULL),     -- không khuyến mãi: 2 vé + 2 combo
           ('TDH2', 'TKH1', 'TKM1'),   -- giảm 15%:         1 vé + 1 combo
           ('TDH3', 'TKH1', 'TKM2'),   -- giảm 1 triệu:     1 vé (giảm không quá S)
           ('TDH4', 'TKH1', 'TKM3'),   -- thẻ quà:          1 vé (không giảm tiền)
           ('TDH5', 'TKH1', NULL);     -- đơn rỗng
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @Gia, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @MaBG),
           ('TVE2', @Gia, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH1', @MaBG),
           ('TVE3', @Gia, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH2', @MaBG),
           ('TVE4', @Gia, 'TSC1', 'TCN1', 'TP1', 'A04', 'TDH3', @MaBG),
           ('TVE5', @Gia, 'TSC1', 'TCN1', 'TP1', 'A05', 'TDH4', @MaBG);
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH1', 'TCB1', 2), ('TDH2', 'TCB1', 1);

    -- Kết quả mong đợi, tính độc lập với view (FLOOR trên số thực thay vì chia số nguyên)
    DECLARE @S2 INT = @Gia + 45555;
    DECLARE @Mong TABLE (MaDonHang VARCHAR(10), TongVe INT, TongCombo INT, MucGiam INT, TongTien INT, MoTa NVARCHAR(60));
    INSERT @Mong VALUES
        ('TDH1', 2*@Gia, 2*45555, 0, 2*@Gia + 2*45555, N'không khuyến mãi'),
        ('TDH2', @Gia, 45555, FLOOR(@S2 * 15 / 100.0), @S2 - FLOOR(@S2 * 15 / 100.0), N'giảm 15%, làm tròn xuống'),
        ('TDH3', @Gia, 0, @Gia, 0, N'giảm cố định lớn hơn S → TongTien = 0'),
        ('TDH4', @Gia, 0, 0, @Gia, N'thẻ quà → không giảm tiền'),
        ('TDH5', 0, 0, 0, 0, N'đơn rỗng vẫn có dòng, = 0');

    -- So từng đơn: in PASS/FAIL kèm số liệu thật
    DECLARE @ma VARCHAR(10), @mt NVARCHAR(60), @ok BIT, @thuc NVARCHAR(200);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT m.MaDonHang, m.MoTa,
               CASE WHEN v.MaDonHang IS NOT NULL AND v.TongVe = m.TongVe AND v.TongCombo = m.TongCombo
                         AND v.MucGiam = m.MucGiam AND v.TongTien = m.TongTien THEN 1 ELSE 0 END,
               CONCAT(N'TongVe=', v.TongVe, N', TongCombo=', v.TongCombo,
                      N', MucGiam=', v.MucGiam, N', TongTien=', v.TongTien)
        FROM @Mong AS m
        LEFT JOIN dbo.v_TongTienDon AS v ON v.MaDonHang = m.MaDonHang
        ORDER BY m.MaDonHang;
    OPEN cur;
    FETCH NEXT FROM cur INTO @ma, @mt, @ok, @thuc;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        PRINT CASE WHEN @ok = 1 THEN N'PASS ' ELSE N'FAIL ' END + @ma + N' (' + @mt + N'): ' + @thuc;
        FETCH NEXT FROM cur INTO @ma, @mt, @ok, @thuc;
    END
    CLOSE cur;
    DEALLOCATE cur;

    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL không tạo được dữ liệu thử: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'--- 3. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.DON_HANG  WHERE MaDonHang  LIKE 'TDH%')
                 + (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO
