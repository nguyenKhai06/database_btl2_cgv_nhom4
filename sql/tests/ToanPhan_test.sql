-- tests/ToanPhan_test.sql: kiểm trigger 17, 18 (52501) và sp_KiemTraToanPhan.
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
    VALUES ('TCN1', N'Rạp thử toàn phần 1', N'Địa chỉ thử toàn phần 1'),
           ('TCN2', N'Rạp thử toàn phần 2', N'Địa chỉ thử toàn phần 2');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong)
    VALUES ('TCN1', 'TP1', '2D'), ('TCN1', 'TP2', '2D'), ('TCN1', 'TP3', '2D'), ('TCN2', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1', 'TP1', 'A01', 'THUONG'), ('TCN1', 'TP1', 'A02', 'THUONG'), ('TCN1', 'TP2', 'A01', 'THUONG');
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

PRINT N'--- A. trg_PhongChieu_XoaCuoi (17), trg_Ghe_XoaCuoi (18): hợp lệ ---';
EXEC #Chay N'A1 xóa ghế A01 của TCN1-TP1 (còn A02)',
     N'DELETE dbo.GHE WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'' AND SoGhe = ''A01'';',
     NULL, N'(SELECT COUNT(*) FROM dbo.GHE WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'') = 1';
EXEC #Chay N'A2 xóa phòng TCN1-TP3 (TCN1 còn TP1, TP2)',
     N'DELETE dbo.PHONG_CHIEU WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP3'';',
     NULL, N'NOT EXISTS (SELECT 1 FROM dbo.PHONG_CHIEU WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP3'')';
EXEC #Chay N'A3 đổi loại mọi ghế của TP1: không xét toàn phần',
     N'UPDATE dbo.GHE SET LoaiGhe = ''VIP'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'';';
EXEC #Chay N'A4 chuyển ghế A02 từ TP1 sang TP2 (TP1 còn A01)',
     N'UPDATE dbo.GHE SET MaPhong = ''TP2'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'' AND SoGhe = ''A02'';',
     NULL, N'(SELECT COUNT(*) FROM dbo.GHE WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP2'') = 2';
GO

PRINT N'--- B. trg_PhongChieu_XoaCuoi (17), trg_Ghe_XoaCuoi (18): bị chặn ---';
EXEC #Chay N'B1 xóa phòng duy nhất TCN2-TP1',
     N'DELETE dbo.PHONG_CHIEU WHERE MaChiNhanh = ''TCN2'';', 52501;
EXEC #Chay N'B2 một câu xóa TCN1-TP3 và TCN2-TP1 (TCN2 hết phòng)',
     N'DELETE dbo.PHONG_CHIEU WHERE (MaChiNhanh = ''TCN1'' AND MaPhong = ''TP3'') OR MaChiNhanh = ''TCN2'';', 52501;
EXEC #Chay N'B3 xóa hết ghế của TCN1-TP1',
     N'DELETE dbo.GHE WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'';', 52501;
EXEC #Chay N'B4 một câu xóa hết ghế của TP1 và TP2',
     N'DELETE dbo.GHE WHERE MaChiNhanh = ''TCN1'';', 52501;
EXEC #Chay N'B5 chuyển hết ghế của TP1 sang TP3',
     N'UPDATE dbo.GHE SET MaPhong = ''TP3'' WHERE MaChiNhanh = ''TCN1'' AND MaPhong = ''TP1'';', 52501;
GO

PRINT N'--- C. sp_KiemTraToanPhan ---';
DECLARE @kq TABLE (LoaiRangBuoc NVARCHAR(100), MaDoiTuong VARCHAR(20), MoTa NVARCHAR(400));
INSERT INTO @kq EXEC dbo.sp_KiemTraToanPhan;
DECLARE @so INT = (SELECT COUNT(*) FROM @kq);
PRINT CASE WHEN @so = 0 THEN N'PASS' ELSE N'FAIL' END
      + N' C1 dữ liệu hiện có: ' + CAST(@so AS VARCHAR) + N' vi phạm (mong đợi 0)';
GO

BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN3', N'Rạp thử toàn phần 3', N'Địa chỉ thử toàn phần 3');
    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TND1', 'x', N'Người dùng thử chưa có vai trò', '0999000801', 'thutp_nd@gmail.com'),
           ('TNV1', 'x', N'Nhân viên thử chưa có ca',       '0999000802', 'thutp_nv@gmail.com'),
           ('TKH1', 'x', N'Khách thử có đơn rỗng',          '0999000803', 'thutp_kh@gmail.com');
    INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh) VALUES ('TNV1', '099999000802', 9000000, NULL, 'TCN1');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');
    INSERT dbo.CA_TRUC (MaCaTruc, NgayTruc, GioBatDau, GioKetThuc)
    VALUES ('TCA1', DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)), '08:00', '12:00');
    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai) VALUES ('TCB1', N'Combo thử chưa bán', 50000, 'DON');
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang) VALUES ('TDH1', 'TKH1');

    DECLARE @mong TABLE (LoaiRangBuoc NVARCHAR(100), MaDoiTuong VARCHAR(20));
    INSERT @mong VALUES
        (N'Chuyên biệt hóa toàn phần', 'TND1'),
        (N'Toàn phần: chi nhánh - phòng chiếu', 'TCN3'),
        (N'Toàn phần: chi nhánh - nhân viên', 'TCN2'), (N'Toàn phần: chi nhánh - nhân viên', 'TCN3'),
        (N'Quản lý chi nhánh', 'TCN1'), (N'Quản lý chi nhánh', 'TCN2'), (N'Quản lý chi nhánh', 'TCN3'),
        (N'Toàn phần: chi nhánh - combo', 'TCN1'), (N'Toàn phần: chi nhánh - combo', 'TCN2'),
        (N'Toàn phần: chi nhánh - combo', 'TCN3'),
        (N'Toàn phần: phòng chiếu - ghế', 'TCN1-TP3'), (N'Toàn phần: phòng chiếu - ghế', 'TCN2-TP1'),
        (N'Toàn phần: ca trực - đăng ký ca', 'TCA1'),
        (N'Toàn phần: nhân viên - đăng ký ca', 'TNV1'),
        (N'Toàn phần: combo - chi nhánh', 'TCB1'),
        (N'Toàn phần: đơn hàng - vé', 'TDH1');

    DECLARE @kq TABLE (LoaiRangBuoc NVARCHAR(100), MaDoiTuong VARCHAR(20), MoTa NVARCHAR(400));
    INSERT INTO @kq EXEC dbo.sp_KiemTraToanPhan;
    DELETE @kq WHERE MaDoiTuong NOT LIKE 'T%';

    DECLARE @thieu INT = (SELECT COUNT(*) FROM (SELECT LoaiRangBuoc, MaDoiTuong FROM @mong
                                                EXCEPT SELECT LoaiRangBuoc, MaDoiTuong FROM @kq) AS x);
    DECLARE @thua  INT = (SELECT COUNT(*) FROM (SELECT LoaiRangBuoc, MaDoiTuong FROM @kq
                                                EXCEPT SELECT LoaiRangBuoc, MaDoiTuong FROM @mong) AS x);
    PRINT CASE WHEN @thieu = 0 AND @thua = 0 THEN N'PASS' ELSE N'FAIL' END
          + N' C2 tạo 16 vi phạm thuộc 10 loại: thiếu ' + CAST(@thieu AS VARCHAR)
          + N', thừa ' + CAST(@thua AS VARCHAR) + N' (mong đợi 0, 0)';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL C2 lỗi khi dựng dữ liệu: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'--- D. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.CHI_NHANH  WHERE MaChiNhanh  LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.NGUOI_DUNG WHERE MaNguoiDung IN ('TND1', 'TNV1', 'TKH1'))
                 + (SELECT COUNT(*) FROM dbo.COMBO      WHERE MaCombo = 'TCB1')
                 + (SELECT COUNT(*) FROM dbo.CA_TRUC    WHERE MaCaTruc = 'TCA1');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#Chay') IS NOT NULL DROP PROCEDURE #Chay;
IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
