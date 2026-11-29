-- 01_schema.sql: câu 1.1, 25 bảng và các ràng buộc khai báo (PK, FK, UNIQUE, CHECK, DEFAULT)
USE CGV_Nhom4;
GO
-- Bắt buộc ON cho chỉ mục lọc UX_ (thiếu sẽ báo lỗi 1934)
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE TABLE dbo.CHI_NHANH (
    MaChiNhanh    VARCHAR(10)   NOT NULL,
    TenRap        NVARCHAR(100) NOT NULL,
    DiaChi        NVARCHAR(200) NOT NULL,
    MaNVQuanLy    VARCHAR(10)   NULL,
    NgayNhanChuc  DATE          NULL,
    CONSTRAINT PK_ChiNhanh        PRIMARY KEY (MaChiNhanh),
    CONSTRAINT UQ_ChiNhanh_TenRap UNIQUE (TenRap),
    CONSTRAINT UQ_ChiNhanh_DiaChi UNIQUE (DiaChi),
    CONSTRAINT CK_ChiNhanh_QuanLy CHECK (
        (MaNVQuanLy IS NULL     AND NgayNhanChuc IS NULL) OR
        (MaNVQuanLy IS NOT NULL AND NgayNhanChuc IS NOT NULL))
);
GO

CREATE TABLE dbo.NGUOI_DUNG (
    MaNguoiDung  VARCHAR(10)   NOT NULL,
    MatKhau      VARCHAR(255)  NOT NULL,
    Ten          NVARCHAR(100) NOT NULL,
    NgaySinh     TINYINT       NULL,
    ThangSinh    TINYINT       NULL,
    NamSinh      SMALLINT      NULL,
    GioiTinh     VARCHAR(4)    NULL,
    SDT          VARCHAR(10)   NOT NULL,
    Email        VARCHAR(100)  NOT NULL,
    DiaChi       NVARCHAR(200) NULL,
    CONSTRAINT PK_NguoiDung           PRIMARY KEY (MaNguoiDung),
    CONSTRAINT UQ_NguoiDung_SDT       UNIQUE (SDT),
    CONSTRAINT UQ_NguoiDung_Email     UNIQUE (Email),
    CONSTRAINT CK_NguoiDung_NgaySinh  CHECK (NgaySinh BETWEEN 1 AND 31),
    CONSTRAINT CK_NguoiDung_ThangSinh CHECK (ThangSinh BETWEEN 1 AND 12),
    CONSTRAINT CK_NguoiDung_NamSinh   CHECK (NamSinh BETWEEN 1900 AND YEAR(SYSDATETIME())),
    CONSTRAINT CK_NguoiDung_NgayHopLe CHECK (
        NgaySinh IS NULL OR ThangSinh IS NULL OR
        TRY_CONVERT(DATE,
            CONCAT(COALESCE(NamSinh, 2000),
                   RIGHT(CONCAT('0', ThangSinh), 2),
                   RIGHT(CONCAT('0', NgaySinh), 2)), 112) IS NOT NULL),
    CONSTRAINT CK_NguoiDung_GioiTinh  CHECK (GioiTinh IN ('NAM', 'NU', 'KHAC')),
    CONSTRAINT CK_NguoiDung_SDT       CHECK (SDT LIKE '0' + REPLICATE('[0-9]', 9)),
    CONSTRAINT CK_NguoiDung_Email     CHECK (Email LIKE '%@%._%')
);
GO

CREATE TABLE dbo.NHAN_VIEN (
    MaNhanVien  VARCHAR(10) NOT NULL,
    CCCD        CHAR(12)    NOT NULL,
    Luong       INT         NOT NULL,
    MaQuanLy    VARCHAR(10) NULL,
    MaChiNhanh  VARCHAR(10) NOT NULL,
    CONSTRAINT PK_NhanVien            PRIMARY KEY (MaNhanVien),
    CONSTRAINT FK_NhanVien_NguoiDung  FOREIGN KEY (MaNhanVien) REFERENCES dbo.NGUOI_DUNG (MaNguoiDung),
    CONSTRAINT FK_NhanVien_QuanLy     FOREIGN KEY (MaQuanLy)   REFERENCES dbo.NHAN_VIEN (MaNhanVien),
    CONSTRAINT FK_NhanVien_ChiNhanh   FOREIGN KEY (MaChiNhanh) REFERENCES dbo.CHI_NHANH (MaChiNhanh),
    CONSTRAINT UQ_NhanVien_CCCD       UNIQUE (CCCD),
    CONSTRAINT CK_NhanVien_CCCD       CHECK (CCCD LIKE REPLICATE('[0-9]', 12)),
    CONSTRAINT CK_NhanVien_Luong      CHECK (Luong >= 0),
    CONSTRAINT CK_NhanVien_QuanLy     CHECK (MaQuanLy <> MaNhanVien)
);
GO

