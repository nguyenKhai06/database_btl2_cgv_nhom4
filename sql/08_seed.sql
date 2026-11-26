-- 08_seed.sql  (Người 3)
-- Câu 1.2: dữ liệu mẫu cho 25 bảng, theo mục 7 của Hợp đồng chung.
--
-- Nạp SAU khi mọi trigger đã bật (run_all.sql), nên nạp trơn được cũng là bằng chứng dữ liệu thỏa ràng buộc.
-- Thứ tự nạp đúng 11 bước của Hợp đồng mục 7; mỗi bước một khối, có PRINT để biết lỗi nằm ở bước nào.
--
-- Ngày tháng:
--   * Suất đã chiếu và đơn đã thanh toán trong quá khứ dùng NGÀY CỐ ĐỊNH trải trong năm 2026
--     (để thống kê doanh thu và fn_HangThanhVien(…, 2026) có số liệu).
--   * Suất sắp chiếu tính theo NGÀY CHẠY SEED (@D = hôm nay, suất từ @D+1 đến @D+7), để lúc demo
--     luôn có suất tương lai cho màn hình tra cứu, sơ đồ ghế và hàm gợi ý ghế.
--   * Đơn "hết hạn" và đơn "thanh toán hôm nay" đặt theo giờ chạy seed.
--   Vì vậy: chạy lại run_all.sql vào ngày demo (hoặc trước đó vài ngày) là dữ liệu luôn đúng thời điểm.
--
-- Kịch bản dựng sẵn cho demo (chi tiết ở 99_demo.sql):
--   * ND011 đủ hạng VVIP năm 2026 (8 đơn, trên 4.000.000 đ); ND012 hạng VIP (4 đơn, trên 1.000.000 đ);
--     ND013–ND016 hạng thường.
--   * SC0012 và SC0013 cùng phòng CN01-P01, cách nhau 19 phút → demo RB4 (dời SC0013 sớm hơn là chồng giờ).
--     SC0013 chiếu qua nửa đêm.
--   * Combo CB04 ở CN05 chỉ còn 2 phần → demo RB6 (mua 3 phần bị chặn).
--   * KM003 (hè 2026) đã hết hạn; ND015 vẫn đang giữ → demo RB7(b). KM004 còn hạn, ND014 đang giữ.
--   * KM001 của ND016 từng gắn vào đơn DH0019 đã HET_HAN → khuyến mãi được trả lại, dùng tiếp được.
--   * Hai ca CA01, CA02 giao giờ cùng ngày, không nhân viên nào đăng ký cả hai → demo RB13.
--   * PH008 khởi chiếu 18/12/2026 (sắp chiếu) → demo RB3 (xếp suất trước ngày khởi chiếu bị chặn).
--   * Suất SC0012 đã bán A03, A04, B01–B03 → hàng A còn A01–A02 và A05–A06, hàng B còn B04–B06
--     → demo fn_GoiYGheLienTiep('SC0012', 3) = B04-B06.
USE CGV_Nhom4;
GO
-- Bảng DON_HANG, CHI_NHANH có chỉ mục UNIQUE lọc: INSERT/UPDATE bắt buộc hai SET này ON
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- Chỉ nạp vào CSDL trống. Đã có dữ liệu thì bỏ qua toàn bộ file (SET NOEXEC ON: các khối sau chỉ biên dịch,
-- không chạy). Muốn nạp lại thì chạy lại run_all.sql để dựng CSDL từ đầu.
IF EXISTS (SELECT 1 FROM dbo.CHI_NHANH)
BEGIN
    PRINT N'08_seed.sql: CSDL đã có dữ liệu, bỏ qua. Chạy lại run_all.sql nếu muốn nạp lại.';
    SET NOEXEC ON;
END
GO

/* =====================================================================
   Bước 1. CHI_NHANH (chưa có người quản lý), SDT_CHI_NHANH
   Tên rạp và địa chỉ theo các cụm rạp CGV tại TP.HCM.
   ===================================================================== */
PRINT N'08_seed: bước 1 - chi nhánh';
INSERT dbo.CHI_NHANH (MaChiNhanh, TenRap, DiaChi)
VALUES ('CN01', N'CGV Vincom Center Đồng Khởi', N'Tầng 3, Vincom Center, 72 Lê Thánh Tôn, Phường Bến Nghé, Quận 1, TP.HCM'),
       ('CN02', N'CGV Crescent Mall',           N'Lầu 5, Crescent Mall, 101 Tôn Dật Tiên, Phường Tân Phú, Quận 7, TP.HCM'),
       ('CN03', N'CGV Vincom Landmark 81',      N'Tầng B1, Vincom Center Landmark 81, 772 Điện Biên Phủ, Phường 22, Quận Bình Thạnh, TP.HCM'),
       ('CN04', N'CGV Sư Vạn Hạnh',             N'Tầng 6, Vạn Hạnh Mall, 11 Sư Vạn Hạnh, Phường 12, Quận 10, TP.HCM'),
       ('CN05', N'CGV Hùng Vương Plaza',        N'Tầng 7, Hùng Vương Plaza, 126 Hồng Bàng, Phường 12, Quận 5, TP.HCM');

INSERT dbo.SDT_CHI_NHANH (SDT, MaChiNhanh)
VALUES ('0283822001', 'CN01'), ('0283822002', 'CN01'),
       ('0283775003', 'CN02'),
       ('0283512004', 'CN03'),
       ('0283862005', 'CN04'),
       ('0283855006', 'CN05');
GO

/* =====================================================================
   Bước 2. NGUOI_DUNG → NHAN_VIEN quản lý (ND001–ND005, chưa có cấp trên)
           → gán người quản lý cho CHI_NHANH → NHAN_VIEN còn lại (cấp trên là quản lý chi nhánh mình)
           → KHACH_HANG (ND011–ND016) → THE_THANH_VIEN (ND016 không có thẻ)
   MatKhau lưu chuỗi băm SHA-256 (mật khẩu mẫu chung: Cgv@2026).
   ===================================================================== */
