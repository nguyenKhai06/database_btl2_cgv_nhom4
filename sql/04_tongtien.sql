-- 04_tongtien.sql  (Người 1)
-- Câu 2.2.2: 5 trigger tính thuộc tính dẫn xuất DON_HANG.TongTien (RB10).
-- Quy ước: Hợp đồng chung mục 4c (v_TongTienDon), 4d (trigger #3–#7), 6b.
--
-- Công thức nằm ở MỘT chỗ là view v_TongTienDon (02_helpers.sql):
--   TongTien = S − MucGiam,  S = tổng GiaVe các vé + tổng SoLuong × COMBO.Gia các combo
--   MucGiam: PHAN_TRAM → FLOOR(S × GiaTriUuDai / 100); TIEN_CO_DINH → MIN(GiaTriUuDai, S); thẻ quà / không KM → 0
-- Mỗi trigger chỉ làm 2 việc: (1) xác định đơn bị ảnh hưởng, (2) gán lại TongTien của các đơn đó từ view.
--
-- Các DML làm TongTien thay đổi (đề yêu cầu nêu rõ):
--   #3 trg_Ve_TongTien          INSERT / UPDATE (GiaVe, MaDonHang) / DELETE trên VE
--   #4 trg_CoMuaCombo_TongTien  INSERT / UPDATE (SoLuong, MaCombo, MaDonHang) / DELETE trên CO_MUA_COMBO
--   #5 trg_DonHang_TongTien     UPDATE MaKhuyenMai trên DON_HANG; đơn chuyển CHO_THANH_TOAN → DA_THANH_TOAN (chốt)
--   #6 trg_KhuyenMai_TongTien   UPDATE LoaiVoucher, GiaTriUuDai trên KHUYEN_MAI
--   #7 trg_Combo_TongTien       UPDATE Gia trên COMBO
--
-- Quy tắc: CHỈ tính lại đơn CHO_THANH_TOAN. Đơn DA_THANH_TOAN là hóa đơn đã chốt (tính lần cuối đúng lúc
-- thanh toán ở #5), đơn HET_HAN không tính lại; đổi giá combo hay khuyến mãi về sau không làm đổi số tiền cũ.
--
-- Thuộc tính dẫn xuất khác: TongTien dùng GiaVe, mà GiaVe được lưu sẵn và trg_Ve_RangBuoc bảo đảm bằng
-- GiaNiemYet ngay khi thêm/sửa vé, nên không có thuộc tính dẫn xuất nào cần tính trước TongTien.
--
-- Trigger gọi trigger: các trigger dưới đây ghi DON_HANG.TongTien, việc đó kích hoạt các trigger UPDATE khác
-- của DON_HANG (trg_DonHang_TrangThai, trg_DonHang_TongTien...). Các trigger đó đều thoát ngay khi cột chúng
-- quan tâm không bị đụng (mục 6b), nên không lặp vô hạn. Điều kiện "dh.TongTien <> t.TongTien" còn giúp bỏ qua
-- những đơn có số tiền không đổi, giảm số lần kích hoạt dây chuyền.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =====================================================================
   #3  VE · AFTER INSERT, UPDATE, DELETE
   Đơn bị ảnh hưởng = đơn của vé mới (inserted) ∪ đơn của vé cũ (deleted):
     - DELETE chỉ có deleted;
     - UPDATE chuyển vé từ đơn A sang đơn B làm đổi tiền CẢ HAI đơn.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Ve_TongTien
ON dbo.VE
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- UPDATE không đụng cột ảnh hưởng tới tiền (ví dụ chỉ gán ThoiGianInVe lúc thanh toán) thì thôi
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT UPDATE(GiaVe) AND NOT UPDATE(MaDonHang)
        RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TrangThai = 'CHO_THANH_TOAN'
      AND  dh.TongTien <> t.TongTien
      AND  dh.MaDonHang IN (SELECT MaDonHang FROM inserted
                            UNION
                            SELECT MaDonHang FROM deleted);
END;
GO

/* =====================================================================
   #4  CO_MUA_COMBO · AFTER INSERT, UPDATE, DELETE
   Giống #3: đơn của dòng mới ∪ đơn của dòng cũ.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_CoMuaCombo_TongTien
ON dbo.CO_MUA_COMBO
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT UPDATE(SoLuong) AND NOT UPDATE(MaCombo) AND NOT UPDATE(MaDonHang)
        RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TrangThai = 'CHO_THANH_TOAN'
      AND  dh.TongTien <> t.TongTien
      AND  dh.MaDonHang IN (SELECT MaDonHang FROM inserted
                            UNION
                            SELECT MaDonHang FROM deleted);
END;
GO

/* =====================================================================
   #5  DON_HANG · AFTER INSERT, UPDATE (MaKhuyenMai, TrangThai)
   Tính lại khi:
     (a) đơn đang chờ đổi khuyến mãi (kể cả bỏ khuyến mãi: NULL ↔ có giá trị), hoặc đơn mới tạo;
     (b) đơn vừa chuyển CHO_THANH_TOAN → DA_THANH_TOAN: tính LẦN CUỐI để chốt. Lúc trigger chạy,
         đơn đã mang trạng thái DA_THANH_TOAN nên phải nhận diện bằng cặp deleted/inserted.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_DonHang_TongTien
ON dbo.DON_HANG
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Bắt buộc: các trigger khác ghi TongTien sẽ kích hoạt trigger này; không đụng 2 cột này thì thoát ngay
    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(MaKhuyenMai) AND NOT UPDATE(TrangThai) RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   inserted          AS i ON i.MaDonHang = dh.MaDonHang
    LEFT JOIN deleted        AS d ON d.MaDonHang = i.MaDonHang      -- INSERT thì không có dòng cũ
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TongTien <> t.TongTien
      AND (
            -- (a) đơn đang chờ: mới tạo, hoặc khuyến mãi thay đổi.
            --     ISNULL để so được cả khi một bên là NULL (NULL <> 'KM001' cho ra UNKNOWN, không phải TRUE)
            (dh.TrangThai = 'CHO_THANH_TOAN'
             AND (d.MaDonHang IS NULL OR ISNULL(i.MaKhuyenMai, '') <> ISNULL(d.MaKhuyenMai, '')))
            -- (b) vừa thanh toán: chốt số tiền cuối cùng
         OR (d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN')
          );
END;
GO

/* =====================================================================
   #6  KHUYEN_MAI · AFTER UPDATE (LoaiVoucher, GiaTriUuDai)
   Đơn bị ảnh hưởng = đơn đang chờ có MaKhuyenMai là khuyến mãi vừa sửa.
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_KhuyenMai_TongTien
ON dbo.KHUYEN_MAI
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(LoaiVoucher) AND NOT UPDATE(GiaTriUuDai) RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TrangThai = 'CHO_THANH_TOAN'
      AND  dh.TongTien <> t.TongTien
      AND  dh.MaKhuyenMai IN (SELECT MaKhuyenMai FROM inserted);
END;
GO

/* =====================================================================
   #7  COMBO · AFTER UPDATE (Gia)
   inserted chỉ có combo, nên phải đi qua bảng trung gian CO_MUA_COMBO để tìm đơn:
     inserted (combo đổi giá) ──MaCombo──► CO_MUA_COMBO ──MaDonHang──► đơn cần tính lại
   ===================================================================== */
CREATE OR ALTER TRIGGER dbo.trg_Combo_TongTien
ON dbo.COMBO
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Gia) RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TrangThai = 'CHO_THANH_TOAN'
      AND  dh.TongTien <> t.TongTien
      AND  dh.MaDonHang IN (SELECT c.MaDonHang
                            FROM dbo.CO_MUA_COMBO AS c
                            JOIN inserted         AS i ON i.MaCombo = c.MaCombo);
END;
GO
