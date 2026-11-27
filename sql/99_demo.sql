-- 99_demo.sql  (Người 3)
-- Câu lệnh demo khi báo cáo: mỗi trigger, thủ tục, hàm có một câu chạy được và một câu bị chặn.
--
-- CÁCH DÙNG
--   1. Ngay trước buổi demo chạy lại run_all.sql (suất sắp chiếu SC0012–SC0020 tính theo ngày nạp seed).
--   2. Mở file này trong SSMS, chạy PHẦN 0 trước (tạo hai thủ tục tạm #ThemVe, #InKetQua cho cửa sổ này).
--   3. Bôi đen một khối, từ dòng PRINT N'=== ...' tới GO, rồi F5. Hoặc chạy cả file.
--   Tab Messages in "→ Chạy được" hoặc "→ Chặn đúng, lỗi <mã>: <thông báo>".
--   Mọi khối đều BEGIN TRAN … ROLLBACK nên chạy lại bao nhiêu lần cũng không đổi dữ liệu mẫu.
--   Đơn tạo khi demo dùng mã DM001…, vé VM001… (không trùng dữ liệu mẫu).
--
-- MỤC LỤC
--   Phần 0. Chuẩn bị
--   Phần 1. Câu 1.1   ràng buộc ngữ nghĩa
--   Phần 2. Câu 2.1   sp_SuatChieu_Them / _Sua / _Xoa
--   Phần 3. Câu 2.2.1 trigger RB4 không chồng giờ
--   Phần 4. Câu 2.2.2 trigger tính TongTien
--   Phần 5. Câu 2.3   sp_TraCuuSuatChieu, sp_ThongKeDoanhThuPhim
--   Phần 6. Câu 2.4   fn_HangThanhVien, fn_GoiYGheLienTiep
-- Khối ghi "(Người 2)" chỉ chặn đúng khi trigger/thủ tục đó của Người 2 đã xong.
USE CGV_Nhom4;
GO
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 0. Chuẩn bị ########';
GO
-- #ThemVe: thêm một vé, giá lấy đúng từ BANG_GIA (người lớn). @Gia: ép giá sai để demo RB5.
IF OBJECT_ID('tempdb..#ThemVe') IS NOT NULL DROP PROCEDURE #ThemVe;
GO
CREATE PROCEDURE #ThemVe @MaVe VARCHAR(10), @MaDon VARCHAR(10), @MaSuat VARCHAR(10), @SoGhe VARCHAR(4), @Gia INT = NULL
AS
INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
SELECT @MaVe, ISNULL(@Gia, bg.GiaNiemYet), sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong, g.SoGhe, @MaDon, bg.MaBangGia
FROM dbo.SUAT_CHIEU AS sc
JOIN dbo.GHE        AS g  ON g.MaChiNhanh = sc.MaChiNhanh AND g.MaPhong = sc.MaPhong AND g.SoGhe = @SoGhe
JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = g.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
                         AND bg.DoiTuongKhachHang = 'NGUOI_LON' AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu)
WHERE sc.MaSuatChieu = @MaSuat;
GO
-- #InKetQua: gọi trong CATCH, in lỗi vừa xảy ra và so với mã mong đợi (NULL = lẽ ra phải chạy được)
IF OBJECT_ID('tempdb..#InKetQua') IS NOT NULL DROP PROCEDURE #InKetQua;
GO
CREATE PROCEDURE #InKetQua @MaMongDoi INT
AS
PRINT CONCAT(N'   → ', CASE WHEN @MaMongDoi IS NULL         THEN N'BỊ CHẶN NGOÀI DỰ KIẾN'
                            WHEN ERROR_NUMBER() = @MaMongDoi THEN N'Chặn đúng'
                            ELSE N'Chặn nhưng SAI MÃ' END,
             N', lỗi ', ERROR_NUMBER(), N': ', ERROR_MESSAGE());