PRINT N'08_seed: bước 2 - người dùng, nhân viên, khách hàng';
DECLARE @MK VARCHAR(255) = CONVERT(VARCHAR(255), HASHBYTES('SHA2_256', 'Cgv@2026'), 2);

INSERT dbo.NGUOI_DUNG (MaNguoiDung, MatKhau, Ten, NgaySinh, ThangSinh, NamSinh, GioiTinh, SDT, Email, DiaChi)
VALUES
    ('ND001', @MK, N'Nguyễn Minh Quân',   12,  3, 1985, 'NAM',  '0901000001', 'quan.nm@cgvdemo.vn',    N'Quận 1, TP.HCM'),
    ('ND002', @MK, N'Trần Thị Thu Hà',     5,  7, 1988, 'NU',   '0901000002', 'ha.ttt@cgvdemo.vn',     N'Quận 7, TP.HCM'),
    ('ND003', @MK, N'Lê Hoàng Phúc',      21, 11, 1983, 'NAM',  '0901000003', 'phuc.lh@cgvdemo.vn',    N'Quận Bình Thạnh, TP.HCM'),
    ('ND004', @MK, N'Phạm Ngọc Lan',      30,  1, 1990, 'NU',   '0901000004', 'lan.pn@cgvdemo.vn',     N'Quận 10, TP.HCM'),
    ('ND005', @MK, N'Võ Thanh Tùng',       8,  9, 1987, 'NAM',  '0901000005', 'tung.vt@cgvdemo.vn',    N'Quận 5, TP.HCM'),
    ('ND006', @MK, N'Đặng Gia Huy',       14,  2, 1999, 'NAM',  '0901000006', 'huy.dg@cgvdemo.vn',     N'Quận 3, TP.HCM'),
    ('ND007', @MK, N'Bùi Khánh Linh',     29,  2, 2000, 'NU',   '0901000007', 'linh.bk@cgvdemo.vn',    N'Quận 7, TP.HCM'),
    ('ND008', @MK, N'Huỳnh Anh Khoa',      3,  6, 2001, 'NAM',  '0901000008', 'khoa.ha@cgvdemo.vn',    N'Quận Phú Nhuận, TP.HCM'),
    ('ND009', @MK, N'Ngô Mỹ Duyên',       17, 10, 2002, 'NU',   '0901000009', 'duyen.nm@cgvdemo.vn',   N'Quận 10, TP.HCM'),
    ('ND010', @MK, N'Đỗ Quốc Bảo',        25, 12, 1998, 'NAM',  '0901000010', 'bao.dq@cgvdemo.vn',     N'Quận 5, TP.HCM'),
    ('ND011', @MK, N'Trương Hải Đăng',     9,  4, 1995, 'NAM',  '0912000011', 'dang.th@gmail.com',     N'Thành phố Thủ Đức, TP.HCM'),
    ('ND012', @MK, N'Lý Ngọc Trâm',       22,  8, 1997, 'NU',   '0912000012', 'tram.ln@gmail.com',     N'Quận Tân Bình, TP.HCM'),
    ('ND013', @MK, N'Phan Đức Thịnh',      1,  5, 2004, 'NAM',  '0912000013', 'thinh.pd@hcmut.edu.vn', N'Quận 10, TP.HCM'),
    ('ND014', @MK, N'Mai Thùy Dương',     16, 12, 1992, 'NU',   '0912000014', 'duong.mt@gmail.com',    N'Quận 2, TP.HCM'),
    ('ND015', @MK, N'Châu Gia Bảo',       NULL, NULL, NULL, NULL, '0912000015', 'bao.cg@gmail.com',    NULL),
    ('ND016', @MK, N'Tạ Minh Khôi',       11, 11, 2003, 'KHAC', '0912000016', 'khoi.tm@gmail.com',     N'Quận Gò Vấp, TP.HCM');

-- Năm người quản lý chi nhánh: làm tại chi nhánh mình, không có cấp trên
INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
VALUES ('ND001', '079085001234', 25000000, NULL, 'CN01'),
       ('ND002', '079188002345', 24000000, NULL, 'CN02'),
       ('ND003', '079083003456', 26000000, NULL, 'CN03'),
       ('ND004', '079190004567', 23000000, NULL, 'CN04'),
       ('ND005', '079087005678', 23500000, NULL, 'CN05');

UPDATE cn
SET cn.MaNVQuanLy = x.NV, cn.NgayNhanChuc = x.Ngay
FROM dbo.CHI_NHANH AS cn
JOIN (VALUES ('CN01', 'ND001', CAST('2021-03-01' AS DATE)),
             ('CN02', 'ND002', CAST('2022-07-15' AS DATE)),
             ('CN03', 'ND003', CAST('2019-08-01' AS DATE)),
             ('CN04', 'ND004', CAST('2023-01-09' AS DATE)),
             ('CN05', 'ND005', CAST('2020-11-20' AS DATE))) AS x (CN, NV, Ngay)
  ON x.CN = cn.MaChiNhanh;

-- Nhân viên thường: cấp trên là quản lý của chính chi nhánh mình
INSERT dbo.NHAN_VIEN (MaNhanVien, CCCD, Luong, MaQuanLy, MaChiNhanh)
VALUES ('ND006', '079099006789',  9500000, 'ND001', 'CN01'),
       ('ND007', '079300007890',  9000000, 'ND002', 'CN02'),
       ('ND008', '079201008901',  8800000, 'ND003', 'CN03'),
       ('ND009', '079302009012',  8500000, 'ND004', 'CN04'),
       ('ND010', '079098010123',  9200000, 'ND005', 'CN05');

INSERT dbo.KHACH_HANG (MaKhachHang)
VALUES ('ND011'), ('ND012'), ('ND013'), ('ND014'), ('ND015'), ('ND016');

INSERT dbo.THE_THANH_VIEN (MaThe, Diem, NgayDangKy, MaKhachHang)
VALUES ('TV001', 1250, '2024-05-12', 'ND011'),
       ('TV002',  640, '2025-02-01', 'ND012'),
       ('TV003',  120, '2026-01-20', 'ND013'),
       ('TV004',  300, '2023-09-30', 'ND014'),
       ('TV005',   45, '2026-08-05', 'ND015');
GO

