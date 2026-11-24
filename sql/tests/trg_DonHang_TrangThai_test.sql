-- tests/trg_DonHang_TrangThai_test.sql: kiểm trigger vòng đời đơn hàng (RB8) và khóa ThoiGianDat.
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
--
-- Vì sao mỗi ca dựng lại dữ liệu từ đầu: khi trigger chặn, nó ROLLBACK CẢ giao dịch,
-- kể cả dữ liệu thử đã chèn trước đó. Nên dữ liệu chung được gói vào thủ tục tạm #DungDuLieu,
-- mỗi ca tự mở giao dịch, gọi #DungDuLieu, chạy câu cần kiểm, rồi ROLLBACK.
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Thủ tục tạm (tên bắt đầu bằng #): chỉ sống trong phiên này, tự mất khi ngắt kết nối.
-- Dữ liệu thỏa cả các trigger khác của nhóm (suất ở tương lai, giá vé đúng bảng giá...).
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
CREATE PROCEDURE #DungDuLieu
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @Ngay   DATE = DATEADD(DAY, 7, @HomNay);          -- suất chiếu 7 ngày nữa
    DECLARE @T      INT  = dbo.fn_ThoiHanGiuCho();

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử đơn hàng', N'Địa chỉ thử đơn hàng');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG'),
           ('TCN1','TP1','A04','THUONG'), ('TCN1','TP1','A05','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử đơn hàng', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @Ngay, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1');

    DECLARE @LoaiNgay VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay);
    IF NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay
                     AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D')
        INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
        VALUES ('TBG1', 75000, 'THUONG', @LoaiNgay, 'NGUOI_LON', '2D');
    DECLARE @MaBG VARCHAR(10), @Gia INT;
    SELECT @MaBG = MaBangGia, @Gia = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử đơn hàng', '0999000222', 'thudonhang@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');

    -- 5 đơn chèn bằng MỘT câu INSERT nhiều dòng (trigger phải xét đủ cả tập)
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    VALUES ('TDH1', 'TKH1', SYSDATETIME()),                                -- vừa đặt, 2 vé
           ('TDH2', 'TKH1', SYSDATETIME()),                                -- vừa đặt, 1 vé
           ('TDH3', 'TKH1', SYSDATETIME()),                                -- vừa đặt, chưa có vé
           ('TDH4', 'TKH1', DATEADD(MINUTE, -(@T + 5), SYSDATETIME())),    -- đặt cách đây T+5 phút: quá hạn
           ('TDH5', 'TKH1', DATEADD(DAY, -2, SYSDATETIME()));              -- đặt 2 ngày trước: dùng cho nạp lịch sử
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @Gia, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @MaBG),
           ('TVE2', @Gia, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH1', @MaBG),
           ('TVE3', @Gia, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH2', @MaBG),
           ('TVE4', @Gia, 'TSC1', 'TCN1', 'TP1', 'A04', 'TDH4', @MaBG),
           ('TVE5', @Gia, 'TSC1', 'TCN1', 'TP1', 'A05', 'TDH5', @MaBG);
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ phải chạy được và trigger làm đúng việc của nó
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. INSERT nhiều đơn ở CHO_THANH_TOAN
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    PRINT N'PASS A1 chèn 5 đơn CHO_THANH_TOAN bằng một câu INSERT';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 không dựng được dữ liệu thử: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A2. Thanh toán đơn vừa đặt → mọi vé của đơn có giờ in vé, nằm trong T phút sau giờ đặt
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH1';
    DECLARE @dung INT = (SELECT COUNT(*) FROM dbo.VE v JOIN dbo.DON_HANG d ON d.MaDonHang = v.MaDonHang
                         WHERE v.MaDonHang = 'TDH1' AND v.ThoiGianInVe >= d.ThoiGianDat
                           AND v.ThoiGianInVe < DATEADD(MINUTE, dbo.fn_ThoiHanGiuCho(), d.ThoiGianDat));
    PRINT CASE WHEN @dung = 2 THEN N'PASS' ELSE N'FAIL' END
          + N' A2 thanh toán TDH1: ' + CAST(@dung AS VARCHAR) + N'/2 vé có giờ in vé hợp lệ';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A3. Thanh toán HAI đơn bằng MỘT câu UPDATE → cả 3 vé đều có giờ in vé
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE'
    WHERE MaDonHang IN ('TDH1', 'TDH2');
    DECLARE @co INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang IN ('TDH1', 'TDH2') AND ThoiGianInVe IS NOT NULL);
    PRINT CASE WHEN @co = 3 THEN N'PASS' ELSE N'FAIL' END
          + N' A3 thanh toán 2 đơn một lúc: ' + CAST(@co AS VARCHAR) + N'/3 vé có giờ in vé';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A4. Đơn quá hạn sang HET_HAN → vé của đơn bị xóa, ghế trống lại
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'HET_HAN' WHERE MaDonHang = 'TDH4';
    DECLARE @con INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH4');
    PRINT CASE WHEN @con = 0 THEN N'PASS' ELSE N'FAIL' END
          + N' A4 TDH4 hết hạn: còn ' + CAST(@con AS VARCHAR) + N' vé (mong đợi 0)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A4 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A5. Nạp lịch sử: bật cờ thì thanh toán được đơn đặt 2 ngày trước, giờ in vé = giờ đặt + 5 phút
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'TIEN_MAT' WHERE MaDonHang = 'TDH5';
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    DECLARE @lech INT = (SELECT DATEDIFF(MINUTE, d.ThoiGianDat, v.ThoiGianInVe)
                         FROM dbo.VE v JOIN dbo.DON_HANG d ON d.MaDonHang = v.MaDonHang WHERE v.MaVe = 'TVE5');
    PRINT CASE WHEN @lech = 5 THEN N'PASS' ELSE N'FAIL' END
          + N' A5 nạp lịch sử TDH5: giờ in vé = giờ đặt + ' + ISNULL(CAST(@lech AS VARCHAR), 'NULL') + N' phút';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    PRINT N'FAIL A5 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A6. UPDATE không đụng TrangThai/ThoiGianDat (ví dụ đổi phương thức) thì trigger bỏ qua
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET PhuongThucThanhToan = 'ZALOPAY' WHERE MaDonHang = 'TDH4';  -- đơn quá hạn vẫn sửa cột khác được
    PRINT N'PASS A6 sửa cột khác của đơn không bị trigger chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A6 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* =====================================================================
   B. Câu VI PHẠM phải bị chặn với đúng mã lỗi
   Mẫu chung: chạy câu sai → nếu tới được dòng PRINT FAIL nghĩa là trigger KHÔNG chặn.
   ===================================================================== */
PRINT N'--- B. Câu vi phạm ---';

-- B1. Đơn mới ở DA_THANH_TOAN → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, TrangThai, PhuongThucThanhToan)
    VALUES ('TDH9', 'TKH1', 'DA_THANH_TOAN', 'MOMO');
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B2. Đã thanh toán rồi quay lại CHO_THANH_TOAN → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH1';
    UPDATE dbo.DON_HANG SET TrangThai = 'CHO_THANH_TOAN' WHERE MaDonHang = 'TDH1';
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B3. Cho đơn vừa đặt hết hạn sớm (chưa quá T phút) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'HET_HAN' WHERE MaDonHang = 'TDH1';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B4. Thanh toán đơn đã quá T phút → 51008
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH4';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51008 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B5. Thanh toán đơn chưa có vé → 51008
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH3';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51008 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B6. Một câu UPDATE thanh toán 2 đơn, trong đó 1 đơn quá hạn → chặn cả câu (51008)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO'
    WHERE MaDonHang IN ('TDH1', 'TDH4');
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51008 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B7. Dời giờ đặt của đơn đã có vé ra sau giờ chiếu (lách RB9) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET ThoiGianDat = DATEADD(DAY, 8, CAST(SYSDATETIME() AS DATE)) WHERE MaDonHang = 'TDH1';
    PRINT N'FAIL B7 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B7 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B8. Đơn quá hạn dời giờ đặt về hiện tại để kéo dài giữ chỗ (lách RB8) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET ThoiGianDat = SYSDATETIME() WHERE MaDonHang = 'TDH4';
    PRINT N'FAIL B8 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B8 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B9. Tạo đơn mới có giờ đặt ở tương lai (giữ ghế trước cả ngày) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    VALUES ('TDH9', 'TKH1', DATEADD(DAY, 1, SYSDATETIME()));
    PRINT N'FAIL B9 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B9 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* ===================================================================== */
PRINT N'--- C. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.DON_HANG  WHERE MaDonHang  LIKE 'TDH%')
                 + (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%');
DECLARE @co INT = ISNULL(TRY_CAST(SESSION_CONTEXT(N'NAP_LICH_SU') AS INT), 0);
PRINT CASE WHEN @sot = 0 AND @co = 0 THEN N'PASS sạch dữ liệu thử, cờ NAP_LICH_SU đã tắt'
           ELSE N'FAIL còn sót dữ liệu thử hoặc cờ chưa tắt' END;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
