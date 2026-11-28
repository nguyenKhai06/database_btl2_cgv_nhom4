-- 06_procs.sql  (Người 1, 2, 3)
-- Câu 2.3 (Người 3): sp_TraCuuSuatChieu, sp_ThongKeDoanhThuPhim.
-- Hỗ trợ: sp_XuLyDonQuaHan (Người 1), sp_KiemTraToanPhan (Người 2).
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 4a).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
USE CGV_Nhom4;
GO

-- ===================== CÂU 2.3 (Người 3) =====================
-- Hai thủ tục chỉ chứa truy vấn. Tham số chỉ dùng trong WHERE / HAVING.
-- Kiểm tra @TuNgay <= @DenNgay do ứng dụng làm trước khi gọi (Hợp đồng mục 4a).

-- Câu 2.3 (a): tra cứu suất chiếu cho màn hình 3.2.
--   Bảng: SUAT_CHIEU (bảng của câu 2.1), BO_PHIM, CHI_NHANH, PHONG_CHIEU,
--         v_SuatChieuThoiGian (giờ kết thúc), VE + DON_HANG (đếm vé đã bán).
--   Tham số @MaPhim, @MaChiNhanh, @DinhDang mặc định NULL = không lọc theo tiêu chí đó.
--   SoVeDaBan: chỉ đếm vé thuộc đơn DA_THANH_TOAN ("đã bán" theo RB8d);
--   vé đang giữ chỗ của đơn CHO_THANH_TOAN không tính.
--   GioKetThuc lấy từ v_SuatChieuThoiGian (Hợp đồng mục 1c); suất qua nửa đêm
--   thì GioKetThuc nhỏ hơn KhungGioChieu, ví dụ 23:00 → 01:05.
CREATE OR ALTER PROCEDURE dbo.sp_TraCuuSuatChieu
    @MaPhim     VARCHAR(10) = NULL,
    @MaChiNhanh VARCHAR(10) = NULL,
    @DinhDang   VARCHAR(4)  = NULL,
    @TuNgay     DATE,
    @DenNgay    DATE
AS
BEGIN
    SET NOCOUNT ON;

    SELECT sc.MaSuatChieu,
           sc.MaPhim,
           p.TenPhim,
           sc.MaChiNhanh,
           cn.TenRap,
           sc.MaPhong,
           pc.LoaiPhong,
           sc.NgayChieu,
           sc.KhungGioChieu,
           CAST(tg.KetThuc AS TIME(0))        AS GioKetThuc,
           sc.DinhDangChieu,
           sc.LongTieng,
           CAST(ISNULL(ban.SoVe, 0) AS INT)   AS SoVeDaBan
    FROM dbo.SUAT_CHIEU sc
    JOIN dbo.BO_PHIM p
         ON p.MaPhim = sc.MaPhim
    JOIN dbo.CHI_NHANH cn
         ON cn.MaChiNhanh = sc.MaChiNhanh
    JOIN dbo.PHONG_CHIEU pc
         ON pc.MaChiNhanh = sc.MaChiNhanh AND pc.MaPhong = sc.MaPhong
    JOIN dbo.v_SuatChieuThoiGian tg
         ON tg.MaSuatChieu = sc.MaSuatChieu
    LEFT JOIN (SELECT v.MaSuatChieu, COUNT(*) AS SoVe
               FROM dbo.VE v
               JOIN dbo.DON_HANG dh ON dh.MaDonHang = v.MaDonHang
               WHERE dh.TrangThai = 'DA_THANH_TOAN'
               GROUP BY v.MaSuatChieu) ban
         ON ban.MaSuatChieu = sc.MaSuatChieu
    WHERE sc.NgayChieu BETWEEN @TuNgay AND @DenNgay
      AND (@MaPhim     IS NULL OR sc.MaPhim        = @MaPhim)
      AND (@MaChiNhanh IS NULL OR sc.MaChiNhanh    = @MaChiNhanh)
      AND (@DinhDang   IS NULL OR sc.DinhDangChieu = @DinhDang)
    ORDER BY sc.NgayChieu, sc.KhungGioChieu, cn.TenRap, sc.MaPhong;
END;
GO

-- Câu 2.3 (b): doanh thu vé theo phim cho màn hình 3.3.
--   Bảng: VE, DON_HANG, SUAT_CHIEU (bảng của câu 2.1), BO_PHIM.
--   Chỉ tính vé của đơn DA_THANH_TOAN, suất có ngày chiếu trong [@TuNgay, @DenNgay],
--   lọc chi nhánh nếu @MaChiNhanh khác NULL.
--   DoanhThuVe = tổng GiaVe (giá niêm yết của từng vé), cộng ở kiểu BIGINT để tổng lớn không tràn INT. Không dùng DON_HANG.TongTien
--   vì TongTien gồm cả combo và khuyến mãi tính trên cả đơn, không chia được theo phim.
--   SoSuat = số suất của phim có ít nhất một vé đã bán trong khoảng ngày.
--   HAVING: chỉ giữ phim bán được từ @SoVeToiThieu vé trở lên (NULL coi như 0).
CREATE OR ALTER PROCEDURE dbo.sp_ThongKeDoanhThuPhim
    @TuNgay       DATE,
    @DenNgay      DATE,
    @MaChiNhanh   VARCHAR(10) = NULL,
    @SoVeToiThieu INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.MaPhim,
           p.TenPhim,
           COUNT(DISTINCT sc.MaSuatChieu)  AS SoSuat,
           COUNT(*)                        AS SoVe,
           SUM(CONVERT(BIGINT, v.GiaVe))   AS DoanhThuVe
    FROM dbo.VE v
    JOIN dbo.DON_HANG dh
         ON dh.MaDonHang = v.MaDonHang
    JOIN dbo.SUAT_CHIEU sc
         ON sc.MaSuatChieu = v.MaSuatChieu
    JOIN dbo.BO_PHIM p
         ON p.MaPhim = sc.MaPhim
    WHERE dh.TrangThai = 'DA_THANH_TOAN'
      AND sc.NgayChieu BETWEEN @TuNgay AND @DenNgay
      AND (@MaChiNhanh IS NULL OR sc.MaChiNhanh = @MaChiNhanh)
    GROUP BY p.MaPhim, p.TenPhim
    HAVING COUNT(*) >= ISNULL(@SoVeToiThieu, 0)
    ORDER BY DoanhThuVe DESC, p.MaPhim;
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