/* =====================================================================
   Bước 3. CA_TRUC, DANG_KY_CA
   CA01 (08:00–14:00) và CA02 (13:00–19:00) cùng ngày 30/11 giao giờ: không ai đăng ký cả hai (RB13).
   Các ca kề nhau (một ca hết lúc 14:00, ca sau bắt đầu 14:00) không tính là giao.
   ===================================================================== */
PRINT N'08_seed: bước 3 - ca trực';
INSERT dbo.CA_TRUC (MaCaTruc, NgayTruc, GioBatDau, GioKetThuc)
VALUES ('CA01', '2026-11-30', '08:00', '14:00'),
       ('CA02', '2026-11-30', '13:00', '19:00'),
       ('CA03', '2026-11-30', '19:00', '23:30'),
       ('CA04', '2026-12-01', '08:00', '14:00'),
       ('CA05', '2026-12-01', '14:00', '20:00'),
       ('CA06', '2026-12-01', '20:00', '23:30');

INSERT dbo.DANG_KY_CA (MaCaTruc, MaNhanVien)
VALUES ('CA01', 'ND001'), ('CA04', 'ND001'),
       ('CA02', 'ND002'), ('CA05', 'ND002'),
       ('CA03', 'ND003'), ('CA06', 'ND003'),
       ('CA01', 'ND004'), ('CA03', 'ND004'),
       ('CA02', 'ND005'), ('CA06', 'ND005'),
       ('CA04', 'ND006'), ('CA05', 'ND006'),
       ('CA05', 'ND007'), ('CA06', 'ND007'),
       ('CA01', 'ND008'),
       ('CA02', 'ND009'), ('CA03', 'ND009'),
       ('CA06', 'ND010');
GO

/* =====================================================================
   Bước 4. PHONG_CHIEU, GHE
   Mỗi chi nhánh 3 phòng: P01, P02 là 2D, P03 là 3D; riêng CN03-P01 là IMAX.
   Mỗi phòng 18 ghế A01–C06: hàng A, B thường; hàng C VIP; riêng C05–C06 của P03 là SWEETBOX.
   ===================================================================== */
PRINT N'08_seed: bước 4 - phòng chiếu, ghế';
INSERT dbo.PHONG_CHIEU (MaChiNhanh, MaPhong, LoaiPhong)
SELECT cn.MaChiNhanh, p.MaPhong,
       CASE WHEN cn.MaChiNhanh = 'CN03' AND p.MaPhong = 'P01' THEN 'IMAX' ELSE p.LoaiPhong END
FROM dbo.CHI_NHANH AS cn
CROSS JOIN (VALUES ('P01', '2D'), ('P02', '2D'), ('P03', '3D')) AS p (MaPhong, LoaiPhong);

-- 15 phòng × 3 hàng × 6 ghế = 270 ghế
INSERT dbo.GHE (MaChiNhanh, MaPhong, SoGhe, LoaiGhe)
SELECT pc.MaChiNhanh, pc.MaPhong, CONCAT(h.Hang, '0', s.So),
       CASE WHEN h.Hang = 'C' AND pc.MaPhong = 'P03' AND s.So IN (5, 6) THEN 'SWEETBOX'
            WHEN h.Hang = 'C' THEN 'VIP'
            ELSE 'THUONG' END
FROM dbo.PHONG_CHIEU AS pc
CROSS JOIN (VALUES ('A'), ('B'), ('C')) AS h (Hang)
CROSS JOIN (VALUES (1), (2), (3), (4), (5), (6)) AS s (So);
GO

/* =====================================================================
   Bước 5. COMBO, DUOC_BAN_TAI
   Chi nhánh nào cũng bán CB01, CB02; combo nào cũng bán ở ít nhất một chi nhánh.
   Tồn kho đặt dư để trừ các đơn lịch sử; riêng CB04 ở CN05 chỉ 2 phần (demo RB6).
   ===================================================================== */
PRINT N'08_seed: bước 5 - combo';
INSERT dbo.COMBO (MaCombo, Ten, Gia, Loai)
VALUES ('CB01', N'Combo Đơn (1 bắp ngọt + 1 nước 32oz)',       89000, 'DON'),
       ('CB02', N'Combo Đôi (1 bắp lớn + 2 nước 32oz)',       109000, 'DOI'),
       ('CB03', N'Combo Nhóm (2 bắp lớn + 4 nước 32oz)',      199000, 'NHOM'),
       ('CB04', N'Combo Phô Mai (1 bắp phô mai + 1 nước)',     99000, 'DON'),
       ('CB05', N'Combo Gia Đình (2 bắp + 4 nước + 2 snack)', 259000, 'NHOM');

INSERT dbo.DUOC_BAN_TAI (MaChiNhanh, MaCombo, SoLuongTonKho)
VALUES ('CN01', 'CB01', 120), ('CN01', 'CB02', 100), ('CN01', 'CB03', 60), ('CN01', 'CB05', 40),
       ('CN02', 'CB01', 100), ('CN02', 'CB02',  90), ('CN02', 'CB03', 50),
       ('CN03', 'CB01', 110), ('CN03', 'CB02', 100), ('CN03', 'CB03', 70), ('CN03', 'CB05', 35),
       ('CN04', 'CB01',  80), ('CN04', 'CB02',  80), ('CN04', 'CB04', 50),
       ('CN05', 'CB01',  90), ('CN05', 'CB02',  70), ('CN05', 'CB04',  2);
GO

/* =====================================================================
   Bước 6. BO_PHIM và 4 bảng đa trị, SUAT_CHIEU, BANG_GIA
   Tên phim, đạo diễn, diễn viên theo phim thật; ngày khởi chiếu đặt trong năm 2026 cho khớp
   các suất chiếu mẫu. PH008 là phim sắp chiếu (thời lượng ước tính).
   ===================================================================== */
