-- run_all.sql: dựng lại toàn bộ CSDL từ đầu.
-- Cách chạy:
--   * SSMS: bật Query > SQLCMD Mode rồi Execute.
--   * Dòng lệnh (đứng trong thư mục sql/):
--       sqlcmd -S localhost -U sa -P <mật khẩu> -C -i run_all.sql
--     (dùng Windows Authentication thì thay -U ... -P ... bằng -E)
-- Thêm mỗi file trigger mới một dòng :r ở mục 03.
:on error exit

-- Chỉ mục UNIQUE lọc (UX_...) cần hai tùy chọn này bật, nếu không INSERT/UPDATE vào
-- CHI_NHANH, DON_HANG báo lỗi 1934. sqlcmd bản ODBC mặc định TẮT QUOTED_IDENTIFIER
-- (go-sqlcmd cài qua winget thì luôn bật). Đặt ở đầu để mọi thủ tục, hàm, trigger
-- tạo sau đó đều ghi nhớ giá trị ON.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

:r 00_create_db.sql
:r 01_schema.sql
:r 02_helpers.sql

-- 03: trigger, mỗi file một dòng
:r 03_triggers/trg_DonHang_TrangThai.sql
:r 03_triggers/trg_Ve_RangBuoc.sql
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
