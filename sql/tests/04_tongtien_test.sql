-- tests/04_tongtien_test.sql: kiểm 5 trigger câu 2.2.2 tính DON_HANG.TongTien.
-- Chạy sau run_all.sql. Mỗi dòng in ra phải bắt đầu bằng PASS. Không để lại dữ liệu.
-- Kịch bản chạy nối tiếp trong MỘT giao dịch (các trigger TongTien không chặn gì): mỗi bước làm một
-- thao tác DML trong danh sách của đề, rồi so TongTien với số mong đợi tính độc lập (không đọc view).
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

BEGIN TRY
    BEGIN TRAN;

    /* ---------------- Dữ liệu thử ---------------- */
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    DECLARE @Ngay   DATE = DATEADD(DAY, 7, @HomNay);
    DECLARE @LN     VARCHAR(11) = dbo.fn_LoaiNgay(@Ngay);
    DECLARE @T      INT = dbo.fn_ThoiHanGiuCho();

    INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi) VALUES ('TCN1', N'Rạp thử tổng tiền', N'Địa chỉ thử tổng tiền');
    INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong) VALUES ('TCN1', 'TP1', '2D');
    INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
    VALUES ('TCN1','TP1','A01','THUONG'), ('TCN1','TP1','A02','THUONG'), ('TCN1','TP1','A03','THUONG'),
           ('TCN1','TP1','A04','THUONG'), ('TCN1','TP1','A05','THUONG');
    INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, Rated)
    VALUES ('TPH1', N'Phim thử tổng tiền', 120, DATEADD(DAY, -10, @HomNay), N'Tiếng Việt', 'P');
    INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang) VALUES ('TPH1', '2D');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('TSC1', @Ngay, '19:30', '2D', 'N', 'TPH1', 'TCN1', 'TP1');

    IF NOT EXISTS (SELECT 1 FROM dbo.BANG_GIA WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LN
                     AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D')
        INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
        VALUES ('TBG1', 75000, 'THUONG', @LN, 'NGUOI_LON', '2D');
    DECLARE @BG VARCHAR(10), @G INT;     -- @G = giá một vé
    SELECT @BG = MaBangGia, @G = GiaNiemYet FROM dbo.BANG_GIA
    WHERE LoaiGhe = 'THUONG' AND LoaiNgay = @LN AND DoiTuongKhachHang = 'NGUOI_LON' AND DinhDangChieu = '2D';

    INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, SDT, Email)
    VALUES ('TKH1', 'x', N'Khách thử tổng tiền', '0999000555', 'thutongtien@gmail.com');
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('TKH1');

    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai) VALUES ('TCB1', N'Combo thử 1', 50000, 'DON'), ('TCB2', N'Combo thử 2', 30000, 'DON');
    INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho) VALUES ('TCN1', 'TCB1', 100), ('TCN1', 'TCB2', 100);

    INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai)
    VALUES ('TKM1', N'Giảm 10%',    DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), 'PHAN_TRAM',    10),
           ('TKM2', N'Giảm 20.000', DATEADD(DAY, -1, @HomNay), DATEADD(DAY, 30, @HomNay), 'TIEN_CO_DINH', 20000);
    INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai) VALUES ('TKH1', 'TKM1'), ('TKH1', 'TKM2');

    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai)
    VALUES ('TDH1', 'TKH1', NULL),      -- dùng cho vé và combo
           ('TDH2', 'TKH1', NULL),      -- nhận vé chuyển từ TDH1
           ('TDH3', 'TKH1', 'TKM1'),    -- dùng cho khuyến mãi
           ('TDH4', 'TKH1', NULL);      -- sẽ được thanh toán rồi "đóng băng"

    DECLARE @tt INT, @tt2 INT, @mong INT, @mong2 INT, @S INT;

    /* ================ #3 VE ================ */
    PRINT N'--- #3 trg_Ve_TongTien ---';

    -- 1. INSERT 2 vé bằng một câu → 2 × giá vé
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE1', @G, 'TSC1', 'TCN1', 'TP1', 'A01', 'TDH1', @BG),
           ('TVE2', @G, 'TSC1', 'TCN1', 'TP1', 'A02', 'TDH1', @BG);
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong = 2 * @G;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 1. thêm 2 vé vào TDH1: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    /* ================ #4 CO_MUA_COMBO ================ */
    PRINT N'--- #4 trg_CoMuaCombo_TongTien ---';

    -- 2. INSERT combo TCB1 × 2 → + 100.000
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH1', 'TCB1', 2);
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong = 2 * @G + 100000;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 2. thêm combo TCB1 × 2: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 3. UPDATE số lượng lên 3 → + 150.000
    UPDATE dbo.CO_MUA_COMBO SET SoLuong = 3 WHERE MaDonHang = 'TDH1' AND MaCombo = 'TCB1';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong = 2 * @G + 150000;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 3. sửa số lượng combo thành 3: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    /* ================ #3 VE (tiếp) ================ */
    PRINT N'--- #3 trg_Ve_TongTien (DELETE, chuyển vé) ---';

    -- 4. DELETE 1 vé → còn 1 vé
    DELETE FROM dbo.VE WHERE MaVe = 'TVE2';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong = @G + 150000;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 4. xóa 1 vé của TDH1: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 5. UPDATE chuyển vé TVE1 từ TDH1 sang TDH2 → CẢ HAI đơn đổi tiền
    UPDATE dbo.VE SET MaDonHang = 'TDH2' WHERE MaVe = 'TVE1';
    SELECT @tt  = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong  = 150000;
    SELECT @tt2 = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH2'; SET @mong2 = @G;
    PRINT CASE WHEN @tt = @mong AND @tt2 = @mong2 THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 5. chuyển vé sang TDH2: TDH1 = ', @tt, N' (mong đợi ', @mong, N'), TDH2 = ', @tt2,
                   N' (mong đợi ', @mong2, N')');

    -- 6. DELETE combo của TDH1 → 0
    DELETE FROM dbo.CO_MUA_COMBO WHERE MaDonHang = 'TDH1';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH1'; SET @mong = 0;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 6. xóa combo của TDH1: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    /* ================ #6 KHUYEN_MAI, #5 DON_HANG.MaKhuyenMai ================ */
    PRINT N'--- #5 trg_DonHang_TongTien, #6 trg_KhuyenMai_TongTien ---';

    -- 7. TDH3 (voucher 10%) có 1 vé + combo TCB2 × 1 → S − FLOOR(S × 10%)
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE3', @G, 'TSC1', 'TCN1', 'TP1', 'A03', 'TDH3', @BG);
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH3', 'TCB2', 1);
    SET @S = @G + 30000;
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S - FLOOR(@S * 10 / 100.0);
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 7. TDH3 có voucher 10%: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 8. #6: sửa voucher TKM1 thành 20% → đơn đang dùng tự tính lại
    UPDATE dbo.KHUYEN_MAI SET GiaTriUuDai = 20 WHERE MaKhuyenMai = 'TKM1';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S - FLOOR(@S * 20 / 100.0);
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 8. sửa TKM1 thành 20%: TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 9. #5: đổi sang voucher giảm cố định 20.000
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM2' WHERE MaDonHang = 'TDH3';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S - 20000;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 9. đổi sang TKM2 (giảm 20.000): TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 10. #5: bỏ khuyến mãi (giá trị → NULL)
    UPDATE dbo.DON_HANG SET MaKhuyenMai = NULL WHERE MaDonHang = 'TDH3';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 10. bỏ khuyến mãi (→ NULL): TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    -- 11. #5: gắn lại khuyến mãi (NULL → TKM1, nay là 20%)
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'TKM1' WHERE MaDonHang = 'TDH3';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S - FLOOR(@S * 20 / 100.0);
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 11. gắn lại TKM1 (NULL → có): TongTien = ', @tt, N' (mong đợi ', @mong, N')');

    /* ================ #7 COMBO.Gia ================ */
    PRINT N'--- #7 trg_Combo_TongTien ---';

    -- 12. Sửa giá combo TCB2 30.000 → 40.000: đơn chờ TDH3 tự tính lại
    UPDATE dbo.COMBO SET Gia = 40000 WHERE MaCombo = 'TCB2';
    SET @S = @G + 40000;
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH3'; SET @mong = @S - FLOOR(@S * 20 / 100.0);
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 12. combo TCB2 lên 40.000: TongTien TDH3 = ', @tt, N' (mong đợi ', @mong, N')');

    /* ================ Đơn đã thanh toán: chốt và đóng băng ================ */
    PRINT N'--- Đơn đã thanh toán / hết hạn không tính lại ---';

    -- 13. TDH4: 1 vé + TCB1 × 1, thanh toán → TongTien chốt
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE4', @G, 'TSC1', 'TCN1', 'TP1', 'A04', 'TDH4', @BG);
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('TDH4', 'TCB1', 1);
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'TDH4';
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH4'; SET @mong = @G + 50000;
    PRINT CASE WHEN @tt = @mong THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 13. thanh toán TDH4: TongTien chốt = ', @tt, N' (mong đợi ', @mong, N')');

    -- 14. Sửa giá TCB1 50.000 → 99.000: hóa đơn đã chốt KHÔNG đổi (view thì tính theo giá mới)
    UPDATE dbo.COMBO SET Gia = 99000 WHERE MaCombo = 'TCB1';
    SELECT @tt  = TongTien FROM dbo.DON_HANG     WHERE MaDonHang = 'TDH4';
    SELECT @tt2 = TongTien FROM dbo.v_TongTienDon WHERE MaDonHang = 'TDH4';
    PRINT CASE WHEN @tt = @mong AND @tt2 = @G + 99000 THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 14. combo tăng giá sau khi thanh toán: TDH4 giữ ', @tt, N' (view tính lại ra ', @tt2, N')');

    -- 15. Đơn hết hạn: vé bị xóa nhưng TongTien không tính lại (đơn không còn ở trạng thái chờ)
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, ThoiGianDat)
    VALUES ('TDH5', 'TKH1', DATEADD(MINUTE, -(@T + 5), SYSDATETIME()));
    INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
    VALUES ('TVE5', @G, 'TSC1', 'TCN1', 'TP1', 'A05', 'TDH5', @BG);
    DECLARE @kq TABLE (SoDonHetHan INT);
    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    SELECT @tt = TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'TDH5';
    DECLARE @ttTDH5 VARCHAR(14) = (SELECT TrangThai FROM dbo.DON_HANG WHERE MaDonHang = 'TDH5');
    PRINT CASE WHEN @ttTDH5 = 'HET_HAN' AND @tt = @G THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 15. TDH5 hết hạn (', @ttTDH5, N'): TongTien giữ ', @tt, N' dù vé đã bị xóa');

    /* ================ Đối chiếu tổng thể ================ */
    -- 16. Mọi đơn đang chờ của bài test: TongTien lưu = TongTien view tính
    DECLARE @lech INT = (SELECT COUNT(*) FROM dbo.DON_HANG dh JOIN dbo.v_TongTienDon t ON t.MaDonHang = dh.MaDonHang
                         WHERE dh.MaDonHang LIKE 'TDH%' AND dh.TrangThai = 'CHO_THANH_TOAN' AND dh.TongTien <> t.TongTien);
    PRINT CASE WHEN @lech = 0 THEN N'PASS' ELSE N'FAIL' END
          + CONCAT(N' 16. mọi đơn đang chờ: TongTien khớp view (', @lech, N' đơn lệch)');

    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT N'FAIL kịch bản dừng giữa chừng: (' + CAST(ERROR_NUMBER() AS VARCHAR) + N') ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'--- Không để lại dữ liệu ---';
DECLARE @sot INT = (SELECT COUNT(*) FROM dbo.DON_HANG  WHERE MaDonHang  LIKE 'TDH%')
                 + (SELECT COUNT(*) FROM dbo.CHI_NHANH WHERE MaChiNhanh LIKE 'TCN%')
                 + (SELECT COUNT(*) FROM dbo.COMBO     WHERE MaCombo    LIKE 'TCB%');
PRINT CASE WHEN @sot = 0 THEN N'PASS sạch dữ liệu thử' ELSE N'FAIL còn sót dữ liệu thử' END;
GO