PRINT N'08_seed: bước 6 - phim, suất chiếu, bảng giá';
INSERT dbo.BO_PHIM (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, MoTaNgan, Rated)
VALUES
 ('PH001', N'Mai', 131, '2026-01-02', N'Tiếng Việt',
  N'Mai làm nghề xoa bóp, sống lặng lẽ cho đến khi gặp chàng nhạc công trẻ, và quá khứ của cô bị khơi lại.', 'T18'),
 ('PH002', N'Lật Mặt 7: Một Điều Ước', 138, '2026-04-10', N'Tiếng Việt',
  N'Bà Hai sống một mình ở quê; khi bà gặp nạn, năm người con phải quyết định ai sẽ chăm sóc mẹ.', 'K'),
 ('PH003', N'Dune: Hành Tinh Cát – Phần Hai', 166, '2026-03-01', N'Tiếng Anh',
  N'Paul Atreides cùng người Fremen chống lại nhà Harkonnen, giữa lời tiên tri về số phận của mình.', 'T13'),
 ('PH004', N'Những Mảnh Ghép Cảm Xúc 2', 96, '2026-05-15', N'Tiếng Anh',
  N'Riley bước vào tuổi mới lớn, và những cảm xúc mới như Lo Âu xuất hiện trong trung tâm điều khiển.', 'P'),
 ('PH005', N'Avatar: Dòng Chảy Của Nước', 192, '2026-06-12', N'Tiếng Anh',
  N'Gia đình Jake Sully rời rừng sâu tới vùng biển của tộc Metkayina để tránh mối đe dọa cũ quay lại.', 'T13'),
 ('PH006', N'Đào, Phở và Piano', 100, '2026-07-10', N'Tiếng Việt',
  N'Hà Nội những ngày cuối năm 1946, những người ở lại giữ phố cùng một cây đàn piano.', 'T13'),
 ('PH007', N'Oppenheimer', 180, '2026-08-14', N'Tiếng Anh',
  N'Cuộc đời nhà vật lý J. Robert Oppenheimer và Dự án Manhattan chế tạo bom nguyên tử.', 'T18'),
 ('PH008', N'Avengers: Doomsday', 150, '2026-12-18', N'Tiếng Anh',
  N'Các Avengers tập hợp lại trước một mối đe dọa mới. Phim sắp chiếu.', 'T13');

INSERT dbo.THE_LOAI_PHIM (MaPhim, TheLoai)
VALUES ('PH001', N'Tâm lý'), ('PH001', N'Tình cảm'),
       ('PH002', N'Gia đình'), ('PH002', N'Tâm lý'),
       ('PH003', N'Khoa học viễn tưởng'), ('PH003', N'Phiêu lưu'),
       ('PH004', N'Hoạt hình'), ('PH004', N'Gia đình'),
       ('PH005', N'Khoa học viễn tưởng'), ('PH005', N'Hành động'),
       ('PH006', N'Lịch sử'), ('PH006', N'Chiến tranh'),
       ('PH007', N'Tiểu sử'), ('PH007', N'Lịch sử'),
       ('PH008', N'Hành động'), ('PH008', N'Siêu anh hùng');

INSERT dbo.DAO_DIEN_PHIM (MaPhim, TenDaoDien)
VALUES ('PH001', N'Trấn Thành'), ('PH002', N'Lý Hải'), ('PH003', N'Denis Villeneuve'),
       ('PH004', N'Kelsey Mann'), ('PH005', N'James Cameron'), ('PH006', N'Phi Tiến Sơn'),
       ('PH007', N'Christopher Nolan'), ('PH008', N'Anthony Russo'), ('PH008', N'Joe Russo');

INSERT dbo.DIEN_VIEN_PHIM (MaPhim, TenDienVien)
VALUES ('PH001', N'Phương Anh Đào'), ('PH001', N'Tuấn Trần'),
       ('PH002', N'Thanh Hiền'), ('PH002', N'Trương Minh Cường'),
       ('PH003', N'Timothée Chalamet'), ('PH003', N'Zendaya'),
       ('PH004', N'Amy Poehler'), ('PH004', N'Maya Hawke'),
       ('PH005', N'Sam Worthington'), ('PH005', N'Zoe Saldaña'),
       ('PH006', N'Doãn Quốc Đam'), ('PH006', N'Cao Thùy Linh'),
       ('PH007', N'Cillian Murphy'), ('PH007', N'Emily Blunt'),
       ('PH008', N'Robert Downey Jr.'), ('PH008', N'Chris Hemsworth');

INSERT dbo.DINH_DANG_PHIM (MaPhim, DinhDang)
VALUES ('PH001', '2D'), ('PH002', '2D'),
       ('PH003', '2D'), ('PH003', 'IMAX'),
       ('PH004', '2D'), ('PH004', '3D'),
       ('PH005', '2D'), ('PH005', '3D'), ('PH005', 'IMAX'),
       ('PH006', '2D'),
       ('PH007', '2D'), ('PH007', 'IMAX'),
       ('PH008', '2D'), ('PH008', '3D'), ('PH008', 'IMAX');

