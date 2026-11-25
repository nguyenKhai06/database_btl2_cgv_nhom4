-- 06_procs.sql  (Người 1, 2, 3)
-- Câu 2.3 (Người 3): sp_TraCuuSuatChieu, sp_ThongKeDoanhThuPhim.
-- Hỗ trợ: sp_XuLyDonQuaHan (Người 1), sp_KiemTraToanPhan (Người 2).
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 4a).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
USE CGV_Nhom4;
GO

-- ===================== BẢN KHUNG =====================
-- Hai thủ tục câu 2.3 tạm trả về 2 dòng DỮ LIỆU GIẢ (không đọc bảng nào), đúng tên và kiểu cột,
-- để Người 4 dựng màn hình 3.2 và 3.3 ngay. Người 3 thay thân bằng truy vấn thật,
-- GIỮ NGUYÊN tên, tham số và danh sách cột trả về.

-- Câu 2.3 (a): tra cứu suất chiếu cho màn hình 3.2. Tham số NULL = không lọc.
CREATE OR ALTER PROCEDURE dbo.sp_TraCuuSuatChieu
    @MaPhim     VARCHAR(10) = NULL,
    @MaChiNhanh VARCHAR(10) = NULL,
    @DinhDang   VARCHAR(4)  = NULL,
    @TuNgay     DATE,
    @DenNgay    DATE
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(MaSuatChieu AS VARCHAR(10))    AS MaSuatChieu,
           CAST(MaPhim AS VARCHAR(10))         AS MaPhim,
           CAST(TenPhim AS NVARCHAR(200))      AS TenPhim,
           CAST(MaChiNhanh AS VARCHAR(10))     AS MaChiNhanh,
           CAST(TenRap AS NVARCHAR(100))       AS TenRap,
           CAST(MaPhong AS VARCHAR(5))         AS MaPhong,
           CAST(LoaiPhong AS VARCHAR(4))       AS LoaiPhong,
           CAST(NgayChieu AS DATE)             AS NgayChieu,
           CAST(KhungGioChieu AS TIME(0))      AS KhungGioChieu,
           CAST(GioKetThuc AS TIME(0))         AS GioKetThuc,
           CAST(DinhDangChieu AS VARCHAR(4))   AS DinhDangChieu,
           CAST(LongTieng AS CHAR(1))          AS LongTieng,
           CAST(SoVeDaBan AS INT)              AS SoVeDaBan
    FROM (VALUES
        ('SC9001', 'PH9001', N'(Dữ liệu giả) Phim A', 'CN01', N'(Dữ liệu giả) Rạp 1', 'P01', '2D',
         @TuNgay, '19:30', '21:40', '2D', 'N', 12),
        ('SC9002', 'PH9002', N'(Dữ liệu giả) Phim B', 'CN02', N'(Dữ liệu giả) Rạp 2', 'P02', 'IMAX',
         @TuNgay, '20:00', '22:30', 'IMAX', 'Y', 3)
    ) AS gia (MaSuatChieu, MaPhim, TenPhim, MaChiNhanh, TenRap, MaPhong, LoaiPhong,
              NgayChieu, KhungGioChieu, GioKetThuc, DinhDangChieu, LongTieng, SoVeDaBan)
    ORDER BY NgayChieu, KhungGioChieu, TenRap;
END;
GO

-- Câu 2.3 (b): doanh thu vé theo phim cho màn hình 3.3.
CREATE OR ALTER PROCEDURE dbo.sp_ThongKeDoanhThuPhim
    @TuNgay       DATE,
    @DenNgay      DATE,
    @MaChiNhanh   VARCHAR(10) = NULL,
    @SoVeToiThieu INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(MaPhim AS VARCHAR(10))     AS MaPhim,
           CAST(TenPhim AS NVARCHAR(200))  AS TenPhim,
           CAST(SoSuat AS INT)             AS SoSuat,
           CAST(SoVe AS INT)               AS SoVe,
           CAST(DoanhThuVe AS INT)         AS DoanhThuVe
    FROM (VALUES
        ('PH9001', N'(Dữ liệu giả) Phim A', 4, 37, 3145000),
        ('PH9002', N'(Dữ liệu giả) Phim B', 2, 15, 2100000)
    ) AS gia (MaPhim, TenPhim, SoSuat, SoVe, DoanhThuVe)
    ORDER BY DoanhThuVe DESC;
END;
GO

-- Hỗ trợ RB8 (Người 1): chuyển mọi đơn CHO_THANH_TOAN đã quá T phút sang HET_HAN.
--   Việc xóa vé (trả ghế trống) do trg_DonHang_TrangThai tự làm khi đơn sang HET_HAN.
--   Trả về 1 dòng: SoDonHetHan = số đơn vừa được chuyển.
--   Ai gọi: ứng dụng trước khi mở sơ đồ ghế; sp_SuatChieu_Xoa trước khi xóa suất;
--           08_seed.sql để tạo đơn hết hạn mẫu; gọi tay khi demo (hoặc job SQL Server Agent).
--   Gọi từ thủ tục khác mà không muốn tập kết quả lọt ra ứng dụng:
--       DECLARE @kq TABLE (SoDonHetHan INT); INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
CREATE OR ALTER PROCEDURE dbo.sp_XuLyDonQuaHan
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- có lỗi giữa chừng thì hủy cả giao dịch, không để dở dang

    DECLARE @T      INT          = dbo.fn_ThoiHanGiuCho();   -- không viết cứng số 10
    DECLARE @BayGio DATETIME2(0) = SYSDATETIME();
    -- Ghi lại mã các đơn vừa chuyển để đếm (không dùng @@ROWCOUNT vì trigger chạy kèm có thể làm đổi nó)
    DECLARE @DaXuLy TABLE (MaDonHang VARCHAR(10) PRIMARY KEY);

    BEGIN TRY
        BEGIN TRAN;

        -- Một câu UPDATE cho mọi đơn quá hạn; trigger trg_DonHang_TrangThai chạy một lần cho cả tập
        UPDATE dbo.DON_HANG
        SET TrangThai = 'HET_HAN'
        OUTPUT inserted.MaDonHang INTO @DaXuLy (MaDonHang)
        WHERE TrangThai = 'CHO_THANH_TOAN'
          AND DATEADD(MINUTE, @T, ThoiGianDat) <= @BayGio;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;   -- đẩy nguyên lỗi (nếu có, từ trigger) lên bên gọi
    END CATCH

    SELECT COUNT(*) AS SoDonHetHan FROM @DaXuLy;
END;
GO

-- Hỗ trợ ràng buộc toàn phần (Người 2): liệt kê vi phạm, rỗng = hợp lệ. Khung: luôn rỗng.
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraToanPhan
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(NULL AS NVARCHAR(100)) AS LoaiRangBuoc,
           CAST(NULL AS VARCHAR(20))   AS MaDoiTuong,
           CAST(NULL AS NVARCHAR(400)) AS MoTa
    WHERE 1 = 0;
END;
GO
