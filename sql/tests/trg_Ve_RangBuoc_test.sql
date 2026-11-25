-- tests/trg_Ve_RangBuoc_test.sql: kiểm trigger ràng buộc của VE (RB1, RB5, RB8, RB9, 51006).
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
-- Mỗi ca tự dựng dữ liệu bằng #DungDuLieu vì trigger chặn sẽ ROLLBACK cả giao dịch.
-- Bảng giá lấy theo tiêu chí (dòng có sẵn trong dữ liệu mẫu, nếu chưa có thì tạo TBGx),
-- nên test chạy được cả khi CSDL đã có hoặc chưa có dữ liệu mẫu.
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
    DECLARE @Ngay   DATE = DATEADD(DAY, 7, @HomNay);                       -- ngày chiếu của TSC1
    DECLARE @LN     VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay);                  -- loại ngày đúng của TSC1
    -- Loại ngày SAI: tính bằng phép tính số (cùng công thức fn_LoaiNgay) chứ không so chuỗi.
    -- Thủ tục tạm (#) nằm trong tempdb, chuỗi viết trong nó mang collation của máy chủ, khác
    -- collation Vietnamese_CI_AS của CSDL; so biến với chuỗi ở đây sẽ báo lỗi 468.
    DECLARE @LNSai  VARCHAR(11) = CASE WHEN DATEDIFF(DAY, '19000101', @Ngay) % 7 IN (5, 6)
                                       THEN 'NGAY_THUONG' ELSE 'CUOI_TUAN' END;

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử vé', N'Địa chỉ thử vé');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG'),
           ('TCN1','TP1','A04','THUONG'), ('TCN1','TP1','C01','VIP');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử vé', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @Ngay,                     '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),   -- suất chính
           ('TSC2', DATEADD(DAY, 1, @Ngay),    '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1'),   -- suất khác (RB1)
           ('TSC0', DATEADD(DAY, -1, @HomNay), '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1');   -- suất đã chiếu hôm qua (RB9)

    -- Bảng giá cần dùng: thêm dòng TBGx nếu dữ liệu mẫu chưa có tổ hợp đó.
    -- Viết từng câu riêng (không gom vào một khối VALUES) để không trộn biến với chuỗi (lỗi 468).
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)   -- đúng, ghế thường
    SELECT 'TBG1', 75000, 'THUONG', @LN, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LN
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)   -- đúng, ghế VIP
    SELECT 'TBG2', 90000, 'VIP', @LN, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'VIP' AND b.LoaiNgay = @LN
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)   -- sai định dạng
    SELECT 'TBG3', 95000, 'THUONG', @LN, 'NGUOI_LON', '3D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LN
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '3D');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)   -- sai loại ngày
    SELECT 'TBG4', 85000, 'THUONG', @LNSai, 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = @LNSai
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');
    INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)   -- ngày lễ
    SELECT 'TBG5', 95000, 'THUONG', 'NGAY_LE', 'NGUOI_LON', '2D'
    WHERE NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA b WHERE b.LoaiGhe = 'THUONG' AND b.LoaiNgay = 'NGAY_LE'
                        AND b.DoiTuongKhachHang = 'NGUOI_LON' AND b.DinhDangChieu = '2D');

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử vé', '0999000444', 'thuve@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');

    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang)
    VALUES ('TDH1', 'TKH1'),    -- đơn rỗng, dùng để thêm vé thử
           ('TDH2', 'TKH1'),    -- đã có 1 vé suất TSC1
           ('TDH3', 'TKH1');    -- có 1 vé, các ca sẽ thanh toán đơn này

    -- 2 vé hợp lệ (ghế thường, đúng bảng giá) cho TDH2, TDH3
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT v.MaVe, bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', v.SoGhe, v.MaDonHang, bg.MaBangGia
    FROM (VALUES ('TVE1', 'A01', 'TDH2'), ('TVE2', 'A02', 'TDH3')) AS v (MaVe, SoGhe, MaDonHang)
    CROSS JOIN dbo.BANG_GIA AS bg
    WHERE bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = @LN AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';