-- Suất chiếu: định dạng chiếu luôn thuộc phim và trùng loại phòng (RB3).
-- SC0001–SC0011: đã chiếu (ngày cố định trong 2026). SC0012–SC0020: sắp chiếu (tính từ hôm nay).
DECLARE @D DATE = CAST(SYSDATETIME() AS DATE);
INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
VALUES ('SC0001', '2026-01-10', '19:00', '2D',   'N', 'PH001', 'CN01', 'P01'),
       ('SC0002', '2026-02-14', '20:00', '2D',   'N', 'PH001', 'CN02', 'P01'),
       ('SC0003', '2026-03-07', '18:30', 'IMAX', 'N', 'PH003', 'CN03', 'P01'),
       ('SC0004', '2026-04-18', '19:00', '2D',   'N', 'PH002', 'CN01', 'P02'),
       ('SC0005', '2026-05-23', '14:00', '3D',   'Y', 'PH004', 'CN04', 'P03'),
       ('SC0006', '2026-06-20', '19:30', 'IMAX', 'N', 'PH005', 'CN03', 'P01'),
       ('SC0007', '2026-07-15', '19:00', '2D',   'N', 'PH006', 'CN05', 'P01'),
       ('SC0008', '2026-08-22', '20:00', '2D',   'N', 'PH007', 'CN01', 'P01'),
       ('SC0009', '2026-09-12', '19:00', '2D',   'Y', 'PH003', 'CN02', 'P02'),
       ('SC0010', '2026-10-17', '18:00', '3D',   'N', 'PH005', 'CN04', 'P03'),
       ('SC0011', '2026-11-14', '19:00', '2D',   'N', 'PH007', 'CN05', 'P02'),
       ('SC0012', DATEADD(DAY, 1, @D), '19:00', '2D',   'N', 'PH001', 'CN01', 'P01'),   -- 19:00–21:11
       ('SC0013', DATEADD(DAY, 1, @D), '21:30', '2D',   'N', 'PH007', 'CN01', 'P01'),   -- 21:30–00:30 hôm sau
       ('SC0014', DATEADD(DAY, 1, @D), '19:00', 'IMAX', 'N', 'PH005', 'CN03', 'P01'),
       ('SC0015', DATEADD(DAY, 2, @D), '18:00', '3D',   'Y', 'PH004', 'CN02', 'P03'),
       ('SC0016', DATEADD(DAY, 2, @D), '20:00', '2D',   'N', 'PH003', 'CN04', 'P01'),
       ('SC0017', DATEADD(DAY, 3, @D), '19:30', '2D',   'N', 'PH006', 'CN05', 'P01'),
       ('SC0018', DATEADD(DAY, 3, @D), '10:00', '2D',   'Y', 'PH004', 'CN01', 'P02'),
       ('SC0019', DATEADD(DAY, 5, @D), '20:00', '2D',   'N', 'PH002', 'CN02', 'P01'),
       ('SC0020', DATEADD(DAY, 7, @D), '19:00', 'IMAX', 'N', 'PH003', 'CN03', 'P01');

-- Bảng giá: 3 định dạng × 3 loại ghế × 3 loại ngày × 3 đối tượng = 81 dòng, mã BG001–BG081.
-- Giá = gốc theo định dạng + phụ thu ghế + phụ thu ngày − giảm theo đối tượng.
INSERT dbo.BANG_GIA (MaBangGia, GiaNiemYet, LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu)
SELECT CONCAT('BG', RIGHT(CONCAT('00', ROW_NUMBER() OVER (ORDER BY dd.Thu, g.Thu, n.Thu, k.Thu)), 3)),
       dd.Goc + g.Them + n.Them - k.Giam,
       g.LoaiGhe, n.LoaiNgay, k.DoiTuong, dd.DinhDang
FROM       (VALUES (1, '2D', 75000), (2, '3D', 95000), (3, 'IMAX', 140000))                 AS dd (Thu, DinhDang, Goc)
CROSS JOIN (VALUES (1, 'THUONG', 0), (2, 'VIP', 15000), (3, 'SWEETBOX', 40000))             AS g  (Thu, LoaiGhe, Them)
CROSS JOIN (VALUES (1, 'NGAY_THUONG', 0), (2, 'CUOI_TUAN', 10000), (3, 'NGAY_LE', 20000))   AS n  (Thu, LoaiNgay, Them)
CROSS JOIN (VALUES (1, 'NGUOI_LON', 0), (2, 'HSSV', 15000), (3, 'TRE_EM', 25000))           AS k  (Thu, DoiTuong, Giam);
GO

/* =====================================================================
   Bước 7. KHUYEN_MAI (4 voucher, 2 thẻ quà), NHAN_KHUYEN_MAI
   ===================================================================== */
PRINT N'08_seed: bước 7 - khuyến mãi';
INSERT dbo.KHUYEN_MAI (MaKhuyenMai, Ten, MoTa, NgayBatDau, NgayKetThuc, LoaiVoucher, GiaTriUuDai, ThongTinQua)
VALUES ('KM001', N'Chào thành viên mới', N'Giảm 10% tổng đơn.',                           '2026-01-01', '2026-12-31', 'PHAN_TRAM',    10,    NULL),
       ('KM002', N'Thứ Tư vui vẻ',       N'Giảm 20.000 đ cho một đơn.',                   '2026-01-01', '2026-12-31', 'TIEN_CO_DINH', 20000, NULL),
       ('KM003', N'Ưu đãi hè 2026',      N'Giảm 15% tổng đơn trong mùa hè (đã hết hạn).', '2026-06-01', '2026-08-31', 'PHAN_TRAM',    15,    NULL),
       ('KM004', N'IMAX cuối năm',       N'Giảm 50.000 đ cho một đơn.',                   '2026-11-01', '2027-01-31', 'TIEN_CO_DINH', 50000, NULL),
       ('KM005', N'Quà sinh nhật',       N'Thẻ quà tặng dành cho thành viên.',            '2026-01-01', '2026-12-31', NULL, NULL, N'Tặng 1 bắp rang ngọt cỡ vừa'),
       ('KM006', N'Quà mùa Avatar',      N'Thẻ quà dịp ra mắt Avatar.',                   '2026-06-01', '2026-07-31', NULL, NULL, N'Tặng 1 ly nước hình Avatar');

INSERT dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai)
VALUES ('ND011', 'KM003'), ('ND011', 'KM005'),
       ('ND012', 'KM001'),
       ('ND013', 'KM002'),
       ('ND014', 'KM004'), ('ND014', 'KM006'),
       ('ND015', 'KM003'),
       ('ND016', 'KM001');
GO

/* =====================================================================
   Bước 8. Đơn đã thanh toán trong quá khứ (cờ NAP_LICH_SU), 18 đơn DH0001–DH0018
   Đúng vòng đời: tạo đơn CHO_THANH_TOAN (giờ đặt trước giờ chiếu) → thêm vé → thêm combo
   → chuyển DA_THANH_TOAN. Cờ chỉ bỏ qua kiểm "thanh toán trong T phút" (Hợp đồng mục 7).
   Giá vé lấy từ BANG_GIA theo loại ghế, định dạng, loại ngày của suất và đối tượng, nên luôn khớp RB5.
   TongTien do trigger câu 2.2.2 tự tính rồi chốt khi thanh toán.
   ===================================================================== */