GO
-- Dọn đơn chờ đã quá T phút (ứng dụng cũng gọi trước khi mở sơ đồ ghế)
EXEC dbo.sp_XuLyDonQuaHan;
-- Tham gia toàn phần: phải 0 dòng
EXEC dbo.sp_KiemTraToanPhan;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 1. Câu 1.1 - ràng buộc ngữ nghĩa ########';
GO
PRINT N'=== Vé (RB1, RB5, RB8, RB9): DM001 của ND014 mua A05, A06 suất SC0012 rồi thanh toán';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0012', 'A05';
    EXEC #ThemVe 'VM002', 'DM001', 'SC0012', 'A06';
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'DM001';
    SELECT MaVe, SoGhe, GiaVe, ThoiGianInVe FROM dbo.VE WHERE MaDonHang = 'DM001';   -- giờ in vé đã được gán
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== RB1: thêm vé suất SC0013 vào đơn đã có vé suất SC0012 → mong đợi lỗi 51001';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0012', 'A05';
    EXEC #ThemVe 'VM002', 'DM001', 'SC0013', 'A01';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 51001; END CATCH;
GO
PRINT N'=== RB2: bán lại ghế A03 của SC0012 (đã bán) → mong đợi lỗi 2627';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0012', 'A03';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 2627; END CATCH;
GO
PRINT N'=== RB5: giá vé 1.000 đ khác giá niêm yết → mong đợi lỗi 51003';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0012', 'A05', @Gia = 1000;
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 51003; END CATCH;
GO
PRINT N'=== RB8: thanh toán đơn DH0019 đã hết hạn → mong đợi lỗi 51007';
BEGIN TRY BEGIN TRAN;
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'DH0019';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 51007; END CATCH;
GO
PRINT N'=== RB9: mua vé suất SC0011 đã chiếu → mong đợi lỗi 51005';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0011', 'B01';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 51005; END CATCH;
GO
PRINT N'=== RB3 (Người 2): xếp suất PH008 trước ngày khởi chiếu 18/12/2026 → mong đợi lỗi 52101';
BEGIN TRY BEGIN TRAN;
    DECLARE @Ngay DATE = (SELECT NgayChieu FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0012');
    INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
    VALUES ('SC0099', @Ngay, '10:00', '2D', 'N', 'PH008', 'CN02', 'P02');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52101; END CATCH;
GO
PRINT N'=== RB6: đơn ở CN05 mua CB04 × 2 (còn đúng 2), thanh toán xong tồn kho về 0';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND015', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0017', 'A01';
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('DM001', 'CB04', 2);
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'DM001';
    SELECT SoLuongTonKho FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh = 'CN05' AND MaCombo = 'CB04';   -- 0
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== RB6: mua CB04 × 3 ở CN05 (chỉ còn 2) → mong đợi lỗi 53002';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND015', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0017', 'A01';
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('DM001', 'CB04', 3);
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 53002; END CATCH;
GO
PRINT N'=== RB7: ND014 dùng KM004 (đã nhận, còn hạn)';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', 'KM004');
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== RB7(a): ND013 dùng KM004 nhưng chưa nhận (khóa ngoại) → mong đợi lỗi 547';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND013', 'KM004');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 547; END CATCH;
GO
PRINT N'=== RB7(b): ND015 dùng KM003 đã hết hạn 31/08/2026 → mong đợi lỗi 53101';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND015', 'KM003');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 53101; END CATCH;
GO
PRINT N'=== RB7(c): ND012 dùng lại KM001 đã dùng ở DH0011 (chỉ mục lọc) → mong đợi lỗi 2601';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND012', 'KM001');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 2601; END CATCH;
GO
PRINT N'=== RB11: ND012 đánh giá PH006 (đã xem suất SC0007)';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('ND012', 'PH006', 5);
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== RB11: ND016 đánh giá PH003 mà chưa mua vé → mong đợi lỗi 53201';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao) VALUES ('ND016', 'PH003', 4);
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 53201; END CATCH;
GO
PRINT N'=== RB12 (Người 2): ND006 làm ở CN01 nhận cấp trên là ND002 làm ở CN02 → mong đợi lỗi 52301';
BEGIN TRY BEGIN TRAN;
    UPDATE dbo.NHAN_VIEN SET MaQuanLy = 'ND002' WHERE MaNhanVien = 'ND006';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52301; END CATCH;