END;
GO

/* =====================================================================
   A. Câu HỢP LỆ
   ===================================================================== */
PRINT N'--- A. Câu hợp lệ ---';

-- A1. Một câu INSERT 2 vé cùng suất vào đơn rỗng: ghế thường giá thường, ghế VIP giá VIP
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT v.MaVe, bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', v.SoGhe, 'TDH1', bg.MaBangGia
    FROM (VALUES ('TVE7', 'A03', 'THUONG'), ('TVE8', 'C01', 'VIP')) AS v (MaVe, SoGhe, LoaiGhe)
    JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = 'TSC1'
    JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = v.LoaiGhe AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                             AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';
    DECLARE @n INT = (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang = 'TDH1');
    PRINT CASE WHEN @n = 2 THEN N'PASS' ELSE N'FAIL' END + N' A1 thêm 2 vé (thường + VIP) một lúc: ' + CAST(@n AS VARCHAR) + N'/2';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A1 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A2. Bảng giá NGAY_LE được chấp nhận (ngày lễ không lưu trong CSDL nên không kiểm)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH1', bg.MaBangGia
    FROM dbo.BANG_GIA bg
    WHERE bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = 'NGAY_LE' AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';
    PRINT N'PASS A2 vé dùng bảng giá ngày lễ được chấp nhận';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A2 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A3. Thanh toán đơn: trg_DonHang_TrangThai gán giờ in vé, trigger VE KHÔNG được chặn
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    DECLARE @in DATETIME2(0) = (SELECT ThoiGianInVe FROM dbo.VE WHERE MaVe = 'TVE2');
    PRINT CASE WHEN @in IS NOT NULL THEN N'PASS' ELSE N'FAIL' END
          + N' A3 thanh toán TDH3: vé có giờ in vé ' + ISNULL(CONVERT(VARCHAR(19), @in, 120), N'(rỗng)');
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL A3 bị chặn: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- A4. Đổi ghế của vé thuộc đơn đang chờ
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.VE SET SoGhe = 'A04' WHERE MaVe = 'TVE1';
    PRINT N'PASS A4 đổi ghế A01 → A04 của vé thuộc đơn đang chờ';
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

