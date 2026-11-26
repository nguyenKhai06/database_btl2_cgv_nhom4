-- tests/RB11_danhgia_test.sql  (Người 3)
-- Kiểm trg_DanhGiaPhim_DieuKien (RB11, mã 53201).
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
-- Đơn TDH1 xem suất đã chiếu hôm qua được nạp bằng cờ NAP_LICH_SU giống 08_seed.sql.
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
    DECLARE @Ngay0  DATE = DATEADD(DAY, -1, @HomNay);    -- suất TSC0 (phim TPH1) đã chiếu hôm qua
    DECLARE @Ngay1  DATE = DATEADD(DAY,  7, @HomNay);    -- suất TSC1 (phim TPH2) chiếu tuần sau
    DECLARE @LN0 VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay0), @LN1 VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay1);
    DECLARE @BG0 VARCHAR(10), @G0 INT, @BG1 VARCHAR(10), @G1 INT;

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử đánh giá', N'Địa chỉ thử đánh giá');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử đánh giá 1', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P'),
           ('TPH2', N'Phim thử đánh giá 2', 100, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D'), ('TPH2', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC0', @Ngay0, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC1', @Ngay1, '19:30', '2D', 'N', 'TPH2', 'TCN1', 'TP1');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
    SELECT 'TBG1', 75000, 'THUONG', @LN0, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LN0
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    SELECT @BG0 = MaBangGia, @G0 = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LN0 AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
    SELECT 'TBG2', 75000, 'THUONG', @LN1, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LN1
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    SELECT @BG1 = MaBangGia, @G1 = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LN1 AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách đã xem',      '0999000881', 'thudanhgia1@gmail.com'),
           ('TKH2', 'x', N'Khách chưa mua',    '0999000882', 'thudanhgia2@gmail.com'),
           ('TKH3', 'x', N'Khách chưa trả tiền','0999000883', 'thudanhgia3@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1'), ('TKH2'), ('TKH3');

    -- TDH1: TKH1 đặt 2 ngày trước, vé suất TSC0 (đã chiếu hôm qua), đã thanh toán (nạp lịch sử)
    -- TDH2: TKH1 đặt hôm nay, vé suất TSC1 (chiếu tuần sau), đã thanh toán
    -- TDH3: TKH3 đặt hôm nay, vé suất TSC1, CHƯA thanh toán
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    VALUES ('TDH1', 'TKH1', DATEADD(DAY, -2, SYSDATETIME())),
           ('TDH2', 'TKH1', SYSDATETIME()),
           ('TDH3', 'TKH3', SYSDATETIME());
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @G0, 'TSC0', 'TCN1', 'TP1', 'A01', 'TDH1', @BG0),
           ('TVE2', @G1, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH2', @BG1),
           ('TVE3', @G1, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH3', @BG1);
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH1';
    EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH2';
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. TKH1 đánh giá TPH1 hôm nay (đã xem suất hôm qua)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH1', 'TPH1', 5);
    PRINT N'PASS A1 TKH1 đánh giá TPH1 hôm nay (đã xem suất hôm qua)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A2. TKH1 đánh giá TPH1 đúng ngày chiếu (hôm qua)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao, NgayDanhGia)
    VALUES ('TKH1', 'TPH1', 4, DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE)));
    PRINT N'PASS A2 TKH1 đánh giá TPH1 đúng ngày chiếu (hôm qua)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A3. sửa số sao và nhận xét của đánh giá đã có
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH1', 'TPH1', 5);
    UPDATE dbo.DANH_GIA_PHIM SET SoSao = 3, NoiDungNhanXet = N'Xem lại thấy bình thường'
    WHERE MaKhachHang = 'TKH1' AND MaPhim = 'TPH1';
    PRINT N'PASS A3 sửa số sao và nhận xét của đánh giá đã có';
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

-- B1. TKH2 chưa mua vé TPH1 → 53201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH2', 'TPH1', 5);
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53201 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B2. TKH3 có vé TPH2 nhưng đơn chưa thanh toán → 53201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao, NgayDanhGia)
    VALUES ('TKH3', 'TPH2', 5, DATEADD(DAY, 8, CAST(SYSDATETIME() AS DATE)));
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53201 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B3. TKH1 đánh giá TPH2 hôm nay, suất đã mua tuần sau mới chiếu → 53201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH1', 'TPH2', 4);
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53201 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B4. sửa ngày đánh giá TPH1 về trước ngày chiếu → 53201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH1', 'TPH1', 5);
    UPDATE dbo.DANH_GIA_PHIM SET NgayDanhGia = DATEADD(DAY, -2, CAST(SYSDATETIME() AS DATE))
    WHERE MaKhachHang = 'TKH1' AND MaPhim = 'TPH1';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53201 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B5. MỘT câu thêm 2 đánh giá: TKH1-TPH1 hợp lệ, TKH2-TPH1 chưa mua → 53201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('TKH1', 'TPH1', 5), ('TKH2', 'TPH1', 4);
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53201 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
