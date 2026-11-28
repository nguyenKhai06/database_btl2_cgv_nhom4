-- tests/RB12_nhanvien_test.sql: kiểm trigger 14, 15 (RB12, 52301, 52302) và 16 (rời nhau, 52401).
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
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi)
    VALUES ('TCN1', N'Rạp thử RB12 1', N'Địa chỉ thử RB12 1'), ('TCN2', N'Rạp thử RB12 2', N'Địa chỉ thử RB12 2'),
           ('TCN3', N'Rạp thử RB12 3', N'Địa chỉ thử RB12 3'), ('TCN9', N'Rạp thử RB12 9', N'Địa chỉ thử RB12 9');
    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TNV1',  'x', N'Nhân viên thử 1',  '0999000701', 'thurb12_1@gmail.com'),
           ('TNV2',  'x', N'Nhân viên thử 2',  '0999000702', 'thurb12_2@gmail.com'),
           ('TNV3',  'x', N'Nhân viên thử 3',  '0999000703', 'thurb12_3@gmail.com'),
           ('TNV4',  'x', N'Nhân viên thử 4',  '0999000704', 'thurb12_4@gmail.com'),
           ('TNV5',  'x', N'Nhân viên thử 5',  '0999000705', 'thurb12_5@gmail.com'),
           ('TNV6',  'x', N'Người thử 6',      '0999000706', 'thurb12_6@gmail.com'),
           ('TNV7',  'x', N'Người thử 7',      '0999000707', 'thurb12_7@gmail.com'),
           ('TNV8',  'x', N'Nhân viên thử 8',  '0999000708', 'thurb12_8@gmail.com'),
           ('TNV9',  'x', N'Nhân viên thử 9',  '0999000709', 'thurb12_9@gmail.com'),
           ('TNV10', 'x', N'Nhân viên thử 10', '0999000710', 'thurb12_10@gmail.com'),
           ('TKH1',  'x', N'Khách thử RB12',   '0999000711', 'thurb12_kh@gmail.com');
    INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
    VALUES ('TNV1',  '099999000701', 20000000, NULL, 'TCN1'),
           ('TNV4',  '099999000704', 20000000, NULL, 'TCN2'),
           ('TNV8',  '099999000708', 20000000, NULL, 'TCN3'),
           ('TNV9',  '099999000709',  9000000, NULL, 'TCN9'),
           ('TNV10', '099999000710',  9000000, NULL, 'TCN9');
    UPDATE dbo.CHI_NHANH
    SET MaNVQuanLy = CASE MaChiNhanh WHEN 'TCN1' THEN 'TNV1' WHEN 'TCN2' THEN 'TNV4' ELSE 'TNV8' END,
        NgayNhanChuc = '2025-01-01'
    WHERE MaChiNhanh IN ('TCN1', 'TCN2', 'TCN3');
    INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
    VALUES ('TNV2', '099999000702', 12000000, 'TNV1', 'TCN1'),
           ('TNV5', '099999000705',  9000000, 'TNV4', 'TCN2');
    INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
    VALUES ('TNV3', '099999000703',  9000000, 'TNV2', 'TCN1');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
GO
CREATE PROCEDURE #Chay @Ten NVARCHAR(200), @Lenh NVARCHAR(MAX), @MaLoi INT = NULL, @Kiem NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Dung BIT = 1;
    BEGIN TRY
        BEGIN TRAN;
        EXEC #DungDuLieu;
        EXEC sp_executesql @Lenh;
        IF @Kiem IS NOT NULL
        BEGIN
            SET @Kiem = N'SET @Dung = IIF(' + @Kiem + N', 1, 0);';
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

PRINT N'--- A. trg_NhanVien_PhanCap (14): hợp lệ ---';
EXEC #Chay N'A0 dựng dữ liệu theo thứ tự nạp (nhân viên chưa có cấp trên khi chi nhánh chưa có quản lý)', N'DECLARE @x INT;';
EXEC #Chay N'A1 thêm TNV6 ở TCN1, cấp trên TNV2',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES (''TNV6'', ''099999000706'', 9000000, ''TNV2'', ''TCN1'');';
EXEC #Chay N'A2 một câu thêm TNV6 (cấp trên TNV1) và TNV7 (cấp trên TNV6)',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
       VALUES (''TNV6'', ''099999000706'', 9000000, ''TNV1'', ''TCN1''), (''TNV7'', ''099999000707'', 9000000, ''TNV6'', ''TCN1'');';
EXEC #Chay N'A3 sửa lương: không xét RB12',
     N'UPDATE dbo.NHAN_VIEN SET Luong = Luong + 500000 WHERE MaNhanVien = ''TNV2'';';
EXEC #Chay N'A4 đổi cấp trên của TNV3 thành TNV1',
     N'UPDATE dbo.NHAN_VIEN SET MaQuanLy = ''TNV1'' WHERE MaNhanVien = ''TNV3'';';
EXEC #Chay N'A5 chuyển TNV5 sang TCN1, cấp trên TNV1',
     N'UPDATE dbo.NHAN_VIEN SET MaChiNhanh = ''TCN1'', MaQuanLy = ''TNV1'' WHERE MaNhanVien = ''TNV5'';';
EXEC #Chay N'A6 thêm TNV6 không có cấp trên ở TCN9 (chi nhánh chưa có quản lý)',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES (''TNV6'', ''099999000706'', 9000000, NULL, ''TCN9'');';
GO

PRINT N'--- B. trg_NhanVien_PhanCap (14): bị chặn ---';
EXEC #Chay N'B1 thêm TNV6 ở TCN1 nhưng cấp trên TNV4 ở TCN2',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES (''TNV6'', ''099999000706'', 9000000, ''TNV4'', ''TCN1'');', 52301;
EXEC #Chay N'B2 TNV1 nhận cấp trên TNV3 (TNV3 → TNV2 → TNV1)',
     N'UPDATE dbo.NHAN_VIEN SET MaQuanLy = ''TNV3'' WHERE MaNhanVien = ''TNV1'';', 52301;
