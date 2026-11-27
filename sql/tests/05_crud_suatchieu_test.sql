-- tests/05_crud_suatchieu_test.sql: kiểm sp_SuatChieu_Them / _Sua / _Xoa (2.1).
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
    DECLARE @T      INT  = dbo.fn_ThoiHanGiuCho();

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử CRUD', N'Địa chỉ thử CRUD');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong)
    VALUES ('TCN1', 'TP1', '2D'), ('TCN1', 'TP2', '2D'), ('TCN1', 'TP3', '3D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1', 'TP1', 'A01', 'THUONG'), ('TCN1', 'TP2', 'A01', 'THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử 120 phút', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P'),
           ('TPH2', N'Phim thử sắp chiếu', 90, DATEADD(DAY, 30, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D'), ('TPH1', '3D'), ('TPH2', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @D,                       '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC2', @D,                       '14:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC3', @D,                       '10:00', '2D', 'N', 'TPH1', 'TCN1', 'TP2'),
           ('TSC4', @D,                       '22:00', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),
           ('TSC9', DATEADD(DAY, -1, @HomNay), '19:00', '2D', 'N', 'TPH1', 'TCN1', 'TP2');

    DECLARE @LoaiNgay VARCHAR(11) = dbo.fn_LoaiNgay(@D);
    IF NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay
                     AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D')
        INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
        VALUES ('TBG1', 75000, 'THUONG', @LoaiNgay, 'NGUOI_LON', '2D');
    DECLARE @MaBG VARCHAR(10), @Gia INT;
    SELECT @MaBG = MaBangGia, @Gia = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LoaiNgay AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử CRUD', '0999000555', 'thucrud@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    VALUES ('TDH1', 'TKH1', SYSDATETIME()),
           ('TDH2', 'TKH1', DATEADD(MINUTE, -(@T + 5), SYSDATETIME()));
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @Gia, 'TSC2', 'TCN1', 'TP1', 'A01', 'TDH1', @MaBG),
           ('TVE2', @Gia, 'TSC3', 'TCN1', 'TP2', 'A01', 'TDH2', @MaBG);
END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
GO
CREATE PROCEDURE #Chay @Ten NVARCHAR(200), @Lenh NVARCHAR(MAX), @MaLoi INT = NULL, @Kiem NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Dau NVARCHAR(200) = N'DECLARE @D DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE)); ';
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

PRINT N'--- A. sp_SuatChieu_Them ---';
EXEC #Chay N'A1 thêm suất 16:30 giữa TSC2 và TSC1',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''N'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC5'' AND KhungGioChieu = ''16:30'')';
EXEC #Chay N'A2 tham số có khoảng trắng, chữ thường',
     N'EXEC dbo.sp_SuatChieu_Them '' TSC6 '', '' TPH1'', ''TCN1'', ''TP3'', @D, ''19:30'', ''3d'', ''y'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC6'' AND DinhDangChieu = ''3D'' AND LongTieng = ''Y'')';
EXEC #Chay N'A3 thiếu mã phim (chuỗi rỗng)',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', '''', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''N'';', 52001;
EXEC #Chay N'A4 thiếu ngày chiếu',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', NULL, ''16:30'', ''2D'', ''N'';', 52001;
EXEC #Chay N'A5 lồng tiếng không phải Y/N',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''X'';', 52001;
EXEC #Chay N'A6 trùng mã TSC1',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC1'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''N'';', 52002;
EXEC #Chay N'A7 phim không tồn tại',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH9'', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''N'';', 52003;
EXEC #Chay N'A8 phòng không có ở chi nhánh',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP9'', @D, ''16:30'', ''2D'', ''N'';', 52004;
EXEC #Chay N'A9 chiếu trước ngày khởi chiếu',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH2'', ''TCN1'', ''TP1'', @D, ''16:30'', ''2D'', ''N'';', 52005;
EXEC #Chay N'A10 thời điểm chiếu đã qua',
     N'DECLARE @Q DATE = DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE));
       EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @Q, ''08:00'', ''2D'', ''N'';', 52005;
EXEC #Chay N'A11 phim không có định dạng IMAX',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''16:30'', ''IMAX'', ''N'';', 52006;
EXEC #Chay N'A12 suất 3D trong phòng 2D',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''16:30'', ''3D'', ''N'';', 52006;
EXEC #Chay N'A13 suất 20:00 chồng TSC1',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''20:00'', ''2D'', ''N'';', 52007;
EXEC #Chay N'A14 cùng giờ bắt đầu với TSC1 (52007, không phải 2627)',
     N'EXEC dbo.sp_SuatChieu_Them ''TSC5'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''19:30'', ''2D'', ''N'';', 52007;
GO

PRINT N'--- B. sp_SuatChieu_Sua ---';
EXEC #Chay N'B1 dời TSC1 sang 19:45 (không tính chồng với chính nó)',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC1'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''19:45'', ''2D'', ''N'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC1'' AND KhungGioChieu = ''19:45'')';
EXEC #Chay N'B2 chuyển TSC1 sang phòng TP2',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC1'', ''TPH1'', ''TCN1'', ''TP2'', @D, ''19:30'', ''2D'', ''N'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC1'' AND MaPhong = ''TP2'')';
EXEC #Chay N'B3 TSC2 có vé giữ chỗ: chỉ đổi lồng tiếng',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC2'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''14:00'', ''2D'', ''Y'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC2'' AND LongTieng = ''Y'')';
EXEC #Chay N'B4 TSC2 có vé: gửi lại y nguyên',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC2'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''14:00'', ''2D'', ''N'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC2'' AND KhungGioChieu = ''14:00'')';
EXEC #Chay N'B5 TSC2 có vé giữ chỗ: đổi giờ',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC2'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''14:30'', ''2D'', ''N'';', 52010;
EXEC #Chay N'B6 TSC3 chỉ có vé của đơn quá hạn: đổi giờ được',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC3'', ''TPH1'', ''TCN1'', ''TP2'', @D, ''11:00'', ''2D'', ''N'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC3'' AND KhungGioChieu = ''11:00'')
             AND NOT EXISTS (SELECT 1 FROM dbo.VE WHERE MaVe = ''TVE2'')';
EXEC #Chay N'B7 dời TSC4 sang 20:30 chồng TSC1',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC4'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''20:30'', ''2D'', ''N'';', 52007;
EXEC #Chay N'B8 sửa suất đã chiếu TSC9',
     N'DECLARE @Q DATE = DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE));
       EXEC dbo.sp_SuatChieu_Sua ''TSC9'', ''TPH1'', ''TCN1'', ''TP2'', @Q, ''19:00'', ''2D'', ''Y'';', 52009;
EXEC #Chay N'B9 suất không tồn tại',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC99'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''08:00'', ''2D'', ''N'';', 52008;
EXEC #Chay N'B10 dời TSC1 về quá khứ',
     N'DECLARE @Q DATE = DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE));
       EXEC dbo.sp_SuatChieu_Sua ''TSC1'', ''TPH1'', ''TCN1'', ''TP1'', @Q, ''08:00'', ''2D'', ''N'';', 52005;
EXEC #Chay N'B11 thiếu giờ chiếu',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC1'', ''TPH1'', ''TCN1'', ''TP1'', @D, NULL, ''2D'', ''N'';', 52001;
EXEC #Chay N'B12 đổi TSC1 sang 3D trong phòng 2D',
     N'EXEC dbo.sp_SuatChieu_Sua ''TSC1'', ''TPH1'', ''TCN1'', ''TP1'', @D, ''19:30'', ''3D'', ''N'';', 52006;
GO

PRINT N'--- C. sp_SuatChieu_Xoa ---';
EXEC #Chay N'C1 xóa TSC1 chưa có vé',
     N'EXEC dbo.sp_SuatChieu_Xoa ''TSC1'';',
     NULL, N'NOT EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC1'')';
EXEC #Chay N'C2 xóa TSC2 có vé giữ chỗ',
     N'EXEC dbo.sp_SuatChieu_Xoa ''TSC2'';', 52011;
EXEC #Chay N'C3 xóa TSC3 chỉ có vé của đơn quá hạn',
     N'EXEC dbo.sp_SuatChieu_Xoa ''TSC3'';',
     NULL, N'NOT EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = ''TSC3'')';
EXEC #Chay N'C4 xóa suất đã chiếu TSC9',
     N'EXEC dbo.sp_SuatChieu_Xoa ''TSC9'';', 52009;
EXEC #Chay N'C5 xóa suất không tồn tại',
     N'EXEC dbo.sp_SuatChieu_Xoa ''TSC99'';', 52008;
EXEC #Chay N'C6 thiếu mã suất',
     N'EXEC dbo.sp_SuatChieu_Xoa ''  '';', 52001;
GO

PRINT N'--- D. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH  WHERE MaChiNhanh  LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.BO_PHIM    WHERE MaPhim      LIKE 'TPH%')
                 + (SELECT COUNT(*) FROM dbo.NGUOI_DUNG WHERE MaNguoiDung LIKE 'TKH%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
