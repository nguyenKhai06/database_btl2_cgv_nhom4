-- tests/RB6_combo_test.sql  (Người 3)
-- Kiểm trg_CoMuaCombo_TonKho và trg_DonHang_TruKhoCombo (RB6, mã 53001, 53002, 53003).
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
-- Mỗi ca tự dựng dữ liệu bằng #DungDuLieu vì trigger chặn sẽ ROLLBACK cả giao dịch.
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
    DECLARE @BG VARCHAR(10), @G INT;

    -- Hai chi nhánh: TCN1 bán TCB1 (tồn kho 5), TCN2 bán TCB2. Suất TSC1 chiếu ở TCN1.
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi)
    VALUES ('TCN1', N'Rạp thử combo 1', N'Địa chỉ thử combo 1'), ('TCN2', N'Rạp thử combo 2', N'Địa chỉ thử combo 2');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử combo', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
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
    VALUES ('TKH1', 'x', N'Khách thử combo', '0999000661', 'thucombo@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');

    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai)
    VALUES ('TCB1', N'Combo thử 1', 50000, 'DON'), ('TCB2', N'Combo thử 2', 30000, 'DON');
    INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho)
    VALUES ('TCN1', 'TCB1', 5), ('TCN2', 'TCB2', 100);

    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang)
    VALUES ('TDH1', 'TKH1'),     -- có 1 vé, chưa có combo
           ('TDH2', 'TKH1'),     -- chưa có vé
           ('TDH3', 'TKH1'),     -- 1 vé + TCB1 × 3
           ('TDH4', 'TKH1');     -- 1 vé + TCB1 × 3
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @G, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @BG),
           ('TVE2', @G, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH3', @BG),
           ('TVE3', @G, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH4', @BG);
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH3', 'TCB1', 3), ('TDH4', 'TCB1', 3);
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. thêm TCB1 × 2 vào TDH1 (combo bán tại TCN1, tồn kho 5)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH1', 'TCB1', 2);
    PRINT N'PASS A1 thêm TCB1 × 2 vào TDH1 (combo bán tại TCN1, tồn kho 5)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A2. thanh toán TDH3: tồn kho TCB1 ở TCN1 từ 5 còn 2
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    DECLARE @ton INT = (SELECT SoLuongTonKho FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh = 'TCN1' AND MaCombo = 'TCB1');
    PRINT CASE WHEN @ton = 2 THEN N'PASS' ELSE N'FAIL' END + N' A2 thanh toán TDH3: tồn kho còn ' + CAST(@ton AS VARCHAR) + N' (mong đợi 2)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A3. thanh toán đơn không có combo (TDH1): tồn kho giữ nguyên 5
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH1';
    DECLARE @ton INT = (SELECT SoLuongTonKho FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh = 'TCN1' AND MaCombo = 'TCB1');
    PRINT CASE WHEN @ton = 5 THEN N'PASS' ELSE N'FAIL' END + N' A3 tồn kho còn ' + CAST(@ton AS VARCHAR) + N' (mong đợi 5)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
/* =====================================================================
   B. Câu VI PHẠM phải bị chặn với đúng mã lỗi
   ===================================================================== */
PRINT N'--- B. Câu vi phạm ---';

-- B1. combo TCB2 không bán tại TCN1 → 53001
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH1', 'TCB2', 1);
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53001 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B2. thêm combo vào đơn TDH2 chưa có vé → 53001
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH2', 'TCB1', 1);
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53001 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B3. thêm TCB1 × 6 khi tồn kho 5 → 53002
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH1', 'TCB1', 6);
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53002 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B4. sửa số lượng combo của TDH4 lên 6 → 53002
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.CO_MUA_COMBO SET SoLuong = 6 WHERE MaDonHang = 'TDH4' AND MaCombo = 'TCB1';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53002 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B5. MỘT câu thanh toán cả TDH3 và TDH4 (3 + 3 > 5) → 53002
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE'
    WHERE MaDonHang IN ('TDH3', 'TDH4');
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53002 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B6. sửa combo của đơn TDH3 đã thanh toán → 53003
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    UPDATE dbo.CO_MUA_COMBO SET SoLuong = 1 WHERE MaDonHang = 'TDH3' AND MaCombo = 'TCB1';
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53003 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
