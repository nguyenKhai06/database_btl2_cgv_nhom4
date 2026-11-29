-- tests/KhongSuaDonDaChot_test.sql: kiểm trg_Ve_KhongXoaVeDaBan (51006), trg_CoMuaCombo_KhongXoa (53003)
-- và phần chặn đổi khuyến mãi của đơn đã chốt trong trg_DonHang_TrangThai (51007).
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
CREATE PROCEDURE #DungDuLieu
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @Ngay   DATE = DATEADD(DAY, 7, @HomNay);
    DECLARE @LN     VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay);
    DECLARE @T      INT = dbo.fn_ThoiHanGiuCho();
    DECLARE @BG VARCHAR(10), @G INT;

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử đơn chốt', N'Địa chỉ thử đơn chốt');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'),
           ('TCN1','TP1','A03','THUONG'), ('TCN1','TP1','A04','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử đơn chốt', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @Ngay, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
    SELECT 'TBG1', 75000, 'THUONG', @LN, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LN
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    SELECT @BG = MaBangGia, @G = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LN AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử đơn chốt', '0999000881', 'thudonchot@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
    INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai)
    VALUES ('TKM1', N'Giảm 10%',      DATEADD(DAY, -2, @HomNay), DATEADD(DAY, 30, @HomNay), 'PHAN_TRAM', 10),
           ('TKM2', N'Giảm 20.000 đ', DATEADD(DAY, -2, @HomNay), DATEADD(DAY, 30, @HomNay), 'TIEN_CO_DINH', 20000);
    INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai) VALUES ('TKH1', 'TKM1'), ('TKH1', 'TKM2');
    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai) VALUES ('TCB1', N'Combo thử đơn chốt', 50000, 'DON');
    INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho) VALUES ('TCN1', 'TCB1', 100);

    -- TDH1: đang chờ (vé A01, combo × 1). TDH2: đã thanh toán, dùng TKM1 (vé A02, combo × 2).
    -- TDH3: đặt quá T phút, chuyển sang HET_HAN ngay tại đây (vé A03 bị trigger tự xóa).
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai, ThoiGianDat)
    VALUES ('TDH1', 'TKH1', NULL,   SYSDATETIME()),
           ('TDH2', 'TKH1', 'TKM1', SYSDATETIME()),
           ('TDH3', 'TKH1', NULL,   DATEADD(MINUTE, -(@T + 5), SYSDATETIME()));
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @G, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @BG),
           ('TVE2', @G, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH2', @BG),
           ('TVE3', @G, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH3', @BG);
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong)
    VALUES ('TDH1', 'TCB1', 1), ('TDH2', 'TCB1', 2), ('TDH3', 'TCB1', 1);
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH2';
    UPDATE dbo.DON_HANG SET TrangThai = 'HET_HAN' WHERE MaDonHang = 'TDH3';
END;
GO

/* ---------- A. Câu hợp lệ ---------- */
PRINT N'--- A. Câu hợp lệ ---';

-- A0. dựng dữ liệu: đơn TDH3 sang HET_HAN, trigger tự xóa vé của nó (không bị trg_Ve_KhongXoaVeDaBan chặn)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @so INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH3');
    PRINT CASE WHEN @so = 0 THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' A0 đơn TDH3 hết hạn: còn ', @so, N' vé (mong đợi 0, vé được tự xóa để trả ghế)');
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A0 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A1. xóa vé của đơn đang chờ (khách bỏ chọn ghế)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.VE WHERE MaVe = 'TVE1';
    PRINT N'PASS A1 xóa vé của đơn đang chờ TDH1';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A2. xóa combo của đơn đang chờ (khách đổi combo)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.CO_MUA_COMBO WHERE MaDonHang = 'TDH1';
    PRINT N'PASS A2 xóa combo của đơn đang chờ TDH1';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A3. xóa combo của đơn hết hạn (đơn đã hủy giữ chỗ, kho chưa bị trừ)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.CO_MUA_COMBO WHERE MaDonHang = 'TDH3';
    PRINT N'PASS A3 xóa combo của đơn hết hạn TDH3';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A4. gắn rồi đổi khuyến mãi của đơn đang chờ
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM2' WHERE MaDonHang = 'TDH1';
    UPDATE dbo.DON_HANG SET MaKhuyenMai = NULL   WHERE MaDonHang = 'TDH1';
    PRINT N'PASS A4 gắn rồi bỏ khuyến mãi của đơn đang chờ TDH1';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A4 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A5. sửa cột khác của đơn đã thanh toán (phương thức thanh toán) không bị chặn
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH2';
    PRINT N'PASS A5 sửa phương thức thanh toán của đơn đã thanh toán TDH2';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A5 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* ---------- B. Câu phải bị chặn ---------- */
PRINT N'--- B. Câu vi phạm ---';

-- B1. xóa vé của đơn đã thanh toán → 51006
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.VE WHERE MaVe = 'TVE2';
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51006 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B2. MỘT câu xóa vé của cả đơn chờ TDH1 lẫn đơn đã thanh toán TDH2 → 51006, không vé nào bị xóa
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.VE WHERE MaVe IN ('TVE1', 'TVE2');
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51006 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B3. xóa combo của đơn đã thanh toán → 53003
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DELETE FROM dbo.CO_MUA_COMBO WHERE MaDonHang = 'TDH2';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53003 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B4. đổi khuyến mãi của đơn đã thanh toán (TKM1 → TKM2) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM2' WHERE MaDonHang = 'TDH2';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B5. bỏ khuyến mãi của đơn đã thanh toán (TKM1 → NULL) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = NULL WHERE MaDonHang = 'TDH2';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B6. gắn khuyến mãi cho đơn hết hạn (NULL → TKM2) → 51007
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM2' WHERE MaDonHang = 'TDH3';
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51007 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* ---------- C. Không để lại dữ liệu ---------- */
PRINT N'--- C. Không để lại dữ liệu ---';
DECLARE @sot INT =
      (SELECT COUNT(*) FROM dbo.CHI_NHANH  WHERE MaChiNhanh  = 'TCN1')
    + (SELECT COUNT(*) FROM dbo.NGUOI_DUNG WHERE MaNguoiDung = 'TKH1')
    + (SELECT COUNT(*) FROM dbo.DON_HANG   WHERE MaDonHang IN ('TDH1', 'TDH2', 'TDH3'))
    + (SELECT COUNT(*) FROM dbo.COMBO      WHERE MaCombo = 'TCB1')
    + (SELECT COUNT(*) FROM dbo.KHUYEN_MAI WHERE MaKhuyenMai IN ('TKM1', 'TKM2'));
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
