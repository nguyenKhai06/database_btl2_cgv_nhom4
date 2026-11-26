-- tests/trg_BoPhim_ThoiLuong_test.sql: kiểm trigger RB4 trên BO_PHIM.ThoiLuong (câu 2.2.1).
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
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
    DECLARE @D      DATE = DATEADD(DAY, 7, @HomNay);

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử RB4', N'Địa chỉ thử RB4');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D'), ('TCN1', 'TP2', '2D');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử 120 phút', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P'),
           ('TPH2', N'Phim thử 90 phút',   90, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P'),
           ('TPH3', N'Phim thử 240 phút', 240, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D'), ('TPH2', '2D'), ('TPH3', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @D,                  '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),   -- 19:30–21:30
           ('TSC3', @D,                  '23:00', '2D', 'N', 'TPH2', 'TCN1', 'TP1'),   -- 23:00–00:30
           ('TSC5', DATEADD(DAY, 1, @D), '01:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1')    -- 01:00–03:00;
END;
GO
PRINT N'--- A. Câu hợp lệ ---';

-- A1. tăng TPH1 lên 150 phút, chưa chạm suất sau
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET ThoiLuong = 150 WHERE MaPhim = 'TPH1';
    PRINT N'PASS A1 tăng TPH1 lên 150 phút, chưa chạm suất sau';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A2. giảm thời lượng
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET ThoiLuong = 90 WHERE MaPhim = 'TPH1';
    PRINT N'PASS A2 giảm thời lượng';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A3. sửa cột khác ThoiLuong
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET TenPhim = N'Phim thử đổi tên' WHERE MaPhim = 'TPH1';
    PRINT N'PASS A3 sửa cột khác ThoiLuong';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A4. tăng TPH1 lên 210 phút, kết thúc đúng 23:00
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET ThoiLuong = 210 WHERE MaPhim = 'TPH1';
    PRINT N'PASS A4 tăng TPH1 lên 210 phút, kết thúc đúng 23:00';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A4 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'--- B. Câu phải bị chặn ---';

-- B1. tăng TPH1 lên 220 phút, TSC1 lấn sang TSC3 → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET ThoiLuong = 220 WHERE MaPhim = 'TPH1';
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B2. một câu tăng 60 phút cho 2 phim, TSC3 lấn sang TSC5 → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.BO_PHIM SET ThoiLuong = ThoiLuong + 60 WHERE MaPhim IN ('TPH1', 'TPH2');
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO


PRINT N'--- C. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.BO_PHIM   WHERE MaPhim     LIKE 'TPH%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
