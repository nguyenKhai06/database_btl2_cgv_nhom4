-- Câu 2.3 (a): truy vấn có WHERE, ORDER BY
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

-- Câu 2.3 (b): truy vấn có hàm gộp, GROUP BY, HAVING, WHERE, ORDER BY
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