GO
PRINT N'=== RB13: ND008 (đã có CA01 08:00–14:00) đăng ký thêm CA03 19:00–23:30';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('CA03', 'ND008');
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== RB13: ND008 đăng ký CA02 13:00–19:00, giao với CA01 → mong đợi lỗi 53301';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien) VALUES ('CA02', 'ND008');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 53301; END CATCH;
GO
PRINT N'=== RB14: combo giá âm (CHECK CK_Combo_Gia) → mong đợi lỗi 547';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai) VALUES ('CB99', N'Combo lỗi', -1000, 'DON');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 547; END CATCH;
GO
PRINT N'=== Rời nhau (Người 2): nhân viên ND001 đăng ký làm khách hàng → mong đợi lỗi 52401';
BEGIN TRY BEGIN TRAN;
    INSERT dbo.KHACH_HANG (MaKhachHang) VALUES ('ND001');
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52401; END CATCH;
GO
PRINT N'=== Toàn phần (Người 2): xóa hết ghế của phòng CN05-P03 → mong đợi lỗi 52501';
BEGIN TRY BEGIN TRAN;
    DELETE FROM dbo.GHE WHERE MaChiNhanh = 'CN05' AND MaPhong = 'P03';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52501; END CATCH;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 2. Câu 2.1 - sp_SuatChieu_Them / _Sua / _Xoa (Người 2) ########';
