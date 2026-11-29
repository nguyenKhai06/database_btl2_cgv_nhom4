-- 06_procs.sql: câu 2.3 và hai thủ tục hỗ trợ câu 1.1
USE CGV_Nhom4;


GO
-- Câu 2.3 (a): truy vấn có WHERE, ORDER BY
CREATE OR ALTER PROCEDURE dbo.sp_TraCuuSuatChieu
@MaPhim VARCHAR (10)=NULL, @MaChiNhanh VARCHAR (10)=NULL, @DinhDang VARCHAR (4)=NULL, @TuNgay DATE, @DenNgay DATE
AS
BEGIN
    SET NOCOUNT ON;
    SELECT   sc.MaSuatChieu,
             sc.MaPhim,
             p.TenPhim,
             sc.MaChiNhanh,
             cn.TenRap,
             sc.MaPhong,
             pc.LoaiPhong,
             sc.NgayChieu,
             sc.KhungGioChieu,
             CAST (tg.KetThuc AS TIME (0)) AS GioKetThuc,
             sc.DinhDangChieu,
             sc.LongTieng,
             CAST (ISNULL(ban.SoVe, 0) AS INT) AS SoVeDaBan
    FROM     dbo.SUAT_CHIEU AS sc
             INNER JOIN
             dbo.BO_PHIM AS p
             ON p.MaPhim = sc.MaPhim
             INNER JOIN
             dbo.CHI_NHANH AS cn
             ON cn.MaChiNhanh = sc.MaChiNhanh
             INNER JOIN
             dbo.PHONG_CHIEU AS pc
             ON pc.MaChiNhanh = sc.MaChiNhanh
                AND pc.MaPhong = sc.MaPhong
             INNER JOIN
             dbo.v_SuatChieuThoiGian AS tg
             ON tg.MaSuatChieu = sc.MaSuatChieu
             LEFT OUTER JOIN
             (SELECT   v.MaSuatChieu,
                       COUNT(*) AS SoVe
              FROM     dbo.VE AS v
                       INNER JOIN
                       dbo.DON_HANG AS dh
                       ON dh.MaDonHang = v.MaDonHang
              WHERE    dh.TrangThai = 'DA_THANH_TOAN'
              GROUP BY v.MaSuatChieu) AS ban
             ON ban.MaSuatChieu = sc.MaSuatChieu
    WHERE    sc.NgayChieu BETWEEN @TuNgay AND @DenNgay
             AND (@MaPhim IS NULL
                  OR sc.MaPhim = @MaPhim)
             AND (@MaChiNhanh IS NULL
                  OR sc.MaChiNhanh = @MaChiNhanh)
             AND (@DinhDang IS NULL
                  OR sc.DinhDangChieu = @DinhDang)
    ORDER BY sc.NgayChieu, sc.KhungGioChieu, cn.TenRap, sc.MaPhong;
END


GO
-- Câu 2.3 (b): truy vấn có hàm gộp, GROUP BY, HAVING, WHERE, ORDER BY
CREATE OR ALTER PROCEDURE dbo.sp_ThongKeDoanhThuPhim
@TuNgay DATE, @DenNgay DATE, @MaChiNhanh VARCHAR (10)=NULL, @SoVeToiThieu INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT   p.MaPhim,
             p.TenPhim,
             COUNT(DISTINCT sc.MaSuatChieu) AS SoSuat,
             COUNT(*) AS SoVe,
             SUM(CONVERT (BIGINT, v.GiaVe)) AS DoanhThuVe
    FROM     dbo.VE AS v
             INNER JOIN
             dbo.DON_HANG AS dh
             ON dh.MaDonHang = v.MaDonHang
             INNER JOIN
             dbo.SUAT_CHIEU AS sc
             ON sc.MaSuatChieu = v.MaSuatChieu
             INNER JOIN
             dbo.BO_PHIM AS p
             ON p.MaPhim = sc.MaPhim
    WHERE    dh.TrangThai = 'DA_THANH_TOAN'
             AND sc.NgayChieu BETWEEN @TuNgay AND @DenNgay
             AND (@MaChiNhanh IS NULL
                  OR sc.MaChiNhanh = @MaChiNhanh)
    GROUP BY p.MaPhim, p.TenPhim
    HAVING   COUNT(*) >= ISNULL(@SoVeToiThieu, 0)
    ORDER BY DoanhThuVe DESC, p.MaPhim;
END


GO
-- RB8: chuyển đơn chờ quá T phút sang HET_HAN
-- Gọi từ thủ tục khác: DECLARE @kq TABLE (SoDonHetHan INT); INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
CREATE OR ALTER PROCEDURE dbo.sp_XuLyDonQuaHan
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @T AS INT = dbo.fn_ThoiHanGiuCho();
    DECLARE @BayGio AS DATETIME2 (0) = SYSDATETIME();
    DECLARE @DaXuLy TABLE (
        MaDonHang VARCHAR (10) PRIMARY KEY);
    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.DON_HANG
        SET    TrangThai = 'HET_HAN'
        OUTPUT inserted.MaDonHang INTO @DaXuLy (MaDonHang)
        WHERE  TrangThai = 'CHO_THANH_TOAN'
               AND DATEADD(MINUTE, @T, ThoiGianDat) <= @BayGio;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
    SELECT COUNT(*) AS SoDonHetHan
    FROM   @DaXuLy;