EXEC #Chay N'B3 một câu thêm TNV6, TNV7 làm cấp trên của nhau',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
       VALUES (''TNV6'', ''099999000706'', 9000000, ''TNV7'', ''TCN1''), (''TNV7'', ''099999000707'', 9000000, ''TNV6'', ''TCN1'');', 52301;
EXEC #Chay N'B4 chuyển TNV2 sang TCN2, bỏ lại cấp dưới TNV3 ở TCN1',
     N'UPDATE dbo.NHAN_VIEN SET MaChiNhanh = ''TCN2'', MaQuanLy = ''TNV4'' WHERE MaNhanVien = ''TNV2'';', 52301;
EXEC #Chay N'B5 chuyển quản lý TCN3 (TNV8) sang làm ở TCN1',
     N'UPDATE dbo.NHAN_VIEN SET MaChiNhanh = ''TCN1'', MaQuanLy = ''TNV1'' WHERE MaNhanVien = ''TNV8'';', 52301;
EXEC #Chay N'B6 bỏ cấp trên của TNV3 (không phải quản lý)',
     N'UPDATE dbo.NHAN_VIEN SET MaQuanLy = NULL WHERE MaNhanVien = ''TNV3'';', 52301;
EXEC #Chay N'B7 thêm TNV6 ở TCN1 không có cấp trên',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES (''TNV6'', ''099999000706'', 9000000, NULL, ''TCN1'');', 52301;
EXEC #Chay N'B8 khách hàng TKH1 được thêm làm nhân viên',
     N'INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES (''TKH1'', ''099999000711'', 9000000, ''TNV1'', ''TCN1'');', 52401;
GO

PRINT N'--- C. trg_ChiNhanh_QuanLy (15) ---';
EXEC #Chay N'C1 đổi quản lý TCN1 từ TNV1 sang TNV3: TNV3 hết cấp trên, TNV1 nhận TNV3, TNV2 giữ TNV1',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = ''TNV3'', NgayNhanChuc = CAST(SYSDATETIME() AS DATE) WHERE MaChiNhanh = ''TCN1'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaNhanVien = ''TNV3'' AND MaQuanLy IS NULL)
             AND EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaNhanVien = ''TNV1'' AND MaQuanLy = ''TNV3'')
             AND EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaNhanVien = ''TNV2'' AND MaQuanLy = ''TNV1'')';
EXEC #Chay N'C2 TCN9 lần đầu có quản lý TNV9: TNV10 đang không có cấp trên nhận TNV9',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = ''TNV9'', NgayNhanChuc = CAST(SYSDATETIME() AS DATE) WHERE MaChiNhanh = ''TCN9'';',
     NULL, N'EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaNhanVien = ''TNV9'' AND MaQuanLy IS NULL)
             AND EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaNhanVien = ''TNV10'' AND MaQuanLy = ''TNV9'')';
EXEC #Chay N'C3 bỏ quản lý của TCN2',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = NULL, NgayNhanChuc = NULL WHERE MaChiNhanh = ''TCN2'';';
EXEC #Chay N'C4 một câu đổi quản lý TCN1 sang TNV2 và TCN2 sang TNV5',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = IIF(MaChiNhanh = ''TCN1'', ''TNV2'', ''TNV5''), NgayNhanChuc = CAST(SYSDATETIME() AS DATE)
       WHERE MaChiNhanh IN (''TCN1'', ''TCN2'');',
     NULL, N'(SELECT COUNT(*) FROM dbo.NHAN_VIEN
              WHERE (MaNhanVien IN (''TNV2'', ''TNV5'') AND MaQuanLy IS NULL)
                 OR (MaNhanVien = ''TNV1'' AND MaQuanLy = ''TNV2'')
                 OR (MaNhanVien = ''TNV4'' AND MaQuanLy = ''TNV5'')) = 4';
EXEC #Chay N'C5 quản lý TCN1 là TNV5 đang làm ở TCN2',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = ''TNV5'' WHERE MaChiNhanh = ''TCN1'';', 52302;
EXEC #Chay N'C6 một câu đổi 2 chi nhánh, TCN2 nhận TNV2 đang làm ở TCN1',
     N'UPDATE dbo.CHI_NHANH SET MaNVQuanLy = IIF(MaChiNhanh = ''TCN1'', ''TNV3'', ''TNV2''), NgayNhanChuc = CAST(SYSDATETIME() AS DATE)
       WHERE MaChiNhanh IN (''TCN1'', ''TCN2'');', 52302;
GO

PRINT N'--- D. trg_KhachHang_RoiNhau (16) ---';
EXEC #Chay N'D1 TNV6 (chưa là nhân viên) đăng ký làm khách hàng',
     N'INSERT dbo.KHACH_HANG (MaKhachHang) VALUES (''TNV6'');';
EXEC #Chay N'D2 nhân viên TNV1 đăng ký làm khách hàng',
     N'INSERT dbo.KHACH_HANG (MaKhachHang) VALUES (''TNV1'');', 52401;
EXEC #Chay N'D3 một câu thêm TNV6 và nhân viên TNV2 làm khách hàng',
     N'INSERT dbo.KHACH_HANG (MaKhachHang) VALUES (''TNV6''), (''TNV2'');', 52401;
GO

PRINT N'--- E. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH  WHERE MaChiNhanh  LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.NGUOI_DUNG WHERE MaNguoiDung LIKE 'TNV%' OR MaNguoiDung LIKE 'TKH%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