PRINT N'08_seed: bước 8 - đơn đã thanh toán trong quá khứ';
INSERT dbo.DON_HANG (MaDonHang, ThoiGianDat, MaKhachHang, MaKhuyenMai)
VALUES ('DH0001', '2026-01-09 20:15:00', 'ND011', NULL),
       ('DH0002', '2026-03-05 21:00:00', 'ND011', NULL),
       ('DH0003', '2026-04-17 12:30:00', 'ND011', NULL),
       ('DH0004', '2026-06-18 09:45:00', 'ND011', NULL),
       ('DH0005', '2026-08-21 22:10:00', 'ND011', 'KM003'),
       ('DH0006', '2026-09-10 19:00:00', 'ND011', NULL),
       ('DH0007', '2026-10-16 08:30:00', 'ND011', NULL),
       ('DH0008', '2026-11-13 21:20:00', 'ND011', NULL),
       ('DH0009', '2026-02-12 10:00:00', 'ND012', NULL),
       ('DH0010', '2026-05-22 20:00:00', 'ND012', NULL),
       ('DH0011', '2026-07-15 08:00:00', 'ND012', 'KM001'),
       ('DH0012', '2026-03-06 18:00:00', 'ND013', NULL),
       ('DH0013', '2026-09-11 11:00:00', 'ND013', 'KM002'),
       ('DH0014', '2026-06-19 15:30:00', 'ND014', 'KM006'),
       ('DH0015', '2026-11-12 09:00:00', 'ND014', NULL),
       ('DH0016', '2026-08-20 20:00:00', 'ND015', NULL),
       ('DH0017', '2026-10-15 13:00:00', 'ND015', NULL),
       ('DH0018', '2026-04-18 10:00:00', 'ND016', NULL);

INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
SELECT x.MaVe, bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong, x.SoGhe, x.MaDonHang, bg.MaBangGia
FROM (VALUES
    ('VE00001', 'DH0001', 'SC0001', 'C01', 'NGUOI_LON'),
    ('VE00002', 'DH0001', 'SC0001', 'C02', 'NGUOI_LON'),
    ('VE00003', 'DH0001', 'SC0001', 'C03', 'NGUOI_LON'),
    ('VE00004', 'DH0001', 'SC0001', 'C04', 'NGUOI_LON'),
    ('VE00005', 'DH0002', 'SC0003', 'C01', 'NGUOI_LON'),
    ('VE00006', 'DH0002', 'SC0003', 'C02', 'NGUOI_LON'),
    ('VE00007', 'DH0002', 'SC0003', 'C03', 'NGUOI_LON'),
    ('VE00008', 'DH0002', 'SC0003', 'C04', 'NGUOI_LON'),
    ('VE00009', 'DH0003', 'SC0004', 'C01', 'NGUOI_LON'),
    ('VE00010', 'DH0003', 'SC0004', 'C02', 'NGUOI_LON'),
    ('VE00011', 'DH0003', 'SC0004', 'C03', 'NGUOI_LON'),
    ('VE00012', 'DH0003', 'SC0004', 'C04', 'NGUOI_LON'),
    ('VE00013', 'DH0004', 'SC0006', 'C01', 'NGUOI_LON'),
    ('VE00014', 'DH0004', 'SC0006', 'C02', 'NGUOI_LON'),
    ('VE00015', 'DH0004', 'SC0006', 'C03', 'NGUOI_LON'),
    ('VE00016', 'DH0004', 'SC0006', 'C04', 'NGUOI_LON'),
    ('VE00017', 'DH0005', 'SC0008', 'C01', 'NGUOI_LON'),
    ('VE00018', 'DH0005', 'SC0008', 'C02', 'NGUOI_LON'),
    ('VE00019', 'DH0005', 'SC0008', 'C03', 'NGUOI_LON'),
    ('VE00020', 'DH0005', 'SC0008', 'C04', 'NGUOI_LON'),
    ('VE00021', 'DH0006', 'SC0009', 'C01', 'NGUOI_LON'),
    ('VE00022', 'DH0006', 'SC0009', 'C02', 'NGUOI_LON'),
    ('VE00023', 'DH0006', 'SC0009', 'C03', 'NGUOI_LON'),
    ('VE00024', 'DH0006', 'SC0009', 'C04', 'NGUOI_LON'),
    ('VE00025', 'DH0007', 'SC0010', 'C01', 'NGUOI_LON'),
    ('VE00026', 'DH0007', 'SC0010', 'C02', 'NGUOI_LON'),
    ('VE00027', 'DH0007', 'SC0010', 'C03', 'NGUOI_LON'),
    ('VE00028', 'DH0007', 'SC0010', 'C04', 'NGUOI_LON'),
    ('VE00029', 'DH0008', 'SC0011', 'C01', 'NGUOI_LON'),
    ('VE00030', 'DH0008', 'SC0011', 'C02', 'NGUOI_LON'),
    ('VE00031', 'DH0008', 'SC0011', 'C03', 'NGUOI_LON'),
    ('VE00032', 'DH0008', 'SC0011', 'C04', 'NGUOI_LON'),
    ('VE00033', 'DH0009', 'SC0002', 'C01', 'NGUOI_LON'),
    ('VE00034', 'DH0009', 'SC0002', 'C02', 'NGUOI_LON'),
    ('VE00035', 'DH0009', 'SC0002', 'C03', 'NGUOI_LON'),
    ('VE00036', 'DH0009', 'SC0002', 'C04', 'NGUOI_LON'),
    ('VE00037', 'DH0010', 'SC0005', 'C05', 'NGUOI_LON'),
    ('VE00038', 'DH0010', 'SC0005', 'C06', 'NGUOI_LON'),
    ('VE00039', 'DH0011', 'SC0007', 'A01', 'NGUOI_LON'),
    ('VE00040', 'DH0011', 'SC0007', 'A02', 'NGUOI_LON'),
    ('VE00041', 'DH0012', 'SC0003', 'A01', 'NGUOI_LON'),
    ('VE00042', 'DH0012', 'SC0003', 'A02', 'NGUOI_LON'),
    ('VE00043', 'DH0013', 'SC0009', 'B01', 'HSSV'),
    ('VE00044', 'DH0013', 'SC0009', 'B02', 'HSSV'),
    ('VE00045', 'DH0014', 'SC0006', 'B03', 'NGUOI_LON'),
    ('VE00046', 'DH0014', 'SC0006', 'B04', 'TRE_EM'),
    ('VE00047', 'DH0015', 'SC0011', 'A05', 'NGUOI_LON'),
    ('VE00048', 'DH0015', 'SC0011', 'A06', 'NGUOI_LON'),
    ('VE00049', 'DH0016', 'SC0008', 'B01', 'NGUOI_LON'),
    ('VE00050', 'DH0016', 'SC0008', 'B02', 'NGUOI_LON'),
    ('VE00051', 'DH0016', 'SC0008', 'B03', 'NGUOI_LON'),
    ('VE00052', 'DH0017', 'SC0010', 'A01', 'NGUOI_LON'),
    ('VE00053', 'DH0017', 'SC0010', 'A02', 'NGUOI_LON'),
    ('VE00054', 'DH0018', 'SC0004', 'A05', 'NGUOI_LON')
) AS x (MaVe, MaDonHang, MaSuatChieu, SoGhe, DoiTuong)
JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = x.MaSuatChieu
JOIN dbo.GHE        AS g  ON g.MaChiNhanh = sc.MaChiNhanh AND g.MaPhong = sc.MaPhong AND g.SoGhe = x.SoGhe
JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = g.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
                         AND bg.DoiTuongKhachHang = x.DoiTuong AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu);
