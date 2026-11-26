-- 03_triggers/trg_DonHang_TruKhoCombo.sql  (Người 3)
-- Câu 1.1: RB6 (phần 2) - khi đơn được thanh toán thì kiểm lại tồn kho combo rồi trừ kho.
-- Quy ước: Hợp đồng chung mục 3 (vòng đời đơn), 4d (trigger #20), 5 (mã 53001, 53002), 6b.
--
-- Vì sao trừ kho lúc thanh toán chứ không lúc thêm combo: đơn chờ có thể hết hạn sau T phút, nếu
-- trừ ngay thì phải cộng trả lại. Cái giá là hai đơn chờ có thể cùng "nhắm" phần combo cuối cùng;
-- đơn nào thanh toán trước thì được, đơn sau bị chặn ở đây (53002).
--
-- Một câu UPDATE có thể thanh toán nhiều đơn cùng lúc, nên số lượng được CỘNG theo
-- (chi nhánh, combo) trước khi so với tồn kho, rồi trừ một lần.
-- Cờ NAP_LICH_SU (08_seed.sql) không ảnh hưởng trigger này: đơn lịch sử vẫn trừ kho bình thường.
--
-- DML kích hoạt: UPDATE DON_HANG.TrangThai từ CHO_THANH_TOAN sang DA_THANH_TOAN.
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
    -- Chỉ quan tâm TrangThai. Không có dòng này thì trigger chạy lại mỗi lần trigger TongTien ghi DON_HANG.
    IF NOT UPDATE(TrangThai) RETURN;

    DECLARE @cb VARCHAR(10), @cn VARCHAR(10), @can INT, @ton INT, @msg NVARCHAR(400);

    -- Tổng số combo cần trừ của các đơn VỪA chuyển CHO_THANH_TOAN → DA_THANH_TOAN trong câu lệnh này
    DECLARE @Tru TABLE (MaChiNhanh VARCHAR(10), MaCombo VARCHAR(10), SoLuong INT,
                        PRIMARY KEY (MaChiNhanh, MaCombo));
    INSERT @Tru (MaChiNhanh, MaCombo, SoLuong)
    SELECT cn.MaChiNhanh, c.MaCombo, SUM(c.SoLuong)
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    JOIN dbo.CO_MUA_COMBO AS c ON c.MaDonHang = i.MaDonHang
    JOIN (SELECT v.MaDonHang, MIN(v.MaChiNhanh) AS MaChiNhanh     -- chi nhánh của đơn, suy ra từ vé
          FROM dbo.VE AS v GROUP BY v.MaDonHang) AS cn ON cn.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN'
    GROUP BY cn.MaChiNhanh, c.MaCombo;

    IF NOT EXISTS (SELECT 1 FROM @Tru) RETURN;     -- không đơn nào vừa thanh toán có combo

    -- (1) Combo không còn bán ở chi nhánh (bị gỡ khỏi DUOC_BAN_TAI trong lúc đơn đang chờ) → 53001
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

    -- (2) Tổng cần trừ vượt tồn kho → 53002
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

    -- (3) Trừ kho
    UPDATE b
    SET b.SoLuongTonKho = b.SoLuongTonKho - t.SoLuong
    FROM dbo.DUOC_BAN_TAI AS b
    JOIN @Tru AS t ON t.MaChiNhanh = b.MaChiNhanh AND t.MaCombo = b.MaCombo;
END;
GO