CREATE TABLE dbo.KHACH_HANG (
    MaKhachHang VARCHAR(10) NOT NULL,
    CONSTRAINT PK_KhachHang           PRIMARY KEY (MaKhachHang),
    CONSTRAINT FK_KhachHang_NguoiDung FOREIGN KEY (MaKhachHang) REFERENCES dbo.NGUOI_DUNG (MaNguoiDung)
);
GO

CREATE TABLE dbo.CA_TRUC (
    MaCaTruc    VARCHAR(10) NOT NULL,
    NgayTruc    DATE        NOT NULL,
    GioBatDau   TIME(0)     NOT NULL,
    GioKetThuc  TIME(0)     NOT NULL,
    CONSTRAINT PK_CaTruc    PRIMARY KEY (MaCaTruc),
    CONSTRAINT CK_CaTruc_Gio CHECK (GioBatDau < GioKetThuc)
);
GO

CREATE TABLE dbo.DANG_KY_CA (
    MaCaTruc    VARCHAR(10) NOT NULL,
    MaNhanVien  VARCHAR(10) NOT NULL,
    CONSTRAINT PK_DangKyCa          PRIMARY KEY (MaCaTruc, MaNhanVien),
    CONSTRAINT FK_DangKyCa_CaTruc   FOREIGN KEY (MaCaTruc)   REFERENCES dbo.CA_TRUC (MaCaTruc),
    CONSTRAINT FK_DangKyCa_NhanVien FOREIGN KEY (MaNhanVien) REFERENCES dbo.NHAN_VIEN (MaNhanVien)
);
GO

CREATE TABLE dbo.THE_THANH_VIEN (
    MaThe        VARCHAR(10) NOT NULL,
    Diem         INT         NOT NULL CONSTRAINT DF_TheThanhVien_Diem       DEFAULT 0,
    NgayDangKy   DATE        NOT NULL CONSTRAINT DF_TheThanhVien_NgayDangKy DEFAULT CAST(SYSDATETIME() AS DATE),
    MaKhachHang  VARCHAR(10) NOT NULL,
    CONSTRAINT PK_TheThanhVien             PRIMARY KEY (MaThe),
    CONSTRAINT UQ_TheThanhVien_MaKhachHang UNIQUE (MaKhachHang),
    CONSTRAINT FK_TheThanhVien_KhachHang   FOREIGN KEY (MaKhachHang) REFERENCES dbo.KHACH_HANG (MaKhachHang),
    CONSTRAINT CK_TheThanhVien_Diem        CHECK (Diem >= 0)
);
GO

CREATE TABLE dbo.SDT_CHI_NHANH (
    SDT         VARCHAR(10) NOT NULL,
    MaChiNhanh  VARCHAR(10) NOT NULL,
    CONSTRAINT PK_SdtChiNhanh          PRIMARY KEY (SDT),
    CONSTRAINT FK_SdtChiNhanh_ChiNhanh FOREIGN KEY (MaChiNhanh) REFERENCES dbo.CHI_NHANH (MaChiNhanh),
    CONSTRAINT CK_SdtChiNhanh_SDT      CHECK (SDT LIKE REPLICATE('[0-9]', 10))
);
GO

CREATE TABLE dbo.PHONG_CHIEU (
    MaChiNhanh  VARCHAR(10) NOT NULL,
    MaPhong     VARCHAR(5)  NOT NULL,
    LoaiPhong   VARCHAR(4)  NOT NULL,
    CONSTRAINT PK_PhongChieu           PRIMARY KEY (MaChiNhanh, MaPhong),
    CONSTRAINT FK_PhongChieu_ChiNhanh  FOREIGN KEY (MaChiNhanh) REFERENCES dbo.CHI_NHANH (MaChiNhanh),
    CONSTRAINT CK_PhongChieu_LoaiPhong CHECK (LoaiPhong IN ('2D', '3D', 'IMAX'))
);
GO

