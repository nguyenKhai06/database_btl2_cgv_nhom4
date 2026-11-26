-- tests/trg_SuatChieu_KhongChongLap_test.sql: kiểm trigger RB4 trên SUAT_CHIEU (câu 2.2.1).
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
    VALUES ('TSC1', @D, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),   -- 19:30–21:30
           ('TSC3', @D, '23:00', '2D', 'N', 'TPH2', 'TCN1', 'TP1')    -- 23:00–00:30 hôm sau;
END;
GO
PRINT N'--- A. Câu hợp lệ ---';

-- A1. suất 21:30–23:00 vừa khít giữa hai suất
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', @D, '21:30', '2D', 'N', 'TPH2', 'TCN1', 'TP1');
    PRINT N'PASS A1 suất 21:30–23:00 vừa khít giữa hai suất';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A2. cùng giờ với TSC1 nhưng khác phòng
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', @D, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP2');
    PRINT N'PASS A2 cùng giờ với TSC1 nhưng khác phòng';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A3. sửa LongTieng không xét chồng giờ
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.SUAT_CHIEU SET LongTieng = 'Y' WHERE MaSuatChieu = 'TSC1';
    PRINT N'PASS A3 sửa LongTieng không xét chồng giờ';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A4. một câu INSERT 2 suất nối tiếp
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', DATEADD(DAY, 1, @D), '10:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC5', DATEADD(DAY, 1, @D), '12:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1');
    PRINT N'PASS A4 một câu INSERT 2 suất nối tiếp';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A4 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'--- B. Câu phải bị chặn ---';

-- B1. thêm suất 20:00 đè lên TSC1 → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', @D, '20:00', '2D', 'N', 'TPH2', 'TCN1', 'TP1');
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B2. một câu INSERT 2 suất chồng nhau → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', DATEADD(DAY, 1, @D), '10:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC5', DATEADD(DAY, 1, @D), '11:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1');
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B3. dời TSC3 sang 21:00 → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.SUAT_CHIEU SET KhungGioChieu = '21:00' WHERE MaSuatChieu = 'TSC3';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B4. đổi TSC1 sang phim 240 phút → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    UPDATE dbo.SUAT_CHIEU SET MaPhim = 'TPH3' WHERE MaSuatChieu = 'TSC1';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B5. chuyển suất 20:00 từ phòng TP2 sang TP1 → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', @D, '20:00', '2D', 'N', 'TPH2', 'TCN1', 'TP2');
    UPDATE dbo.SUAT_CHIEU SET MaPhong = 'TP1' WHERE MaSuatChieu = 'TSC4';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B6. suất 00:00 hôm sau đè lên TSC3 qua nửa đêm → 52201
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', DATEADD(DAY, 1, @D), '00:00', '2D', 'N', 'TPH2', 'TCN1', 'TP1');
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 52201 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B7. trùng giờ bắt đầu bị UQ_SuatChieu_KhungGio chặn trước trigger → 2627
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC4', @D, '19:30', '2D', 'N', 'TPH2', 'TCN1', 'TP1');
    PRINT N'FAIL B7 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 2627 THEN N'PASS' ELSE N'FAIL' END
          + N' B7 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO


PRINT N'--- C. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.BO_PHIM   WHERE MaPhim     LIKE 'TPH%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
