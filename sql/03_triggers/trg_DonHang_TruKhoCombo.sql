-- trg_DonHang_TruKhoCombo: RB6 trừ tồn kho combo khi thanh toán, câu 1.1 → 53001, 53002
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DonHang_TruKhoCombo
ON dbo.DON_HANG
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TrangThai) RETURN;

    DECLARE @cb VARCHAR(10), @cn VARCHAR(10), @can INT, @ton INT, @msg NVARCHAR(400);

    DECLARE @Tru TABLE (MaChiNhanh VARCHAR(10), MaCombo VARCHAR(10), SoLuong INT,
                        PRIMARY KEY (MaChiNhanh, MaCombo));
    INSERT @Tru (MaChiNhanh, MaCombo, SoLuong)
    SELECT cn.MaChiNhanh, c.MaCombo, SUM(c.SoLuong)
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    JOIN dbo.CO_MUA_COMBO AS c ON c.MaDonHang = i.MaDonHang
    JOIN (SELECT v.MaDonHang, MIN(v.MaChiNhanh) AS MaChiNhanh
          FROM dbo.VE AS v GROUP BY v.MaDonHang) AS cn ON cn.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN'
    GROUP BY cn.MaChiNhanh, c.MaCombo;

    IF NOT EXISTS (SELECT 1 FROM @Tru) RETURN;

    SELECT TOP (1) @cb = t.MaCombo, @cn = t.MaChiNhanh
    FROM @Tru AS t
    WHERE NOT EXISTS (SELECT 1 FROM dbo.DUOC_BAN_TAI AS b
                      WHERE b.MaChiNhanh = t.MaChiNhanh AND b.MaCombo = t.MaCombo);

    IF @cb IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: combo ', @cb, N' không còn bán tại chi nhánh ', @cn,
                          N', không thanh toán được');
        ROLLBACK;
        THROW 53001, @msg, 1;
    END

    SELECT TOP (1) @cb = t.MaCombo, @cn = t.MaChiNhanh, @can = t.SoLuong, @ton = b.SoLuongTonKho
    FROM @Tru AS t
    JOIN dbo.DUOC_BAN_TAI AS b ON b.MaChiNhanh = t.MaChiNhanh AND b.MaCombo = t.MaCombo
    WHERE t.SoLuong > b.SoLuongTonKho;

    IF @cb IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: combo ', @cb, N' tại ', @cn, N' chỉ còn ', @ton,
                          N' phần, không đủ ', @can, N' phần để thanh toán');
        ROLLBACK;
        THROW 53002, @msg, 1;
    END

    UPDATE b
    SET b.SoLuongTonKho = b.SoLuongTonKho - t.SoLuong
    FROM dbo.DUOC_BAN_TAI AS b
    JOIN @Tru AS t ON t.MaChiNhanh = b.MaChiNhanh AND t.MaCombo = b.MaCombo;
END;
GO
