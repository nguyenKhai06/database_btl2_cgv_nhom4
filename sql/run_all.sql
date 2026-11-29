-- run_all.sql: dựng toàn bộ CSDL, gồm câu 1.1, 1.2, 2.1, 2.2, 2.3, 2.4
-- Chạy ở chế độ SQLCMD (vì có :r): sqlcmd -S localhost -E -C -i run_all.sql
:on error exit

-- Bắt buộc ON cho chỉ mục lọc UX_ (thiếu sẽ báo lỗi 1934)
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

:r 00_create_db.sql
:r 01_schema.sql
:r 02_helpers.sql

:r 03_triggers/trg_DonHang_TrangThai.sql
:r 03_triggers/trg_Ve_RangBuoc.sql
:r 03_triggers/trg_Ve_KhongXoaVeDaBan.sql
:r 03_triggers/trg_SuatChieu_HopLe.sql
:r 03_triggers/trg_BoPhim_NgayKhoiChieu.sql
:r 03_triggers/trg_DinhDangPhim_Xoa.sql
:r 03_triggers/trg_PhongChieu_LoaiPhong.sql
:r 03_triggers/trg_NhanVien_PhanCap.sql
:r 03_triggers/trg_ChiNhanh_QuanLy.sql
:r 03_triggers/trg_KhachHang_RoiNhau.sql
:r 03_triggers/trg_PhongChieu_XoaCuoi.sql
:r 03_triggers/trg_Ghe_XoaCuoi.sql
:r 03_triggers/trg_SuatChieu_KhongChongLap.sql
:r 03_triggers/trg_BoPhim_ThoiLuong.sql
:r 03_triggers/trg_CoMuaCombo_TonKho.sql
:r 03_triggers/trg_CoMuaCombo_KhongXoa.sql
:r 03_triggers/trg_DonHang_TruKhoCombo.sql
:r 03_triggers/trg_DonHang_KhuyenMaiConHan.sql
:r 03_triggers/trg_KhuyenMai_ThoiHan.sql
:r 03_triggers/trg_DanhGiaPhim_DieuKien.sql
:r 03_triggers/trg_DangKyCa_KhongTrung.sql
:r 03_triggers/trg_CaTruc_KhongTrung.sql

:r 04_tongtien.sql
:r 05_crud_suatchieu.sql
:r 06_procs.sql
:r 07_functions.sql
:r 08_seed.sql

PRINT N'run_all.sql: xong';
GO
