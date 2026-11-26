-- tests/RB13_catruc_test.sql  (Người 3)
-- Kiểm trg_DangKyCa_KhongTrung và trg_CaTruc_KhongTrung (RB13, mã 53301).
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
    DECLARE @Ngay DATE = DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE));

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử ca trực', N'Địa chỉ thử ca trực');
    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TNV1', 'x', N'Nhân viên thử 1', '0999000991', 'thuca1@gmail.com'),
           ('TNV2', 'x', N'Nhân viên thử 2', '0999000992', 'thuca2@gmail.com'),
           ('TNV3', 'x', N'Nhân viên thử 3', '0999000993', 'thuca3@gmail.com');
    INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
    VALUES ('TNV1', '099999000991', 8000000, NULL, 'TCN1'),
           ('TNV2', '099999000992', 8000000, NULL, 'TCN1'),
           ('TNV3', '099999000993', 8000000, NULL, 'TCN1');

    -- TCA1 08–14 và TCA2 13–19 giao nhau; TCA3 14–20 chỉ kề TCA1; TCA4 ở ngày hôm sau
    INSERT dbo.CA_TRUC (MaCaTruc, NgayTruc, GioBatDau, GioKetThuc)
    VALUES ('TCA1', @Ngay,                  '08:00', '14:00'),
           ('TCA2', @Ngay,                  '13:00', '19:00'),
           ('TCA3', @Ngay,                  '14:00', '20:00'),
           ('TCA4', DATEADD(DAY, 1, @Ngay), '08:00', '14:00');
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien)
    VALUES ('TCA1', 'TNV1'), ('TCA3', 'TNV1'),     -- hai ca kề nhau: hợp lệ
           ('TCA2', 'TNV2');
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. TNV1 đăng ký thêm TCA4 (khác ngày)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('TCA4', 'TNV1');
    PRINT N'PASS A1 TNV1 đăng ký thêm TCA4 (khác ngày)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A2. MỘT câu cho TNV3 đăng ký TCA1 và TCA3 (kề nhau 14:00)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('TCA1', 'TNV3'), ('TCA3', 'TNV3');
    PRINT N'PASS A2 MỘT câu cho TNV3 đăng ký TCA1 và TCA3 (kề nhau 14:00)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A3. dời TCA3 sang 15:00–21:00 (TNV1 vẫn không trùng)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.CA_TRUC SET GioBatDau = '15:00', GioKetThuc = '21:00' WHERE MaCaTruc = 'TCA3';
    PRINT N'PASS A3 dời TCA3 sang 15:00–21:00 (TNV1 vẫn không trùng)';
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

-- B1. TNV1 đăng ký TCA2 giao với TCA1 → 53301
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('TCA2', 'TNV1');
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53301 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B2. MỘT câu cho TNV3 đăng ký TCA1 và TCA2 giao nhau → 53301
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('TCA1', 'TNV3'), ('TCA2', 'TNV3');
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53301 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B3. chuyển đăng ký TCA3 của TNV1 sang TCA2 → 53301
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DANG_KY_CA SET MaCaTruc = 'TCA2' WHERE MaCaTruc = 'TCA3' AND MaNhanVien = 'TNV1';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53301 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B4. sửa giờ TCA3 thành 12:00–20:00, TNV1 bị trùng TCA1 → 53301
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.CA_TRUC SET GioBatDau = '12:00' WHERE MaCaTruc = 'TCA3';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53301 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B5. TNV1 có TCA4, dời TCA4 về cùng ngày với TCA1 → 53301
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('TCA4', 'TNV1');
    UPDATE dbo.CA_TRUC SET NgayTruc = (SELECT NgayTruc FROM dbo.CA_TRUC WHERE MaCaTruc = 'TCA1')
    WHERE MaCaTruc = 'TCA4';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53301 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