CREATE TABLE dbo.GHE (
    MaChiNhanh  VARCHAR(10) NOT NULL,
    MaPhong     VARCHAR(5)  NOT NULL,
    SoGhe       VARCHAR(4)  NOT NULL,
    LoaiGhe     VARCHAR(8)  NOT NULL,
    CONSTRAINT PK_Ghe            PRIMARY KEY (MaChiNhanh, MaPhong, SoGhe),
    CONSTRAINT FK_Ghe_PhongChieu FOREIGN KEY (MaChiNhanh, MaPhong)
                                 REFERENCES dbo.PHONG_CHIEU (MaChiNhanh, MaPhong),
    CONSTRAINT CK_Ghe_SoGhe      CHECK (SoGhe LIKE '[A-Z][0-9][0-9]'),
    CONSTRAINT CK_Ghe_LoaiGhe    CHECK (LoaiGhe IN ('THUONG', 'VIP', 'SWEETBOX'))
);
GO

CREATE TABLE dbo.COMBO (
    MaCombo  VARCHAR(10)   NOT NULL,
    Ten      NVARCHAR(100) NOT NULL,
    Gia      INT           NOT NULL,
    Loai     VARCHAR(4)    NOT NULL,
    CONSTRAINT PK_Combo      PRIMARY KEY (MaCombo),
    CONSTRAINT CK_Combo_Gia  CHECK (Gia >= 0),
    CONSTRAINT CK_Combo_Loai CHECK (Loai IN ('DON', 'DOI', 'NHOM'))
);
GO

CREATE TABLE dbo.DUOC_BAN_TAI (
    MaChiNhanh     VARCHAR(10) NOT NULL,
    MaCombo        VARCHAR(10) NOT NULL,
    SoLuongTonKho  INT         NOT NULL CONSTRAINT DF_DuocBanTai_SoLuongTonKho DEFAULT 0,
    CONSTRAINT PK_DuocBanTai          PRIMARY KEY (MaChiNhanh, MaCombo),
    CONSTRAINT FK_DuocBanTai_ChiNhanh FOREIGN KEY (MaChiNhanh) REFERENCES dbo.CHI_NHANH (MaChiNhanh),
    CONSTRAINT FK_DuocBanTai_Combo    FOREIGN KEY (MaCombo)    REFERENCES dbo.COMBO (MaCombo),
    CONSTRAINT CK_DuocBanTai_TonKho   CHECK (SoLuongTonKho >= 0)
);
GO

CREATE TABLE dbo.BO_PHIM (
    MaPhim         VARCHAR(10)    NOT NULL,
    TenPhim        NVARCHAR(200)  NOT NULL,
    ThoiLuong      INT            NOT NULL,
    NgayKhoiChieu  DATE           NOT NULL,
    NgonNgu        NVARCHAR(50)   NOT NULL,
    MoTaNgan       NVARCHAR(1000) NULL,
    Rated          VARCHAR(3)     NOT NULL,
    CONSTRAINT PK_BoPhim           PRIMARY KEY (MaPhim),
    CONSTRAINT CK_BoPhim_ThoiLuong CHECK (ThoiLuong > 0),
    CONSTRAINT CK_BoPhim_Rated     CHECK (Rated IN ('P', 'K', 'T13', 'T16', 'T18', 'C'))
);
GO

CREATE TABLE dbo.THE_LOAI_PHIM (
    MaPhim   VARCHAR(10)  NOT NULL,
    TheLoai  NVARCHAR(50) NOT NULL,
    CONSTRAINT PK_TheLoaiPhim        PRIMARY KEY (MaPhim, TheLoai),
    CONSTRAINT FK_TheLoaiPhim_BoPhim FOREIGN KEY (MaPhim) REFERENCES dbo.BO_PHIM (MaPhim)
);
GO

CREATE TABLE dbo.DAO_DIEN_PHIM (
    MaPhim      VARCHAR(10)   NOT NULL,
    TenDaoDien  NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_DaoDienPhim        PRIMARY KEY (MaPhim, TenDaoDien),
    CONSTRAINT FK_DaoDienPhim_BoPhim FOREIGN KEY (MaPhim) REFERENCES dbo.BO_PHIM (MaPhim)
);
GO