-- sp_KiemTraToanPhan (Người 2): liệt kê vi phạm toàn phần và chuyên biệt hóa, rỗng = hợp lệ.
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraToanPhan
AS
BEGIN
    SET NOCOUNT ON;
    SELECT LoaiRangBuoc, MaDoiTuong, MoTa
    FROM (
        SELECT 1 AS STT, N'Chuyên biệt hóa toàn phần' AS LoaiRangBuoc, nd.MaNguoiDung AS MaDoiTuong,
               N'Người dùng không là nhân viên cũng không là khách hàng' AS MoTa
        FROM dbo.NGUOI_DUNG AS nd
        WHERE NOT EXISTS (SELECT 1 FROM dbo.NHAN_VIEN  WHERE MaNhanVien  = nd.MaNguoiDung)
          AND NOT EXISTS (SELECT 1 FROM dbo.KHACH_HANG WHERE MaKhachHang = nd.MaNguoiDung)
        UNION ALL
        SELECT 2, N'Chuyên biệt hóa rời nhau', nv.MaNhanVien,
               N'Người dùng vừa là nhân viên vừa là khách hàng'
        FROM dbo.NHAN_VIEN AS nv
        JOIN dbo.KHACH_HANG AS kh ON kh.MaKhachHang = nv.MaNhanVien
        UNION ALL
        SELECT 3, N'Toàn phần: chi nhánh – phòng chiếu', cn.MaChiNhanh, N'Chi nhánh không có phòng chiếu nào'
        FROM dbo.CHI_NHANH AS cn
        WHERE NOT EXISTS (SELECT 1 FROM dbo.PHONG_CHIEU WHERE MaChiNhanh = cn.MaChiNhanh)
        UNION ALL
        SELECT 4, N'Toàn phần: chi nhánh – nhân viên', cn.MaChiNhanh, N'Chi nhánh không có nhân viên nào'
        FROM dbo.CHI_NHANH AS cn
        WHERE NOT EXISTS (SELECT 1 FROM dbo.NHAN_VIEN WHERE MaChiNhanh = cn.MaChiNhanh)
        UNION ALL
        SELECT 5, N'Quản lý chi nhánh', cn.MaChiNhanh, N'Chi nhánh chưa có người quản lý'
        FROM dbo.CHI_NHANH AS cn
        WHERE cn.MaNVQuanLy IS NULL
        UNION ALL
        SELECT 6, N'Toàn phần: chi nhánh – combo', cn.MaChiNhanh, N'Chi nhánh không bán combo nào'
        FROM dbo.CHI_NHANH AS cn
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DUOC_BAN_TAI WHERE MaChiNhanh = cn.MaChiNhanh)
        UNION ALL
        SELECT 7, N'Toàn phần: phòng chiếu – ghế', CONCAT(pc.MaChiNhanh, '-', pc.MaPhong),
               N'Phòng chiếu không có ghế nào'
        FROM dbo.PHONG_CHIEU AS pc
        WHERE NOT EXISTS (SELECT 1 FROM dbo.GHE AS g
                          WHERE g.MaChiNhanh = pc.MaChiNhanh AND g.MaPhong = pc.MaPhong)
        UNION ALL
        SELECT 8, N'Toàn phần: ca trực – đăng ký ca', ct.MaCaTruc,
               CONCAT(N'Ca trực ngày ', CONVERT(CHAR(10), ct.NgayTruc, 103), N' không có nhân viên đăng ký')
        FROM dbo.CA_TRUC AS ct
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DANG_KY_CA WHERE MaCaTruc = ct.MaCaTruc)
        UNION ALL
        SELECT 9, N'Toàn phần: nhân viên – đăng ký ca', nv.MaNhanVien, N'Nhân viên chưa đăng ký ca trực nào'
        FROM dbo.NHAN_VIEN AS nv
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DANG_KY_CA WHERE MaNhanVien = nv.MaNhanVien)
        UNION ALL
        SELECT 10, N'Toàn phần: combo – chi nhánh', cb.MaCombo, N'Combo không được bán ở chi nhánh nào'
        FROM dbo.COMBO AS cb
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DUOC_BAN_TAI WHERE MaCombo = cb.MaCombo)
        UNION ALL
        SELECT 11, N'Toàn phần: đơn hàng – vé', dh.MaDonHang,
               CONCAT(N'Đơn ', dh.TrangThai, N' không có vé nào')
        FROM dbo.DON_HANG AS dh
        WHERE dh.TrangThai <> 'HET_HAN'
          AND NOT EXISTS (SELECT 1 FROM dbo.VE WHERE MaDonHang = dh.MaDonHang)
    ) AS vp
    ORDER BY vp.STT, vp.MaDoiTuong;
END;
GO
