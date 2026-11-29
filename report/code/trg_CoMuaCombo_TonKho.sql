-- trg_CoMuaCombo_TonKho: RB6 (combo bán tại chi nhánh, đủ tồn kho), câu 1.1 → 53001, 53002, 53003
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

    SELECT TOP (1) @dh = dh.MaDonHang, @cb = i.MaCombo, @tt = dh.TrangThai
    FROM inserted AS i
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = i.MaDonHang
    WHERE dh.TrangThai <> 'CHO_THANH_TOAN';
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

    DECLARE @ChiNhanhDon TABLE (MaDonHang VARCHAR(10) PRIMARY KEY, MaChiNhanh VARCHAR(10));
    INSERT @ChiNhanhDon (MaDonHang, MaChiNhanh)
    SELECT v.MaDonHang, MIN(v.MaChiNhanh)
    FROM dbo.VE AS v
    WHERE v.MaDonHang IN (SELECT MaDonHang FROM inserted)
    GROUP BY v.MaDonHang;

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