CREATE TABLE dbo.DIEN_VIEN_PHIM (
    MaPhim       VARCHAR(10)   NOT NULL,
    TenDienVien  NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_DienVienPhim        PRIMARY KEY (MaPhim, TenDienVien),
    CONSTRAINT FK_DienVienPhim_BoPhim FOREIGN KEY (MaPhim) REFERENCES dbo.BO_PHIM (MaPhim)
);
GO

CREATE TABLE dbo.DINH_DANG_PHIM (
    MaPhim    VARCHAR(10) NOT NULL,
    DinhDang  VARCHAR(4)  NOT NULL,
    CONSTRAINT PK_DinhDangPhim          PRIMARY KEY (MaPhim, DinhDang),
    CONSTRAINT FK_DinhDangPhim_BoPhim   FOREIGN KEY (MaPhim) REFERENCES dbo.BO_PHIM (MaPhim),
    CONSTRAINT CK_DinhDangPhim_DinhDang CHECK (DinhDang IN ('2D', '3D', 'IMAX'))
);
GO

CREATE TABLE dbo.SUAT_CHIEU (
    MaSuatChieu    VARCHAR(10) NOT NULL,
    NgayChieu      DATE        NOT NULL,
    KhungGioChieu  TIME(0)     NOT NULL,
    DinhDangChieu  VARCHAR(4)  NOT NULL,
    LongTieng      CHAR(1)     NOT NULL CONSTRAINT DF_SuatChieu_LongTieng DEFAULT 'N',
    MaPhim         VARCHAR(10) NOT NULL,
    MaChiNhanh     VARCHAR(10) NOT NULL,
    MaPhong        VARCHAR(5)  NOT NULL,
    CONSTRAINT PK_SuatChieu            PRIMARY KEY (MaSuatChieu),
    -- RB2: đích của khóa ngoại ghép từ VE
    CONSTRAINT UQ_SuatChieu_Phong      UNIQUE (MaSuatChieu, MaChiNhanh, MaPhong),
    CONSTRAINT UQ_SuatChieu_KhungGio   UNIQUE (MaChiNhanh, MaPhong, NgayChieu, KhungGioChieu),
    CONSTRAINT FK_SuatChieu_BoPhim     FOREIGN KEY (MaPhim) REFERENCES dbo.BO_PHIM (MaPhim),
    CONSTRAINT FK_SuatChieu_PhongChieu FOREIGN KEY (MaChiNhanh, MaPhong)
                                       REFERENCES dbo.PHONG_CHIEU (MaChiNhanh, MaPhong),
    CONSTRAINT CK_SuatChieu_DinhDang   CHECK (DinhDangChieu IN ('2D', '3D', 'IMAX')),
    CONSTRAINT CK_SuatChieu_LongTieng  CHECK (LongTieng IN ('Y', 'N'))
);
GO

CREATE TABLE dbo.DANH_GIA_PHIM (
    MaKhachHang     VARCHAR(10)    NOT NULL,
    MaPhim          VARCHAR(10)    NOT NULL,
    SoSao           TINYINT        NOT NULL,
    NgayDanhGia     DATE           NOT NULL CONSTRAINT DF_DanhGiaPhim_NgayDanhGia DEFAULT CAST(SYSDATETIME() AS DATE),
    NoiDungNhanXet  NVARCHAR(1000) NULL,
    CONSTRAINT PK_DanhGiaPhim           PRIMARY KEY (MaKhachHang, MaPhim),
    CONSTRAINT FK_DanhGiaPhim_KhachHang FOREIGN KEY (MaKhachHang) REFERENCES dbo.KHACH_HANG (MaKhachHang),
    CONSTRAINT FK_DanhGiaPhim_BoPhim    FOREIGN KEY (MaPhim)      REFERENCES dbo.BO_PHIM (MaPhim),
    CONSTRAINT CK_DanhGiaPhim_SoSao     CHECK (SoSao BETWEEN 1 AND 5)
);
GO