GO
PRINT N'=== Thêm SC0099: PH001 ở CN01-P02, cùng ngày với SC0018 (10:00), lúc 19:00';
BEGIN TRY BEGIN TRAN;
    DECLARE @Ngay DATE = (SELECT NgayChieu FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0018');
    EXEC dbo.sp_SuatChieu_Them @MaSuatChieu = 'SC0099', @MaPhim = 'PH001', @MaChiNhanh = 'CN01', @MaPhong = 'P02',
         @NgayChieu = @Ngay, @KhungGioChieu = '19:00', @DinhDangChieu = '2D', @LongTieng = 'N';
    SELECT * FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0099';
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== Thêm suất 20:00 chồng giờ với SC0012 (19:00–21:11) tại CN01-P01 → mong đợi lỗi 52007';
BEGIN TRY BEGIN TRAN;
    DECLARE @Ngay DATE = (SELECT NgayChieu FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0012');
    EXEC dbo.sp_SuatChieu_Them @MaSuatChieu = 'SC0099', @MaPhim = 'PH006', @MaChiNhanh = 'CN01', @MaPhong = 'P01',
         @NgayChieu = @Ngay, @KhungGioChieu = '20:00', @DinhDangChieu = '2D', @LongTieng = 'N';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52007; END CATCH;
GO
PRINT N'=== Sửa SC0012 (đã có vé): chỉ đổi lồng tiếng N → Y';
BEGIN TRY BEGIN TRAN;
    DECLARE @Ngay DATE = (SELECT NgayChieu FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0012');
    EXEC dbo.sp_SuatChieu_Sua @MaSuatChieu = 'SC0012', @MaPhim = 'PH001', @MaChiNhanh = 'CN01', @MaPhong = 'P01',
         @NgayChieu = @Ngay, @KhungGioChieu = '19:00', @DinhDangChieu = '2D', @LongTieng = 'Y';
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== Sửa SC0012 (đã có vé): đổi giờ chiếu → mong đợi lỗi 52010';
BEGIN TRY BEGIN TRAN;
    DECLARE @Ngay DATE = (SELECT NgayChieu FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = 'SC0012');
    EXEC dbo.sp_SuatChieu_Sua @MaSuatChieu = 'SC0012', @MaPhim = 'PH001', @MaChiNhanh = 'CN01', @MaPhong = 'P01',
         @NgayChieu = @Ngay, @KhungGioChieu = '18:00', @DinhDangChieu = '2D', @LongTieng = 'N';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52010; END CATCH;
GO
PRINT N'=== Xóa SC0019 (chưa chiếu, chưa có vé)';
BEGIN TRY BEGIN TRAN;
    EXEC dbo.sp_SuatChieu_Xoa @MaSuatChieu = 'SC0019';
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== Xóa SC0012 (đã có vé) → mong đợi lỗi 52011';
BEGIN TRY BEGIN TRAN;
    EXEC dbo.sp_SuatChieu_Xoa @MaSuatChieu = 'SC0012';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52011; END CATCH;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 3. Câu 2.2.1 - trigger RB4 không chồng giờ (Người 2) ########';
-- SC0012 (PH001, 131 phút) 19:00–21:11 và SC0013 (PH007, 180 phút) 21:30–00:30, cùng phòng CN01-P01
GO
SELECT MaSuatChieu, MaPhim, BatDau, KetThuc FROM dbo.v_SuatChieuThoiGian WHERE MaSuatChieu IN ('SC0012', 'SC0013');
GO
PRINT N'=== Dời SC0013 lên 21:20 (vẫn sau 21:11)';
BEGIN TRY BEGIN TRAN;
    UPDATE dbo.SUAT_CHIEU SET KhungGioChieu = '21:20' WHERE MaSuatChieu = 'SC0013';
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO
PRINT N'=== Dời SC0013 lên 21:00 (SC0012 chưa hết) → mong đợi lỗi 52201';
BEGIN TRY BEGIN TRAN;
    UPDATE dbo.SUAT_CHIEU SET KhungGioChieu = '21:00' WHERE MaSuatChieu = 'SC0013';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52201; END CATCH;
GO
PRINT N'=== Tăng thời lượng PH001 lên 160 phút: SC0012 kết thúc 21:40, đè SC0013 → mong đợi lỗi 52201';
BEGIN TRY BEGIN TRAN;
    UPDATE dbo.BO_PHIM SET ThoiLuong = 160 WHERE MaPhim = 'PH001';
    PRINT N'   → KHÔNG bị chặn!'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua 52201; END CATCH;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 4. Câu 2.2.2 - trigger tính TongTien (Người 1) ########';
-- Mỗi bước một thao tác, chụp TongTien vào bảng tạm rồi in ra một bảng.
GO
PRINT N'=== TongTien của đơn DM001 (ND014, suất SC0012) sau từng thao tác';
BEGIN TRY BEGIN TRAN;
    DECLARE @B TABLE (STT INT IDENTITY, ThaoTac NVARCHAR(100), TrangThai VARCHAR(14), TongTien INT);
    INSERT dbo.DON_HANG (MaDonHang, MaKhachHang, MaKhuyenMai) VALUES ('DM001', 'ND014', NULL);
    EXEC #ThemVe 'VM001', 'DM001', 'SC0012', 'A05';
    EXEC #ThemVe 'VM002', 'DM001', 'SC0012', 'A06';
    INSERT @B SELECT N'Thêm 2 vé',                       TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong) VALUES ('DM001', 'CB01', 2);
    INSERT @B SELECT N'Thêm combo CB01 × 2',             TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    UPDATE dbo.COMBO SET Gia = 99000 WHERE MaCombo = 'CB01';
    INSERT @B SELECT N'Giá CB01 lên 99.000',             TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    UPDATE dbo.DON_HANG SET MaKhuyenMai = 'KM004' WHERE MaDonHang = 'DM001';
    INSERT @B SELECT N'Gắn KM004 giảm 50.000',           TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    DELETE FROM dbo.VE WHERE MaVe = 'VM002';
    INSERT @B SELECT N'Xóa 1 vé',                        TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    UPDATE dbo.DON_HANG SET TrangThai = 'DA_THANH_TOAN', PhuongThucThanhToan = 'MOMO' WHERE MaDonHang = 'DM001';
    INSERT @B SELECT N'Thanh toán: chốt TongTien',       TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    UPDATE dbo.COMBO SET Gia = 150000 WHERE MaCombo = 'CB01';
    INSERT @B SELECT N'Giá CB01 lên 150.000: KHÔNG đổi', TrangThai, TongTien FROM dbo.DON_HANG WHERE MaDonHang = 'DM001';
    SELECT * FROM @B ORDER BY STT;
    PRINT N'   → Chạy được.'; ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; EXEC #InKetQua NULL; END CATCH;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 5. Câu 2.3 - sp_TraCuuSuatChieu, sp_ThongKeDoanhThuPhim (Người 3) ########';
GO
PRINT N'=== 2.3a: suất của CN01 từ 01/01 tới 20/11/2026 (SC0001, SC0004, SC0008; đã bán 4, 5, 7)';
EXEC dbo.sp_TraCuuSuatChieu @MaChiNhanh = 'CN01', @TuNgay = '2026-01-01', @DenNgay = '2026-11-20';

PRINT N'=== 2.3a: suất sắp chiếu trong 7 ngày tới, chỉ IMAX (SC0014, SC0020)';
DECLARE @D DATE = CAST(SYSDATETIME() AS DATE), @D7 DATE = DATEADD(DAY, 7, CAST(SYSDATETIME() AS DATE));
EXEC dbo.sp_TraCuuSuatChieu @DinhDang = 'IMAX', @TuNgay = @D, @DenNgay = @D7;

PRINT N'=== 2.3b: doanh thu theo phim 01/01–20/11/2026, ngưỡng 1 vé (7 phim, PH005 cao nhất)';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = '2026-01-01', @DenNgay = '2026-11-20', @MaChiNhanh = NULL, @SoVeToiThieu = 1;

PRINT N'=== 2.3b: cùng khoảng ngày, ngưỡng 6 vé (HAVING loại PH002, PH004, PH006)';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = '2026-01-01', @DenNgay = '2026-11-20', @MaChiNhanh = NULL, @SoVeToiThieu = 6;
GO

/* ===================================================================== */
PRINT N''; PRINT N'######## Phần 6. Câu 2.4 - fn_HangThanhVien, fn_GoiYGheLienTiep (Người 4) ########';
GO
PRINT N'=== 2.4: hạng thành viên năm 2026 (ND011 VVIP, ND012 VIP, còn lại THUONG) và tham số sai';
SELECT MaKhachHang, dbo.fn_HangThanhVien(MaKhachHang, 2026) AS Hang2026 FROM dbo.KHACH_HANG ORDER BY MaKhachHang;
SELECT dbo.fn_HangThanhVien('ND999', 2026) AS KhachKhongTonTai, dbo.fn_HangThanhVien('ND011', 1800) AS NamSai;

PRINT N'=== 2.4: gợi ý ghế liền nhau ở SC0012 (đã bán A03, A04, B01–B03) và tham số sai';
SELECT dbo.fn_GoiYGheLienTiep('SC0012', 2) AS Goi2,          -- A01-A02
       dbo.fn_GoiYGheLienTiep('SC0012', 3) AS Goi3,          -- B04-B06
       dbo.fn_GoiYGheLienTiep('SC0012', 7) AS Goi7,          -- NULL: không hàng nào đủ 7 ghế
       dbo.fn_GoiYGheLienTiep('SC0001', 2) AS SuatDaChieu,   -- Lỗi: ...
       dbo.fn_GoiYGheLienTiep('SC0012', 11) AS QuaNhieuGhe;  -- Lỗi: ...
GO

PRINT N''; PRINT N'99_demo.sql: xong';
GO
