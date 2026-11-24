-- tests/01_schema_test.sql: kiểm tra lược đồ ngay sau run_all.sql (chưa cần dữ liệu mẫu).
-- Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu (mọi INSERT nằm trong giao dịch bị ROLLBACK).
USE CGV_Nhom4;


GO
SET NOCOUNT ON;

SET ANSI_NULLS ON;

SET QUOTED_IDENTIFIER ON; -- cần cho bảng có chỉ mục UX khi chạy bằng sqlcmd


GO
PRINT N'--- 1. Cấu trúc ---';

DECLARE @bang AS INT = (SELECT COUNT(*)
                        FROM   sys.tables
                        WHERE  schema_id = SCHEMA_ID('dbo'));

DECLARE @fk AS INT = (SELECT COUNT(*)
                      FROM   sys.foreign_keys);

DECLARE @ux AS INT = (SELECT COUNT(*)
                      FROM   sys.indexes
                      WHERE  has_filter = 1
                             AND is_unique = 1);

PRINT CASE WHEN @bang = 25 THEN N'PASS' ELSE N'FAIL' END + N' số bảng = ' + CAST (@bang AS VARCHAR) + N' (mong đợi 25)';

PRINT CASE WHEN @fk = 31 THEN N'PASS' ELSE N'FAIL' END + N' số khóa ngoại = ' + CAST (@fk AS VARCHAR) + N' (mong đợi 31)';

PRINT CASE WHEN @ux = 2 THEN N'PASS' ELSE N'FAIL' END + N' số chỉ mục UX = ' + CAST (@ux AS VARCHAR) + N' (mong đợi 2)';

-- PRINT không nhận truy vấn con, nên tính vào biến trước rồi mới in
DECLARE @fkCascade AS INT = (SELECT COUNT(*)
                             FROM   sys.foreign_keys
                             WHERE  delete_referential_action <> 0
                                    OR update_referential_action <> 0);

PRINT CASE WHEN @fkCascade = 0 THEN N'PASS' ELSE N'FAIL' END + N' mọi khóa ngoại là NO ACTION';


GO
PRINT N'--- 2. Câu hợp lệ phải chạy được ---';

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.NGUOI_DUNG (
        MaNguoiDung,
        MatKhau,
        Ten,
        NgaySinh,
        ThangSinh,
        NamSinh,
        GioiTinh,
        SDT,
        Email
    )
    VALUES                 ('T001', 'x', N'Thử', 29, 2, 2004, 'NAM', '0901234567', 't1@gmail.com'), -- 29/02/2004: năm nhuận
                           ('T002', 'x', N'Thử', 29, 2, NULL, NULL, '0901234568', 't2@gmail.com'); -- thiếu năm vẫn được
    INSERT  dbo.CHI_NHANH (
        MaChiNhanh,
        TenRap,
        DiaChi
    )
    VALUES                ('TCN1', N'Rạp thử 1', N'Địa chỉ 1'),
                          ('TCN2', N'Rạp thử 2', N'Địa chỉ 2'); -- 2 chi nhánh chưa có quản lý
    INSERT  dbo.KHUYEN_MAI (
        MaKhuyenMai,
        Ten,
        NgayBatDau,
        NgayKetThuc,
        LoaiVoucher,
        GiaTriUuDai
    )
    VALUES                 ('TKM1', N'Giảm 20%', '2026-11-01', '2026-11-30', 'PHAN_TRAM', 20);
    INSERT  dbo.KHUYEN_MAI (
        MaKhuyenMai,
        Ten,
        NgayBatDau,
        NgayKetThuc,
        ThongTinQua
    )
    VALUES                 ('TKM2', N'Thẻ quà', '2026-11-01', '2026-11-30', N'Bắp nước miễn phí');
    PRINT N'PASS các câu hợp lệ đều chạy được';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT N'FAIL câu hợp lệ bị chặn: ' + ERROR_MESSAGE();
END CATCH