-- Mỗi vé phải khớp đúng một ghế và một dòng bảng giá; thiếu dòng nào là dữ liệu viết sai
IF (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang IN ('DH0001', 'DH0002', 'DH0003', 'DH0004', 'DH0005', 'DH0006', 'DH0007', 'DH0008', 'DH0009', 'DH0010', 'DH0011', 'DH0012', 'DH0013', 'DH0014', 'DH0015', 'DH0016', 'DH0017', 'DH0018')) <> 54
    THROW 50000, N'08_seed: số vé của đơn lịch sử khác 54 (sai mã ghế, mã suất hoặc bảng giá)', 1;

INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong)
VALUES ('DH0001', 'CB02', 1),
       ('DH0002', 'CB02', 1),
       ('DH0003', 'CB02', 1),
       ('DH0004', 'CB02', 1),
       ('DH0005', 'CB02', 1),
       ('DH0006', 'CB02', 1),
       ('DH0007', 'CB02', 1),
       ('DH0008', 'CB02', 1),
       ('DH0009', 'CB03', 1),
       ('DH0010', 'CB02', 1),
       ('DH0011', 'CB01', 1),
       ('DH0017', 'CB04', 2);

EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 1;
UPDATE dh
SET dh.TrangThai = 'DA_THANH_TOAN', dh.PhuongThucThanhToan = x.PT
FROM dbo.DON_HANG AS dh
JOIN (VALUES ('DH0001', 'THE'),
           ('DH0002', 'MOMO'),
           ('DH0003', 'THE'),
           ('DH0004', 'ZALOPAY'),
           ('DH0005', 'MOMO'),
           ('DH0006', 'THE'),
           ('DH0007', 'THE'),
           ('DH0008', 'MOMO'),
           ('DH0009', 'TIEN_MAT'),
           ('DH0010', 'THE'),
           ('DH0011', 'ZALOPAY'),
           ('DH0012', 'TIEN_MAT'),
           ('DH0013', 'MOMO'),
           ('DH0014', 'THE'),
           ('DH0015', 'MOMO'),
           ('DH0016', 'TIEN_MAT'),
           ('DH0017', 'THE'),
           ('DH0018', 'TIEN_MAT')) AS x (MaDonHang, PT)
  ON x.MaDonHang = dh.MaDonHang;
EXEC sp_set_session_context @key = N'NAP_LICH_SU', @value = 0;
GO

/* =====================================================================
   Bước 9. Đơn hết hạn mẫu DH0019, DH0020: đặt từ 30 phút và 2 giờ trước, chưa thanh toán
   → sp_XuLyDonQuaHan chuyển sang HET_HAN, trigger xóa vé (ghế trống lại). DH0019 có gắn KM001:
   sau khi hết hạn, khuyến mãi được trả lại cho ND016 (chỉ mục UX_DonHang_KhuyenMai bỏ qua đơn HET_HAN).
   Thêm 3 đơn DH0021–DH0023 thanh toán ngay hôm nay cho suất SC0012, SC0014 để sơ đồ ghế có ghế đã bán.
   ===================================================================== */
PRINT N'08_seed: bước 9 - đơn hết hạn, đơn thanh toán hôm nay';
INSERT dbo.DON_HANG (MaDonHang, ThoiGianDat, MaKhachHang, MaKhuyenMai)
VALUES ('DH0019', DATEADD(MINUTE, -30, SYSDATETIME()), 'ND016', 'KM001'),
       ('DH0020', DATEADD(MINUTE, -120, SYSDATETIME()), 'ND014', NULL);

INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
SELECT x.MaVe, bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong, x.SoGhe, x.MaDonHang, bg.MaBangGia
FROM (VALUES
    ('VE00055', 'DH0019', 'SC0012', 'B05', 'NGUOI_LON'),
    ('VE00056', 'DH0020', 'SC0016', 'A01', 'NGUOI_LON')
) AS x (MaVe, MaDonHang, MaSuatChieu, SoGhe, DoiTuong)
JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = x.MaSuatChieu
JOIN dbo.GHE        AS g  ON g.MaChiNhanh = sc.MaChiNhanh AND g.MaPhong = sc.MaPhong AND g.SoGhe = x.SoGhe
JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = g.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
                         AND bg.DoiTuongKhachHang = x.DoiTuong AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu);
-- Mỗi vé phải khớp đúng một ghế và một dòng bảng giá; thiếu dòng nào là dữ liệu viết sai
IF (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang IN ('DH0019', 'DH0020')) <> 2
    THROW 50000, N'08_seed: số vé của đơn sắp hết hạn khác 2 (sai mã ghế, mã suất hoặc bảng giá)', 1;

DECLARE @kq TABLE (SoDonHetHan INT);
INSERT @kq EXEC dbo.sp_XuLyDonQuaHan;