CREATE TABLE dbo.KHUYEN_MAI (
    MaKhuyenMai  VARCHAR(10)    NOT NULL,
    Ten          NVARCHAR(100)  NOT NULL,
    MoTa         NVARCHAR(1000) NULL,
    NgayBatDau   DATE           NOT NULL,
    NgayKetThuc  DATE           NOT NULL,
    LoaiVoucher  VARCHAR(12)    NULL,
    GiaTriUuDai  INT            NULL,
    ThongTinQua  NVARCHAR(200)  NULL,
    CONSTRAINT PK_KhuyenMai             PRIMARY KEY (MaKhuyenMai),
    CONSTRAINT CK_KhuyenMai_Ngay        CHECK (NgayBatDau <= NgayKetThuc),
    CONSTRAINT CK_KhuyenMai_LoaiVoucher CHECK (LoaiVoucher IN ('PHAN_TRAM', 'TIEN_CO_DINH')),
    CONSTRAINT CK_KhuyenMai_GiaTri      CHECK (
        GiaTriUuDai > 0 AND (LoaiVoucher <> 'PHAN_TRAM' OR GiaTriUuDai <= 100)),
    CONSTRAINT CK_KhuyenMai_MotDang     CHECK (
        (LoaiVoucher IS NOT NULL AND GiaTriUuDai IS NOT NULL AND ThongTinQua IS NULL) OR
        (LoaiVoucher IS NULL     AND GiaTriUuDai IS NULL     AND ThongTinQua IS NOT NULL))
);
GO

CREATE TABLE dbo.NHAN_KHUYEN_MAI (
    MaKhachHang  VARCHAR(10) NOT NULL,
    MaKhuyenMai  VARCHAR(10) NOT NULL,
    CONSTRAINT PK_NhanKhuyenMai           PRIMARY KEY (MaKhachHang, MaKhuyenMai),
    CONSTRAINT FK_NhanKhuyenMai_KhachHang FOREIGN KEY (MaKhachHang) REFERENCES dbo.KHACH_HANG (MaKhachHang),
    CONSTRAINT FK_NhanKhuyenMai_KhuyenMai FOREIGN KEY (MaKhuyenMai) REFERENCES dbo.KHUYEN_MAI (MaKhuyenMai)
);
GO

CREATE TABLE dbo.DON_HANG (
    MaDonHang            VARCHAR(10)  NOT NULL,
    TrangThai            VARCHAR(14)  NOT NULL CONSTRAINT DF_DonHang_TrangThai   DEFAULT 'CHO_THANH_TOAN',
    ThoiGianDat          DATETIME2(0) NOT NULL CONSTRAINT DF_DonHang_ThoiGianDat DEFAULT SYSDATETIME(),
    PhuongThucThanhToan  VARCHAR(8)   NULL,
    MaKhachHang          VARCHAR(10)  NOT NULL,
    MaKhuyenMai          VARCHAR(10)  NULL,
    TongTien             INT          NOT NULL CONSTRAINT DF_DonHang_TongTien    DEFAULT 0,  -- câu 2.2.2
    CONSTRAINT PK_DonHang               PRIMARY KEY (MaDonHang),
    CONSTRAINT FK_DonHang_KhachHang     FOREIGN KEY (MaKhachHang) REFERENCES dbo.KHACH_HANG (MaKhachHang),
    -- RB7(a)
    CONSTRAINT FK_DonHang_NhanKhuyenMai FOREIGN KEY (MaKhachHang, MaKhuyenMai)
                                        REFERENCES dbo.NHAN_KHUYEN_MAI (MaKhachHang, MaKhuyenMai),
    CONSTRAINT CK_DonHang_TrangThai     CHECK (TrangThai IN ('CHO_THANH_TOAN', 'DA_THANH_TOAN', 'HET_HAN')),
    CONSTRAINT CK_DonHang_PhuongThuc    CHECK (PhuongThucThanhToan IN ('TIEN_MAT', 'THE', 'MOMO', 'ZALOPAY')),
    CONSTRAINT CK_DonHang_DaThanhToan   CHECK (TrangThai <> 'DA_THANH_TOAN' OR PhuongThucThanhToan IS NOT NULL),
    CONSTRAINT CK_DonHang_TongTien      CHECK (TongTien >= 0)
);
GO

CREATE TABLE dbo.CO_MUA_COMBO (
    MaDonHang  VARCHAR(10) NOT NULL,
    MaCombo    VARCHAR(10) NOT NULL,
    SoLuong    INT         NOT NULL,
    CONSTRAINT PK_CoMuaCombo         PRIMARY KEY (MaDonHang, MaCombo),
    CONSTRAINT FK_CoMuaCombo_DonHang FOREIGN KEY (MaDonHang) REFERENCES dbo.DON_HANG (MaDonHang),
    CONSTRAINT FK_CoMuaCombo_Combo   FOREIGN KEY (MaCombo)   REFERENCES dbo.COMBO (MaCombo),
    CONSTRAINT CK_CoMuaCombo_SoLuong CHECK (SoLuong > 0)
);
GO