GO
PRINT N'--- 3. Câu vi phạm phải bị chặn, đúng tên ràng buộc ---';

-- Mỗi khối: chạy câu sai, mong đợi lỗi chứa tên ràng buộc trong @mong
DECLARE @mong AS SYSNAME;

SET @mong = 'CK_NguoiDung_NgayHopLe'; -- 31/04 không có thật

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.NGUOI_DUNG (
        MaNguoiDung,
        MatKhau,
        Ten,
        NgaySinh,
        ThangSinh,
        NamSinh,
        SDT,
        Email
    )
    VALUES                 ('T003', 'x', N'Thử', 31, 4, 2004, '0901234569', 't3@gmail.com');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'CK_NguoiDung_SDT'; -- không bắt đầu bằng 0

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.NGUOI_DUNG (
        MaNguoiDung,
        MatKhau,
        Ten,
        SDT,
        Email
    )
    VALUES                 ('T004', 'x', N'Thử', '9901234567', 't4@gmail.com');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'UQ_NguoiDung_Email'; -- trùng email

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.NGUOI_DUNG (
        MaNguoiDung,
        MatKhau,
        Ten,
        SDT,
        Email
    )
    VALUES                 ('T005', 'x', N'Thử', '0901234570', 'trung@gmail.com'),
                           ('T006', 'x', N'Thử', '0901234571', 'trung@gmail.com');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'CK_ChiNhanh_QuanLy'; -- có ngày nhận chức mà không có người quản lý

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.CHI_NHANH (
        MaChiNhanh,
        TenRap,
        DiaChi,
        NgayNhanChuc
    )
    VALUES                ('TCN3', N'Rạp thử 3', N'Địa chỉ 3', '2026-01-01');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'CK_KhuyenMai_MotDang'; -- vừa voucher vừa thẻ quà

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.KHUYEN_MAI (
        MaKhuyenMai,
        Ten,
        NgayBatDau,
        NgayKetThuc,
        LoaiVoucher,
        GiaTriUuDai,
        ThongTinQua
    )
    VALUES                 ('TKM3', N'Sai', '2026-11-01', '2026-11-30', 'TIEN_CO_DINH', 20000, N'Bắp');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'CK_KhuyenMai_GiaTri'; -- giảm 150%

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.KHUYEN_MAI (
        MaKhuyenMai,
        Ten,
        NgayBatDau,
        NgayKetThuc,
        LoaiVoucher,
        GiaTriUuDai
    )
    VALUES                 ('TKM4', N'Sai', '2026-11-01', '2026-11-30', 'PHAN_TRAM', 150);
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH

SET @mong = 'UQ_BangGia_TieuChi'; -- hai mức giá cho cùng 4 tiêu chí

BEGIN TRY
    BEGIN TRANSACTION;
    INSERT  dbo.BANG_GIA (
        MaBangGia,
        GiaNiemYet,
        LoaiGhe,
        LoaiNgay,
        DoiTuongKhachHang,
        DinhDangChieu
    )
    VALUES               ('TBG1', 75000, 'THUONG', 'NGAY_THUONG', 'NGUOI_LON', '2D'),
                         ('TBG2', 80000, 'THUONG', 'NGAY_THUONG', 'NGUOI_LON', '2D');
    PRINT N'FAIL ' + @mong + N': không bị chặn';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK;
    PRINT CASE WHEN ERROR_MESSAGE() LIKE '%' + @mong + '%' THEN N'PASS ' ELSE N'FAIL ' END + @mong + N' – ' + ERROR_MESSAGE();
END CATCH


GO
PRINT N'--- 4. Không để lại dữ liệu ---';

DECLARE @sot AS INT = (SELECT COUNT(*)
                       FROM   dbo.NGUOI_DUNG
                       WHERE  MaNguoiDung LIKE 'T0%') + (SELECT COUNT(*)
                                                         FROM   dbo.CHI_NHANH
                                                         WHERE  MaChiNhanh LIKE 'TCN%');

PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;