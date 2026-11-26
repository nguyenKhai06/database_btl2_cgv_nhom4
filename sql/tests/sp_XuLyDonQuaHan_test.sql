-- tests/sp_XuLyDonQuaHan_test.sql: kiểm thủ tục dọn đơn quá hạn (RB8), chạy cùng trg_DonHang_TrangThai.
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
-- Chạy được cả khi CSDL đã có dữ liệu mẫu: trước khi tạo dữ liệu thử, test gọi thủ tục một lần để
-- dọn đơn quá hạn có sẵn, nên lần gọi sau chỉ đếm đúng các đơn thử.
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Dữ liệu thử dùng chung (thủ tục tạm, tự mất khi ngắt kết nối)
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
CREATE PROCEDURE #DungDuLieu
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @Ngay   DATE = DATEADD(DAY, 7, @HomNay);
    DECLARE @T      INT  = dbo.fn_ThoiHanGiuCho();

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử quá hạn', N'Địa chỉ thử quá hạn');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG'),
           ('TCN1','TP1','A04','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử quá hạn', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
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
    VALUES ('TKH1', 'x', N'Khách thử quá hạn', '0999000333', 'thuquahan@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
    -- Voucher còn hạn mà khách đã nhận, gắn vào đơn quá hạn TDH2
    INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai)
    VALUES ('TKM1', N'Giảm 10%', DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), 'PHAN_TRAM', 10);
    INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai) VALUES ('TKH1', 'TKM1');

    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat, MaKhuyenMai)
    VALUES ('TDH1', 'TKH1', SYSDATETIME(),                             NULL),     -- còn trong T phút: phải GIỮ NGUYÊN
           ('TDH2', 'TKH1', DATEADD(MINUTE, -(@T + 5), SYSDATETIME()), 'TKM1'),   -- quá hạn, 2 vé, có voucher
           ('TDH3', 'TKH1', DATEADD(MINUTE, -(@T + 1), SYSDATETIME()), NULL),     -- quá hạn, chưa có vé
           ('TDH4', 'TKH1', DATEADD(DAY, -2, SYSDATETIME()),           NULL);     -- sẽ được thanh toán (nạp lịch sử)
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @Gia, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @MaBG),
           ('TVE2', @Gia, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH2', @MaBG),
           ('TVE3', @Gia, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH2', @MaBG),
           ('TVE4', @Gia, 'TSC1', 'TCN1', 'TP1', 'A04', 'TDH4', @MaBG);

    -- TDH4: đơn đã thanh toán (đặt 2 ngày trước) → thủ tục KHÔNG được đụng tới
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH4';
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
END;
GO

/* =====================================================================
   A. Thủ tục làm đúng việc
   ===================================================================== */
PRINT N'--- A. Dọn đơn quá hạn ---';
BEGIN TRY
    BEGIN TRAN;
    DECLARE @kq TABLE (SoDonHetHan INT);

    -- Dọn trước các đơn quá hạn có sẵn trong CSDL (nếu đã có dữ liệu mẫu), để lần sau chỉ đếm đơn thử
    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    DELETE FROM @kq;

    EXEC #DungDuLieu;

    -- A1. Gọi thủ tục: phải chuyển đúng 2 đơn quá hạn (TDH2, TDH3)
    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    DECLARE @so INT = (SELECT SoDonHetHan FROM @kq);
    PRINT CASE WHEN @so = 2 THEN N'PASS' ELSE N'FAIL' END
          + N' A1 SoDonHetHan = ' + ISNULL(CAST(@so AS VARCHAR), 'NULL') + N' (mong đợi 2)';

    -- A2. Trạng thái và vé của từng đơn sau khi dọn
    DECLARE @tt1 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'),
            @tt2 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TDH2'),
            @tt3 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'),
            @tt4 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TDH4');
    DECLARE @ve1 INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH1'),
            @ve2 INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH2'),
            @ve4 INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH4');

    PRINT CASE WHEN @tt1 = 'CHO_THANH_TOAN' AND @ve1 = 1 THEN N'PASS' ELSE N'FAIL' END
          + N' A2 TDH1 còn hạn: giữ nguyên ' + @tt1 + N', còn ' + CAST(@ve1 AS VARCHAR) + N' vé';
    PRINT CASE WHEN @tt2 = 'HET_HAN' AND @ve2 = 0 THEN N'PASS' ELSE N'FAIL' END
          + N' A3 TDH2 quá hạn: ' + @tt2 + N', còn ' + CAST(@ve2 AS VARCHAR) + N' vé (ghế A02, A03 trống lại)';
    PRINT CASE WHEN @tt3 = 'HET_HAN' THEN N'PASS' ELSE N'FAIL' END
          + N' A4 TDH3 quá hạn không có vé: ' + @tt3;
    PRINT CASE WHEN @tt4 = 'DA_THANH_TOAN' AND @ve4 = 1 THEN N'PASS' ELSE N'FAIL' END
          + N' A5 TDH4 đã thanh toán: không bị đụng (' + @tt4 + N', ' + CAST(@ve4 AS VARCHAR) + N' vé)';

    -- A6. Ghế vừa trống bán lại được cho đơn mới
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang) VALUES ('TDH5', 'TKH1');
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE5', GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, 'A02', 'TDH5', MaBangGia FROM dbo.VE WHERE MaVe = 'TVE1';
    PRINT N'PASS A6 ghế A02 của đơn hết hạn bán lại được cho đơn mới';

    -- A7. Voucher của đơn hết hạn được trả lại: khách dùng lại được cho đơn mới (chỉ mục UX bỏ qua đơn HET_HAN)
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH6', 'TKH1', 'TKM1');
    PRINT N'PASS A7 voucher TKM1 của đơn hết hạn dùng lại được';

    -- A8. Gọi lần nữa: không còn đơn quá hạn → 0 (chạy lại nhiều lần vẫn an toàn)
    DELETE FROM @kq;
    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    SET @so = (SELECT SoDonHetHan FROM @kq);
    PRINT CASE WHEN @so = 0 THEN N'PASS' ELSE N'FAIL' END
          + N' A8 gọi lần 2: SoDonHetHan = ' + ISNULL(CAST(@so AS VARCHAR), 'NULL') + N' (mong đợi 0)';

    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    PRINT N'FAIL nhóm A bị lỗi: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* =====================================================================
   B. Trước khi dọn, voucher của đơn quá hạn vẫn bị giữ (so sánh với A7)
   ===================================================================== */
PRINT N'--- B. Trước khi gọi thủ tục ---';
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    -- TDH2 tuy quá hạn nhưng CHƯA được dọn nên vẫn là CHO_THANH_TOAN → voucher còn bị giữ
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH6', 'TKH1', 'TKM1');
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 2601 AND ERROR_MESSAGE() LIKE '%UX_DonHang_KhuyenMai%'
               THEN N'PASS' ELSE N'FAIL' END
          + N' B1 voucher còn bị đơn quá hạn chưa dọn giữ (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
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
