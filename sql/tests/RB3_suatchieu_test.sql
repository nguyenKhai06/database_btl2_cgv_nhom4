-- tests/RB3_suatchieu_test.sql: kiểm 4 trigger RB3 (số 8–11), mã lỗi 52101.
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

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử RB3', N'Địa chỉ thử RB3');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong)
    VALUES ('TCN1', 'TP1', '2D'), ('TCN1', 'TP2', '3D'), ('TCN1', 'TP3', '2D');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử RB3 đang chiếu', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P'),
           ('TPH2', N'Phim thử RB3 sắp chiếu', 100, DATEADD(DAY, 30, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang)
    VALUES ('TPH1', '2D'), ('TPH1', '3D'), ('TPH2', '2D'), ('TPH2', 'IMAX');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @D,                        '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC2', @D,                        '19:30', '3D', 'N', 'TPH1', 'TCN1', 'TP2'),
           ('TSC9', DATEADD(DAY, -5, @HomNay), '10:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1');
END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
GO
CREATE PROCEDURE #Chay @Ten NVARCHAR(200), @Lenh NVARCHAR(MAX), @MaLoi INT = NULL, @Kiem NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Dau NVARCHAR(300) = N'DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE)),
                                         @HomNay DATE = CAST(SYSDATETIME() AS DATE); ';
    DECLARE @Dung BIT = 1;
    BEGIN TRY
        BEGIN TRAN;
        EXEC #DungDuLieu;
        SET @Lenh = @Dau + @Lenh;
        EXEC sp_executesql @Lenh;
        IF @Kiem IS NOT NULL
        BEGIN
            SET @Kiem = @Dau + N'SET @Dung = IIF(' + @Kiem + N', 1, 0);';
            EXEC sp_executesql @Kiem, N'@Dung BIT OUTPUT', @Dung OUTPUT;
        END
        ROLLBACK;
        PRINT CASE WHEN @MaLoi IS NULL AND @Dung = 1 THEN N'PASS ' ELSE N'FAIL ' END + @Ten
              + CASE WHEN @MaLoi IS NOT NULL THEN N' không bị chặn' WHEN @Dung = 0 THEN N' sai kết quả' ELSE N'' END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        PRINT CASE WHEN ERROR_NUMBER() = @MaLoi THEN N'PASS ' ELSE N'FAIL ' END + @Ten
              + N' (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
    END CATCH
END;
GO

PRINT N'--- A. trg_SuatChieu_HopLe (8) ---';
EXEC #Chay N'A1 thêm suất 2D đúng phim, đúng phòng',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''10:00'', ''2D'', ''N'', ''TPH1'', ''TCN1'', ''TP1'');',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC5'')';
EXEC #Chay N'A2 một câu INSERT 2 suất hợp lệ (2D ở TP1, 3D ở TP2)',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''13:00'', ''2D'', ''N'', ''TPH1'', ''TCN1'', ''TP1''),
              (''TSC6'', @D, ''13:00'', ''3D'', ''N'', ''TPH1'', ''TCN1'', ''TP2'');',
     NULL, N'(SELECT COUNT(*) FROM dbo.SUAT_CHIEU WHERE MaSuatChieu IN (''TSC5'', ''TSC6'')) = 2';
EXEC #Chay N'A3 sửa giờ, lồng tiếng: không xét RB3',
     N'UPDATE dbo.SUAT_CHIEU SET KhungGioChieu = ''18:00'', LongTieng = ''Y'' WHERE MaSuatChieu = ''TSC1'';';
EXEC #Chay N'A4 chuyển TSC1 sang phòng TP3 cùng loại 2D',
     N'UPDATE dbo.SUAT_CHIEU SET MaPhong = ''TP3'' WHERE MaSuatChieu = ''TSC1'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC1'' AND MaPhong = ''TP3'')';
EXEC #Chay N'B1 thêm suất trước ngày khởi chiếu của TPH2',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''10:00'', ''2D'', ''N'', ''TPH2'', ''TCN1'', ''TP1'');', 52101;
EXEC #Chay N'B2 thêm suất IMAX, phim TPH1 không có IMAX',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''10:00'', ''IMAX'', ''N'', ''TPH1'', ''TCN1'', ''TP1'');', 52101;
EXEC #Chay N'B3 thêm suất 3D vào phòng 2D',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''10:00'', ''3D'', ''N'', ''TPH1'', ''TCN1'', ''TP1'');', 52101;
EXEC #Chay N'B4 một câu INSERT 2 suất, 1 hợp lệ và 1 sai phòng',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''10:00'', ''2D'', ''N'', ''TPH1'', ''TCN1'', ''TP1''),
              (''TSC6'', @D, ''10:00'', ''2D'', ''N'', ''TPH1'', ''TCN1'', ''TP2'');', 52101;
EXEC #Chay N'B5 chuyển TSC1 (2D) sang phòng 3D',
     N'UPDATE dbo.SUAT_CHIEU SET MaPhong = ''TP2'', KhungGioChieu = ''10:00'' WHERE MaSuatChieu = ''TSC1'';', 52101;