CREATE TABLE dbo.BANG_GIA (
    MaBangGia          VARCHAR(10) NOT NULL,
    GiaNiemYet         INT         NOT NULL,
    LoaiGhe            VARCHAR(8)  NOT NULL,
    LoaiNgay           VARCHAR(11) NOT NULL,
    DoiTuongKhachHang  VARCHAR(9)  NOT NULL,
    DinhDangChieu      VARCHAR(4)  NOT NULL,
    CONSTRAINT PK_BangGia          PRIMARY KEY (MaBangGia),
    CONSTRAINT UQ_BangGia_TieuChi  UNIQUE (LoaiGhe, LoaiNgay, DoiTuongKhachHang, DinhDangChieu),
    CONSTRAINT CK_BangGia_Gia      CHECK (GiaNiemYet >= 0),
    CONSTRAINT CK_BangGia_LoaiGhe  CHECK (LoaiGhe IN ('THUONG', 'VIP', 'SWEETBOX')),
    CONSTRAINT CK_BangGia_LoaiNgay CHECK (LoaiNgay IN ('NGAY_THUONG', 'CUOI_TUAN', 'NGAY_LE')),
    CONSTRAINT CK_BangGia_DoiTuong CHECK (DoiTuongKhachHang IN ('NGUOI_LON', 'HSSV', 'TRE_EM')),
    CONSTRAINT CK_BangGia_DinhDang CHECK (DinhDangChieu IN ('2D', '3D', 'IMAX'))
);
GO

CREATE TABLE dbo.VE (
    MaVe          VARCHAR(10)  NOT NULL,
    ThoiGianInVe  DATETIME2(0) NULL,
    GiaVe         INT          NOT NULL,
    MaSuatChieu   VARCHAR(10)  NOT NULL,
    MaChiNhanh    VARCHAR(10)  NOT NULL,
    MaPhong       VARCHAR(5)   NOT NULL,
    SoGhe         VARCHAR(4)   NOT NULL,
    MaDonHang     VARCHAR(10)  NOT NULL,
    MaBangGia     VARCHAR(10)  NOT NULL,
    CONSTRAINT PK_Ve             PRIMARY KEY (MaVe),
    -- RB2: hai khóa ngoại ghép dùng chung MaChiNhanh, MaPhong
    CONSTRAINT FK_Ve_SuatChieu   FOREIGN KEY (MaSuatChieu, MaChiNhanh, MaPhong)
                                 REFERENCES dbo.SUAT_CHIEU (MaSuatChieu, MaChiNhanh, MaPhong),
    CONSTRAINT FK_Ve_Ghe         FOREIGN KEY (MaChiNhanh, MaPhong, SoGhe)
                                 REFERENCES dbo.GHE (MaChiNhanh, MaPhong, SoGhe),
    CONSTRAINT FK_Ve_DonHang     FOREIGN KEY (MaDonHang) REFERENCES dbo.DON_HANG (MaDonHang),
    CONSTRAINT FK_Ve_BangGia     FOREIGN KEY (MaBangGia) REFERENCES dbo.BANG_GIA (MaBangGia),
    -- RB2
    CONSTRAINT UQ_Ve_GheSuat     UNIQUE (MaSuatChieu, MaChiNhanh, MaPhong, SoGhe),
    CONSTRAINT CK_Ve_GiaVe       CHECK (GiaVe >= 0)
);
GO

-- Khóa ngoại vòng CHI_NHANH -> NHAN_VIEN: chỉ thêm được sau khi đã tạo NHAN_VIEN
ALTER TABLE dbo.CHI_NHANH
    ADD CONSTRAINT FK_ChiNhanh_NhanVien FOREIGN KEY (MaNVQuanLy) REFERENCES dbo.NHAN_VIEN (MaNhanVien);
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_ChiNhanh_QuanLy
    ON dbo.CHI_NHANH (MaNVQuanLy)
    WHERE MaNVQuanLy IS NOT NULL;
GO

-- RB7(c)
CREATE UNIQUE NONCLUSTERED INDEX UX_DonHang_KhuyenMai
    ON dbo.DON_HANG (MaKhachHang, MaKhuyenMai)
    WHERE MaKhuyenMai IS NOT NULL AND TrangThai <> 'HET_HAN';
GO

PRINT N'01_schema.sql: đã tạo 25 bảng';
GO