END


GO
-- Câu 1.1: kiểm tra tham gia toàn phần và chuyên biệt hóa (rỗng = hợp lệ)
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraToanPhan
AS
BEGIN
    SET NOCOUNT ON;
    SELECT   LoaiRangBuoc,
             MaDoiTuong,
             MoTa
    FROM     (SELECT 1 AS STT,
                     N'Chuyên biệt hóa toàn phần' AS LoaiRangBuoc,
                     nd.MaNguoiDung AS MaDoiTuong,
                     N'Người dùng không là nhân viên cũng không là khách hàng' AS MoTa
              FROM   dbo.NGUOI_DUNG AS nd
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.NHAN_VIEN
                                 WHERE  MaNhanVien = nd.MaNguoiDung)
                     AND NOT EXISTS (SELECT 1
                                     FROM   dbo.KHACH_HANG
                                     WHERE  MaKhachHang = nd.MaNguoiDung)
              UNION ALL
              SELECT 2,
                     N'Chuyên biệt hóa rời nhau',
                     nv.MaNhanVien,
                     N'Người dùng vừa là nhân viên vừa là khách hàng'
              FROM   dbo.NHAN_VIEN AS nv
                     INNER JOIN
                     dbo.KHACH_HANG AS kh
                     ON kh.MaKhachHang = nv.MaNhanVien
              UNION ALL
              SELECT 3,
                     N'Toàn phần: chi nhánh - phòng chiếu',
                     cn.MaChiNhanh,
                     N'Chi nhánh không có phòng chiếu nào'
              FROM   dbo.CHI_NHANH AS cn
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.PHONG_CHIEU
                                 WHERE  MaChiNhanh = cn.MaChiNhanh)
              UNION ALL
              SELECT 4,
                     N'Toàn phần: chi nhánh - nhân viên',
                     cn.MaChiNhanh,
                     N'Chi nhánh không có nhân viên nào'
              FROM   dbo.CHI_NHANH AS cn
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.NHAN_VIEN
                                 WHERE  MaChiNhanh = cn.MaChiNhanh)
              UNION ALL
              SELECT 5,
                     N'Quản lý chi nhánh',
                     cn.MaChiNhanh,
                     N'Chi nhánh chưa có người quản lý'
              FROM   dbo.CHI_NHANH AS cn
              WHERE  cn.MaNVQuanLy IS NULL
              UNION ALL
              SELECT 6,
                     N'Toàn phần: chi nhánh - combo',
                     cn.MaChiNhanh,
                     N'Chi nhánh không bán combo nào'
              FROM   dbo.CHI_NHANH AS cn
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.DUOC_BAN_TAI
                                 WHERE  MaChiNhanh = cn.MaChiNhanh)
              UNION ALL
              SELECT 7,
                     N'Toàn phần: phòng chiếu - ghế',
                     CONCAT(pc.MaChiNhanh, '-', pc.MaPhong),
                     N'Phòng chiếu không có ghế nào'
              FROM   dbo.PHONG_CHIEU AS pc
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.GHE AS g
                                 WHERE  g.MaChiNhanh = pc.MaChiNhanh
                                        AND g.MaPhong = pc.MaPhong)
              UNION ALL
              SELECT 8,
                     N'Toàn phần: ca trực - đăng ký ca',
                     ct.MaCaTruc,
                     CONCAT(N'Ca trực ngày ', CONVERT (CHAR (10), ct.NgayTruc, 103), N' không có nhân viên đăng ký')
              FROM   dbo.CA_TRUC AS ct
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.DANG_KY_CA
                                 WHERE  MaCaTruc = ct.MaCaTruc)
              UNION ALL
              SELECT 9,
                     N'Toàn phần: nhân viên - đăng ký ca',
                     nv.MaNhanVien,
                     N'Nhân viên chưa đăng ký ca trực nào'
              FROM   dbo.NHAN_VIEN AS nv
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.DANG_KY_CA
                                 WHERE  MaNhanVien = nv.MaNhanVien)
              UNION ALL
              SELECT 10,
                     N'Toàn phần: combo - chi nhánh',
                     cb.MaCombo,
                     N'Combo không được bán ở chi nhánh nào'
              FROM   dbo.COMBO AS cb
              WHERE  NOT EXISTS (SELECT 1
                                 FROM   dbo.DUOC_BAN_TAI
                                 WHERE  MaCombo = cb.MaCombo)
              UNION ALL
              SELECT 11,
                     N'Toàn phần: đơn hàng - vé',
                     dh.MaDonHang,
                     CONCAT(N'Đơn ', dh.TrangThai, N' không có vé nào')
              FROM   dbo.DON_HANG AS dh
              WHERE  dh.TrangThai <> 'HET_HAN'
                     AND NOT EXISTS (SELECT 1
                                     FROM   dbo.VE
                                     WHERE  MaDonHang = dh.MaDonHang)) AS vp
    ORDER BY vp.STT, vp.MaDoiTuong;
END