-- tests/RB7b_khuyenmai_test.sql  (Người 3)
-- Kiểm trg_DonHang_KhuyenMaiConHan và trg_KhuyenMai_ThoiHan (RB7(b), mã 53101).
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

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử khuyến mãi', '0999000771', 'thukhuyenmai@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');

    INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai)
    VALUES ('TKM1', N'Còn hạn, đang dùng ở TDH2', DATEADD(DAY,  -1, @HomNay), DATEADD(DAY,  30, @HomNay), 'PHAN_TRAM', 10),
           ('TKM2', N'Đã hết hạn',               DATEADD(DAY, -60, @HomNay), DATEADD(DAY, -30, @HomNay), 'PHAN_TRAM', 10),
           ('TKM3', N'Chưa bắt đầu',             DATEADD(DAY,   5, @HomNay), DATEADD(DAY,  10, @HomNay), 'PHAN_TRAM', 10),
           ('TKM4', N'Còn hạn, chưa dùng',       DATEADD(DAY,  -1, @HomNay), DATEADD(DAY,  30, @HomNay), 'TIEN_CO_DINH', 20000);
    INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai)
    VALUES ('TKH1', 'TKM1'), ('TKH1', 'TKM2'), ('TKH1', 'TKM3'), ('TKH1', 'TKM4');

    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai)
    VALUES ('TDH1', 'TKH1', NULL),      -- chưa gắn khuyến mãi
           ('TDH2', 'TKH1', 'TKM1');    -- đang chờ, dùng TKM1
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. tạo đơn TDH3 dùng TKM4 còn hạn
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH3', 'TKH1', 'TKM4');
    PRINT N'PASS A1 tạo đơn TDH3 dùng TKM4 còn hạn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A2. gắn TKM4 còn hạn vào đơn TDH1 có sẵn
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM4' WHERE MaDonHang = 'TDH1';
    PRINT N'PASS A2 gắn TKM4 còn hạn vào đơn TDH1 có sẵn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A3. gia hạn TKM1 thêm 30 ngày (TDH2 vẫn nằm trong hạn)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.KHUYEN_MAI SET NgayKetThuc = DATEADD(DAY, 60, CAST(SYSDATETIME() AS DATE)) WHERE MaKhuyenMai = 'TKM1';
    PRINT N'PASS A3 gia hạn TKM1 thêm 30 ngày (TDH2 vẫn nằm trong hạn)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- A4. đổi hạn TKM2 (không đơn nào dùng)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.KHUYEN_MAI SET NgayKetThuc = DATEADD(DAY, -40, CAST(SYSDATETIME() AS DATE)) WHERE MaKhuyenMai = 'TKM2';
    PRINT N'PASS A4 đổi hạn TKM2 (không đơn nào dùng)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A4 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
/* =====================================================================
   B. Câu VI PHẠM phải bị chặn với đúng mã lỗi
   ===================================================================== */
PRINT N'--- B. Câu vi phạm ---';

-- B1. tạo đơn dùng TKM2 đã hết hạn → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH3', 'TKH1', 'TKM2');
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B2. tạo đơn dùng TKM3 chưa đến ngày bắt đầu → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH3', 'TKH1', 'TKM3');
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B3. gắn TKM2 hết hạn vào đơn TDH1 có sẵn → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM2' WHERE MaDonHang = 'TDH1';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B4. MỘT câu tạo 2 đơn: TKM4 hợp lệ và TKM2 hết hạn → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('TDH3', 'TKH1', 'TKM4'), ('TDH4', 'TKH1', 'TKM2');
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B5. dời ngày bắt đầu TKM1 sang ngày mai khi TDH2 (đặt hôm nay) đang dùng → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.KHUYEN_MAI SET NgayBatDau = DATEADD(DAY, 1, CAST(SYSDATETIME() AS DATE)),
                              NgayKetThuc = DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
    WHERE MaKhuyenMai = 'TKM1';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
-- B6. rút ngày kết thúc TKM1 về hôm qua khi TDH2 đang dùng → 53101
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.KHUYEN_MAI SET NgayBatDau = DATEADD(DAY, -5, CAST(SYSDATETIME() AS DATE)),
                              NgayKetThuc = DATEADD(DAY, -1, CAST(SYSDATETIME() AS DATE))
    WHERE MaKhuyenMai = 'TKM1';
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 53101 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