INSERT dbo.DON_HANG (MaDonHang, ThoiGianDat, MaKhachHang, MaKhuyenMai)
VALUES ('DH0021', SYSDATETIME(), 'ND013', NULL),
       ('DH0022', SYSDATETIME(), 'ND015', NULL),
       ('DH0023', SYSDATETIME(), 'ND012', NULL);

INSERT dbo.VE (MaVe, GiaVe, MaSuatChieu, MaChiNhanh, MaPhong, SoGhe, MaDonHang, MaBangGia)
SELECT x.MaVe, bg.GiaNiemYet, sc.MaSuatChieu, sc.MaChiNhanh, sc.MaPhong, x.SoGhe, x.MaDonHang, bg.MaBangGia
FROM (VALUES
    ('VE00057', 'DH0021', 'SC0012', 'A03', 'NGUOI_LON'),
    ('VE00058', 'DH0021', 'SC0012', 'A04', 'NGUOI_LON'),
    ('VE00059', 'DH0022', 'SC0014', 'B05', 'NGUOI_LON'),
    ('VE00060', 'DH0023', 'SC0012', 'B01', 'NGUOI_LON'),
    ('VE00061', 'DH0023', 'SC0012', 'B02', 'NGUOI_LON'),
    ('VE00062', 'DH0023', 'SC0012', 'B03', 'NGUOI_LON')
) AS x (MaVe, MaDonHang, MaSuatChieu, SoGhe, DoiTuong)
JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = x.MaSuatChieu
JOIN dbo.GHE        AS g  ON g.MaChiNhanh = sc.MaChiNhanh AND g.MaPhong = sc.MaPhong AND g.SoGhe = x.SoGhe
JOIN dbo.BANG_GIA   AS bg ON bg.LoaiGhe = g.LoaiGhe AND bg.DinhDangChieu = sc.DinhDangChieu
                         AND bg.DoiTuongKhachHang = x.DoiTuong AND bg.LoaiNgay = dbo.fn_LoaiNgay(sc.NgayChieu);
-- Mỗi vé phải khớp đúng một ghế và một dòng bảng giá; thiếu dòng nào là dữ liệu viết sai
IF (SELECT COUNT(*) FROM dbo.VE WHERE MaDonHang IN ('DH0021', 'DH0022', 'DH0023')) <> 6
    THROW 50000, N'08_seed: số vé của đơn thanh toán hôm nay khác 6 (sai mã ghế, mã suất hoặc bảng giá)', 1;

INSERT dbo.CO_MUA_COMBO (MaDonHang, MaCombo, SoLuong)
VALUES ('DH0021', 'CB05', 1);

UPDATE dh
SET dh.TrangThai = 'DA_THANH_TOAN', dh.PhuongThucThanhToan = x.PT
FROM dbo.DON_HANG AS dh
JOIN (VALUES ('DH0021', 'THE'),
           ('DH0022', 'MOMO'),
           ('DH0023', 'TIEN_MAT')) AS x (MaDonHang, PT)
  ON x.MaDonHang = dh.MaDonHang;
GO

/* =====================================================================
   Bước 10. DANH_GIA_PHIM: chỉ khách đã có vé đã thanh toán của phim, đánh giá sau ngày chiếu (RB11)
   ===================================================================== */
PRINT N'08_seed: bước 10 - đánh giá phim';
INSERT dbo.DANH_GIA_PHIM (MaKhachHang, MaPhim, SoSao, NgayDanhGia, NoiDungNhanXet)
VALUES ('ND011', 'PH001', 5, '2026-01-11', N'Diễn xuất của Phương Anh Đào rất ấn tượng, kết phim day dứt.'),
       ('ND011', 'PH003', 4, '2026-03-08', N'Xem IMAX đáng tiền, âm thanh và hình ảnh rất đã.'),
       ('ND011', 'PH005', 5, '2026-06-21', N'Cảnh dưới nước đẹp, nên xem bản IMAX.'),
       ('ND012', 'PH004', 5, '2026-05-24', N'Phim dễ thương, hợp đi cùng gia đình.'),
       ('ND013', 'PH003', 4, '2026-03-09', N'Phim dài nhưng không bị chán.'),
       ('ND014', 'PH005', 3, '2026-06-22', N'Hình ảnh đẹp, nội dung hơi dài.'),
       ('ND015', 'PH007', 4, '2026-08-23', NULL);
GO

/* =====================================================================
   Bước 11. Kiểm tra sau khi nạp
   ===================================================================== */
PRINT N'08_seed: bước 11 - kiểm tra';
-- Tham gia toàn phần và chuyên biệt hóa: phải trả về 0 dòng
EXEC dbo.sp_KiemTraToanPhan;

-- Số dòng mỗi bảng (đề yêu cầu từ 5 dòng trở lên)
SELECT t.name AS Bang, SUM(p.rows) AS SoDong
FROM sys.tables AS t
JOIN sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY SoDong, t.name;

-- Chi tiêu năm 2026 theo khách (đối chiếu với fn_HangThanhVien)
SELECT dh.MaKhachHang, COUNT(*) AS SoDonDaThanhToan, SUM(CONVERT(BIGINT, dh.TongTien)) AS TongChiTieu,
       CASE WHEN SUM(CONVERT(BIGINT, dh.TongTien)) >= 4000000 AND COUNT(*) >= 8 THEN 'VVIP'
            WHEN SUM(CONVERT(BIGINT, dh.TongTien)) >= 1000000 AND COUNT(*) >= 3 THEN 'VIP'
            ELSE 'THUONG' END AS HangMongDoi
FROM dbo.DON_HANG AS dh
WHERE dh.TrangThai = 'DA_THANH_TOAN'
  AND dh.ThoiGianDat >= '2026-01-01' AND dh.ThoiGianDat < '2027-01-01'
GROUP BY dh.MaKhachHang
ORDER BY dh.MaKhachHang;

PRINT N'08_seed.sql: xong';
GO
SET NOEXEC OFF;   -- tắt lại nếu đầu file đã bật (CSDL có dữ liệu sẵn)
GO
