"""Thông tin thẻ và chi tiêu của chính khách đang đăng nhập; chỉ đọc CSDL."""
from datetime import date

from db import query


MEMBERSHIP_SQL = """
SELECT kh.MaKhachHang, nd.Ten, nd.Email, nd.SDT,
       tv.MaThe, tv.Diem, tv.NgayDangKy,
       ct.TongChiTieu, ct.SoDon,
       dbo.fn_HangThanhVien(kh.MaKhachHang, ?) AS Hang
FROM dbo.KHACH_HANG AS kh
JOIN dbo.NGUOI_DUNG AS nd ON nd.MaNguoiDung = kh.MaKhachHang
LEFT JOIN dbo.THE_THANH_VIEN AS tv ON tv.MaKhachHang = kh.MaKhachHang
OUTER APPLY (
    SELECT ISNULL(SUM(CONVERT(BIGINT, dh.TongTien)), 0) AS TongChiTieu,
           COUNT_BIG(*) AS SoDon
    FROM dbo.DON_HANG AS dh
    WHERE dh.MaKhachHang = kh.MaKhachHang
      AND dh.TrangThai = 'DA_THANH_TOAN'
      AND dh.ThoiGianDat >= ? AND dh.ThoiGianDat < ?
) AS ct
WHERE kh.MaKhachHang = ?
"""


def membership_summary(customer_code: str, year: int) -> dict | None:
    rows = query(MEMBERSHIP_SQL, (year, date(year, 1, 1), date(year + 1, 1, 1), customer_code))
    if not rows:
        return None
    member = rows[0]
    member['TongChiTieu'] = int(member['TongChiTieu'] or 0)
    member['SoDon'] = int(member['SoDon'] or 0)
    rank = str(member['Hang'] or '').strip()
    member['Hang'] = rank if rank in ('THUONG', 'VIP', 'VVIP') else None
    member['TenHang'] = {'THUONG': 'Thành viên', 'VIP': 'VIP', 'VVIP': 'VVIP'}.get(rank, 'Chưa xác định')
    # Ngưỡng theo cùng hợp đồng với fn_HangThanhVien; không tính hạng lại ở Python.
    target = ('VIP', 1_000_000, 3) if rank == 'THUONG' else ('VVIP', 4_000_000, 8)
    member['MucTieu'] = None
    if member['Hang'] in ('THUONG', 'VIP'):
        name, amount, orders = target
        member['MucTieu'] = {
            'hang': name, 'chi_tieu': amount, 'so_don': orders,
            'tien_con_thieu': max(amount - member['TongChiTieu'], 0),
            'don_con_thieu': max(orders - member['SoDon'], 0),
            'tien_phan_tram': min(member['TongChiTieu'] * 100 / amount, 100),
            'don_phan_tram': min(member['SoDon'] * 100 / orders, 100),
        }
    return member
