-- tests/khung_test.sql: gọi thử mọi bản khung, chạy sau run_all.sql.
-- Kết quả mong đợi ghi ở từng dòng. Không ghi dữ liệu gì vào CSDL.
USE CGV_Nhom4;
GO

PRINT N'--- Hàm phụ (bản thật) ---';
SELECT dbo.fn_ThoiHanGiuCho()           AS T_phut,       -- 10
       dbo.fn_LoaiNgay('2026-11-28')    AS ThuBay,       -- CUOI_TUAN
       dbo.fn_LoaiNgay('2026-11-29')    AS ChuNhat,      -- CUOI_TUAN
       dbo.fn_LoaiNgay('2026-11-30')    AS ThuHai;       -- NGAY_THUONG
GO

PRINT N'--- View khung: 0 dòng, đúng tên cột ---';
SELECT * FROM dbo.v_SuatChieuThoiGian;
SELECT * FROM dbo.v_TongTienDon;
GO

PRINT N'--- Câu 2.3: 2 dòng dữ liệu giả ---';
EXEC dbo.sp_TraCuuSuatChieu @TuNgay = '2026-11-28', @DenNgay = '2026-11-30';
EXEC dbo.sp_ThongKeDoanhThuPhim @TuNgay = '2026-11-01', @DenNgay = '2026-11-30', @SoVeToiThieu = 1;
GO

PRINT N'--- Thủ tục hỗ trợ ---';
EXEC dbo.sp_XuLyDonQuaHan;      -- SoDonHetHan = 0
EXEC dbo.sp_KiemTraToanPhan;    -- 0 dòng
GO

PRINT N'--- Câu 2.4: chuỗi "Lỗi: ... chưa làm" ---';
SELECT dbo.fn_HangThanhVien('ND011', 2026)  AS HangThanhVien,
       dbo.fn_GoiYGheLienTiep('SC0001', 3)  AS GoiYGhe;
GO

PRINT N'--- Câu 2.1: phải báo lỗi 52999 ---';
BEGIN TRY
    EXEC dbo.sp_SuatChieu_Them 'SC0001', 'PH001', 'CN01', 'P01', '2026-11-28', '19:30', '2D', 'N';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS MaLoi, ERROR_MESSAGE() AS ThongBao;   -- 52999
END CATCH;
GO
