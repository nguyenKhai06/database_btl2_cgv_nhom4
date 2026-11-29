-- 04_tongtien.sql
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_Ve_TongTien
ON dbo.VE
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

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

CREATE OR ALTER TRIGGER dbo.trg_DonHang_TongTien
ON dbo.DON_HANG
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(MaKhuyenMai) AND NOT UPDATE(TrangThai) RETURN;

    UPDATE dh
    SET    dh.TongTien = t.TongTien
    FROM   dbo.DON_HANG      AS dh
    JOIN   inserted          AS i ON i.MaDonHang = dh.MaDonHang
    LEFT JOIN deleted        AS d ON d.MaDonHang = i.MaDonHang
    JOIN   dbo.v_TongTienDon AS t ON t.MaDonHang = dh.MaDonHang
    WHERE  dh.TongTien <> t.TongTien
      AND (
            (dh.TrangThai = 'CHO_THANH_TOAN'
             AND (d.MaDonHang IS NULL OR ISNULL(i.MaKhuyenMai, '') <> ISNULL(d.MaKhuyenMai, '')))
         OR (d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN')
          );
END;
GO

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
