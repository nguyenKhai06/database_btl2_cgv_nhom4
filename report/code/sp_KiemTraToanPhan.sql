-- sp_KiemTraToanPhan: liệt kê vi phạm toàn phần và chuyên biệt hóa, rỗng = hợp lệ.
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