-- B1. RB1: thêm vé suất TSC2 vào đơn TDH2 đã có vé suất TSC1 → 51001
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE9', bg.GiaNiemYet, 'TSC2', 'TCN1', 'TP1', 'A01', 'TDH2', bg.MaBangGia
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D'
    WHERE sc.MaSuatChieu = 'TSC2';
    PRINT N'FAIL B1 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51001 THEN N'PASS' ELSE N'FAIL' END
          + N' B1 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B2. RB1: MỘT câu INSERT 2 vé khác suất vào cùng đơn rỗng → 51001
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT v.MaVe, bg.GiaNiemYet, v.MaSuatChieu, 'TCN1', 'TP1', 'A03', 'TDH1', bg.MaBangGia
    FROM (VALUES ('TVE7', 'TSC1'), ('TVE8', 'TSC2')) AS v (MaVe, MaSuatChieu)
    JOIN dbo.SUAT_CHIEU sc ON sc.MaSuatChieu = v.MaSuatChieu
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D';
    PRINT N'FAIL B2 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51001 THEN N'PASS' ELSE N'FAIL' END
          + N' B2 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B3. RB5: ghế VIP C01 nhưng dùng bảng giá ghế THƯỜNG → 51002 (lệch loại ghế)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', 'C01', 'TDH1', bg.MaBangGia
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D'
    WHERE sc.MaSuatChieu = 'TSC1';
    PRINT N'FAIL B3 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51002 THEN N'PASS' ELSE N'FAIL' END
          + N' B3 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B4. RB5: suất 2D nhưng dùng bảng giá 3D → 51002 (lệch định dạng)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH1', bg.MaBangGia
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '3D'
    WHERE sc.MaSuatChieu = 'TSC1';
    PRINT N'FAIL B4 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51002 THEN N'PASS' ELSE N'FAIL' END
          + N' B4 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B5. RB5: dùng bảng giá sai loại ngày (cuối tuần ↔ ngày thường) → 51002 (lệch loại ngày)
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', bg.GiaNiemYet, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH1', bg.MaBangGia
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG'
                        AND bg.LoaiNgay = IIF(dbo.fn_LoaiNgay(sc.NgayChieu) = 'CUOI_TUAN', 'NGAY_THUONG', 'CUOI_TUAN')
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D'
    WHERE sc.MaSuatChieu = 'TSC1';
    PRINT N'FAIL B5 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51002 THEN N'PASS' ELSE N'FAIL' END
          + N' B5 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B6. RB5: đúng bảng giá nhưng GiaVe ghi khác giá niêm yết → 51003
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.VE SET GiaVe = GiaVe - 10000 WHERE MaVe = 'TVE1';
    PRINT N'FAIL B6 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51003 THEN N'PASS' ELSE N'FAIL' END
          + N' B6 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B7. RB8: thêm vé có sẵn giờ in vé vào đơn chưa thanh toán → 51004
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, ThoiGianInVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', SYSDATETIME(), GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, 'A03', 'TDH1', MaBangGia
    FROM dbo.VE WHERE MaVe = 'TVE1';
    PRINT N'FAIL B7 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51004 THEN N'PASS' ELSE N'FAIL' END
          + N' B7 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B8. RB8: đơn đã thanh toán, sửa giờ in vé ra ngoài T phút sau giờ đặt → 51004
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    UPDATE dbo.VE SET ThoiGianInVe = DATEADD(DAY, 1, ThoiGianInVe) WHERE MaVe = 'TVE2';
    PRINT N'FAIL B8 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51004 THEN N'PASS' ELSE N'FAIL' END
          + N' B8 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B9. RB9: thêm vé của suất đã chiếu hôm qua (đơn đặt hôm nay) → 51005
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', bg.GiaNiemYet, 'TSC0', 'TCN1', 'TP1', 'A03', 'TDH1', bg.MaBangGia
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BANG_GIA bg ON bg.LoaiGhe = 'THUONG' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
                        AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.DinhDangChieu = '2D'
    WHERE sc.MaSuatChieu = 'TSC0';
    PRINT N'FAIL B9 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51005 THEN N'PASS' ELSE N'FAIL' END
          + N' B9 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B10. Thêm vé vào đơn đã thanh toán → 51006
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    SELECT 'TVE7', GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, 'A03', 'TDH3', MaBangGia FROM dbo.VE WHERE MaVe = 'TVE1';
    PRINT N'FAIL B10 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51006 THEN N'PASS' ELSE N'FAIL' END
          + N' B10 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

-- B11. Đổi ghế của vé thuộc đơn đã thanh toán → 51006
BEGIN TRY
    BEGIN TRAN;
    EXEC #DungDuLieu;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'THE' WHERE MaDonHang = 'TDH3';
    UPDATE dbo.VE SET SoGhe = 'A04' WHERE MaVe = 'TVE2';
    PRINT N'FAIL B11 không bị chặn'; ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT CASE WHEN ERROR_NUMBER() = 51006 THEN N'PASS' ELSE N'FAIL' END
          + N' B11 (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

/* ===================================================================== */
PRINT N'--- C. Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.DON_HANG  WHERE MaDonHang  LIKE 'TDH%')
                 + (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.BANG_GIA  WHERE MaBangGia  LIKE 'TBG%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO

IF OBJECT_ID('tempdb..#DungDuLieu') IS NOT NULL DROP PROCEDURE #DungDuLieu;
GO