EXEC #Chay N'B6 đổi phim của TSC1 sang TPH2 chưa khởi chiếu',
     N'UPDATE dbo.SUAT_CHIEU SET MaPhim = ''TPH2'' WHERE MaSuatChieu = ''TSC1'';', 52101;
EXEC #Chay N'B7 đổi TSC2 sang 2D trong phòng 3D',
     N'UPDATE dbo.SUAT_CHIEU SET DinhDangChieu = ''2D'' WHERE MaSuatChieu = ''TSC2'';', 52101;
EXEC #Chay N'B8 vừa sai phòng vừa chồng giờ TSC1: RB3 chạy trước nên ra 52101',
     N'INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
       VALUES (''TSC5'', @D, ''20:00'', ''3D'', ''N'', ''TPH1'', ''TCN1'', ''TP1'');', 52101;
GO

PRINT N'--- C. trg_BoPhim_NgayKhoiChieu (9) ---';
EXEC #Chay N'C1 dời ngày khởi chiếu TPH1 sớm hơn',
     N'UPDATE dbo.BO_PHIM SET NgayKhoiChieu = DATEADD(DAY, -20, @HomNay) WHERE MaPhim = ''TPH1'';';
EXEC #Chay N'C2 dời ngày khởi chiếu TPH2 (chưa có suất) ra sau',
     N'UPDATE dbo.BO_PHIM SET NgayKhoiChieu = DATEADD(DAY, 60, @HomNay) WHERE MaPhim = ''TPH2'';';
EXEC #Chay N'C3 dời TPH1 ra sau suất đã chiếu TSC9',
     N'UPDATE dbo.BO_PHIM SET NgayKhoiChieu = DATEADD(DAY, -1, @HomNay) WHERE MaPhim = ''TPH1'';', 52101;
EXEC #Chay N'C4 một câu dời cả TPH1 và TPH2 thêm 40 ngày',
     N'UPDATE dbo.BO_PHIM SET NgayKhoiChieu = DATEADD(DAY, 40, NgayKhoiChieu) WHERE MaPhim IN (''TPH1'', ''TPH2'');', 52101;
GO

PRINT N'--- D. trg_DinhDangPhim_Xoa (10) ---';
EXEC #Chay N'D1 thêm rồi xóa định dạng IMAX chưa có suất dùng',
     N'INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES (''TPH1'', ''IMAX'');
       DELETE dbo.DINH_DANG_PHIM WHERE MaPhim = ''TPH1'' AND DinhDang = ''IMAX'';';
EXEC #Chay N'D2 một câu UPDATE đổi chéo 2D và 3D của TPH1',
     N'UPDATE dbo.DINH_DANG_PHIM SET DinhDang = CASE DinhDang WHEN ''2D'' THEN ''3D'' ELSE ''2D'' END
       WHERE MaPhim = ''TPH1'';',
     NULL, N'(SELECT COUNT(*) FROM dbo.DINH_DANG_PHIM WHERE MaPhim = ''TPH1'') = 2';
EXEC #Chay N'D3 xóa 3D của TPH1 (TSC2 đang dùng)',
     N'DELETE dbo.DINH_DANG_PHIM WHERE MaPhim = ''TPH1'' AND DinhDang = ''3D'';', 52101;
EXEC #Chay N'D4 xóa mọi định dạng của TPH1',
     N'DELETE dbo.DINH_DANG_PHIM WHERE MaPhim = ''TPH1'';', 52101;
EXEC #Chay N'D5 đổi 2D của TPH1 thành IMAX',
     N'UPDATE dbo.DINH_DANG_PHIM SET DinhDang = ''IMAX'' WHERE MaPhim = ''TPH1'' AND DinhDang = ''2D'';', 52101;
GO

PRINT N'--- E. trg_PhongChieu_LoaiPhong (11) ---';
EXEC #Chay N'E1 đổi phòng trống TP3 sang IMAX',
     N'UPDATE dbo.PHONG_CHIEU SET LoaiPhong = ''IMAX'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP3'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.PHONG_CHIEU WHERE MaPhong = ''TP3'' AND MaChiNhanh = ''TCN1'' AND LoaiPhong = ''IMAX'')';
EXEC #Chay N'E2 gán lại đúng loại cũ cho TP1',
     N'UPDATE dbo.PHONG_CHIEU SET LoaiPhong = ''2D'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'';';
EXEC #Chay N'E3 đổi TP1 sang 3D khi còn suất 2D (kể cả suất đã chiếu)',
     N'UPDATE dbo.PHONG_CHIEU SET LoaiPhong = ''3D'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'';', 52101;
EXEC #Chay N'E4 một câu đổi TP2 và TP3 sang IMAX',
     N'UPDATE dbo.PHONG_CHIEU SET LoaiPhong = ''IMAX'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong IN (''TP2'', ''TP3'');', 52101;
GO

PRINT N'--- F. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.BO_PHIM   WHERE MaPhim     LIKE 'TPH%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
