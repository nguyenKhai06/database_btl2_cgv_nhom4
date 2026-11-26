-- 03_triggers/trg_CoMuaCombo_TonKho.sql  (Người 3)
-- Câu 1.1: RB6 (phần 1) - combo trong đơn phải bán tại chi nhánh của suất chiếu và đủ tồn kho.
-- Quy ước: Hợp đồng chung mục 4d (trigger #19), 5 (mã 53001, 53002, 53003), 6b (mẫu trigger).
--
-- Kiểm khi thêm/sửa một dòng CO_MUA_COMBO:
--   (1) đơn của combo phải đang CHO_THANH_TOAN (đơn đã thanh toán hay hết hạn là đã chốt)   → 53003
--   (2) đơn phải có vé, vì chi nhánh của đơn = chi nhánh của suất chiếu trong vé
--       (RB1 bảo đảm mọi vé một đơn cùng một suất, nên một đơn chỉ có một chi nhánh)      → 53001
--   (3) combo phải có trong DUOC_BAN_TAI của chi nhánh đó                                  → 53001
--   (4) SoLuong không vượt SoLuongTonKho của combo ở chi nhánh đó                          → 53002
-- Tồn kho CHƯA bị trừ ở bước này (đơn chờ có thể hết hạn). Trừ kho khi thanh toán do
-- trg_DonHang_TruKhoCombo làm, và trigger đó kiểm lại tồn kho một lần nữa.
--
-- Các DML có thể vi phạm RB6 phần này: INSERT CO_MUA_COMBO; UPDATE CO_MUA_COMBO (SoLuong, MaCombo, MaDonHang).
-- Giới hạn đã biết: đổi vé của đơn sang suất ở chi nhánh khác sau khi đã có combo không bị chặn ở đây
-- (đơn chỉ có một suất nên chỉ xảy ra khi xóa hết vé rồi thêm vé mới); trigger trừ kho vẫn kiểm lại
-- combo có bán ở chi nhánh lúc thanh toán.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_CoMuaCombo_TonKho
ON dbo.CO_MUA_COMBO
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @dh VARCHAR(10), @cb VARCHAR(10), @cn VARCHAR(10), @tt VARCHAR(14),
            @sl INT, @ton INT, @msg NVARCHAR(400);

    /* ---------- (1) Chỉ thêm/sửa combo của đơn đang CHO_THANH_TOAN (53003) ---------- */
    -- Đơn mới của dòng combo (sau khi sửa) ...
    SELECT TOP (1) @dh = dh.MaDonHang, @cb = i.MaCombo, @tt = dh.TrangThai
    FROM inserted AS i
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = i.MaDonHang
    WHERE dh.TrangThai <> 'CHO_THANH_TOAN';
    -- ... và đơn cũ (trường hợp sửa MaDonHang để chuyển combo ra khỏi một đơn đã chốt)
    IF @dh IS NULL
        SELECT TOP (1) @dh = dh.MaDonHang, @cb = d.MaCombo, @tt = dh.TrangThai
        FROM deleted AS d
        JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = d.MaDonHang
        WHERE dh.TrangThai <> 'CHO_THANH_TOAN';

    IF @dh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Combo: chỉ được thêm hoặc sửa combo của đơn đang CHO_THANH_TOAN (đơn ', @dh,
                          N' đang là ', @tt, N', combo ', @cb, N')');
        ROLLBACK;
        THROW 53003, @msg, 1;
    END

    -- Chi nhánh của từng đơn liên quan, suy ra từ vé (một đơn chỉ một suất nên một chi nhánh)
    DECLARE @ChiNhanhDon TABLE (MaDonHang VARCHAR(10) PRIMARY KEY, MaChiNhanh VARCHAR(10));
    INSERT @ChiNhanhDon (MaDonHang, MaChiNhanh)
    SELECT v.MaDonHang, MIN(v.MaChiNhanh)
    FROM dbo.VE AS v
    WHERE v.MaDonHang IN (SELECT MaDonHang FROM inserted)
    GROUP BY v.MaDonHang;

    /* ---------- (2) Đơn chưa có vé thì chưa biết chi nhánh (53001) ---------- */
    SET @dh = NULL;
    SELECT TOP (1) @dh = i.MaDonHang, @cb = i.MaCombo
    FROM inserted AS i
    WHERE NOT EXISTS (SELECT 1 FROM @ChiNhanhDon AS c WHERE c.MaDonHang = i.MaDonHang);

    IF @dh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Combo: đơn ', @dh, N' chưa có vé nên chưa xác định được chi nhánh để bán combo ',
                          @cb, N'; hãy chọn vé trước');
        ROLLBACK;
        THROW 53001, @msg, 1;
    END

    /* ---------- (3) Combo phải đang bán tại chi nhánh của suất chiếu (53001) ---------- */
    SET @dh = NULL;
    SELECT TOP (1) @dh = i.MaDonHang, @cb = i.MaCombo, @cn = c.MaChiNhanh
    FROM inserted AS i
    JOIN @ChiNhanhDon AS c ON c.MaDonHang = i.MaDonHang
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DUOC_BAN_TAI AS b
                      WHERE b.MaChiNhanh = c.MaChiNhanh AND b.MaCombo = i.MaCombo);

    IF @dh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Combo: ', @cb, N' không bán tại chi nhánh ', @cn,
                          N' của suất chiếu trong đơn ', @dh);
        ROLLBACK;
        THROW 53001, @msg, 1;
    END

    /* ---------- (4) Số lượng không vượt tồn kho của chi nhánh (53002) ---------- */
    SET @dh = NULL;
    SELECT TOP (1) @dh = i.MaDonHang, @cb = i.MaCombo, @cn = b.MaChiNhanh,
                   @sl = i.SoLuong, @ton = b.SoLuongTonKho
    FROM inserted AS i
    JOIN @ChiNhanhDon     AS c ON c.MaDonHang = i.MaDonHang
    JOIN dbo.DUOC_BAN_TAI AS b ON b.MaChiNhanh = c.MaChiNhanh AND b.MaCombo = i.MaCombo
    WHERE i.SoLuong > b.SoLuongTonKho;

    IF @dh IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Combo: ', @cb, N' tại ', @cn, N' chỉ còn ', @ton, N' phần, đơn ', @dh,
                          N' cần ', @sl, N' phần');
        ROLLBACK;
        THROW 53002, @msg, 1;
    END
END;
GO
