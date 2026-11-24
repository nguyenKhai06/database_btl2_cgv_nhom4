-- 03_triggers/trg_DonHang_TrangThai.sql  (Người 1)
-- Câu 1.1: RB8 (vòng đời đơn hàng, giữ chỗ T phút).
-- Quy ước: Hợp đồng chung mục 3 (vòng đời), 5 (mã lỗi 51007, 51008), 6b (mẫu trigger), 7 (cờ NAP_LICH_SU).
--
-- Khóa ThoiGianDat: giờ đặt là sự kiện đã xảy ra, không được sửa sau khi tạo đơn và không được ở
-- tương lai. Nếu cho sửa, đơn đang chờ có thể dời giờ đặt về sau để kéo dài giữ chỗ vô hạn (lách RB8),
-- và đơn đã có vé có thể dời giờ đặt ra sau giờ chiếu (lách RB9). Nhờ khóa này, RB9 chỉ còn
-- một đường vi phạm là thêm/sửa vé, do trg_Ve_RangBuoc kiểm (mã 51005).
--
-- Vòng đời hợp lệ:
--   (mới) ──► CHO_THANH_TOAN ──► DA_THANH_TOAN   (trong T phút, có ≥ 1 vé)  → gán VE.ThoiGianInVe
--                           └──► HET_HAN         (đã quá T phút)           → xóa vé, ghế trống lại
--   DA_THANH_TOAN và HET_HAN là trạng thái cuối, không chuyển đi đâu nữa.
--
-- Cờ NAP_LICH_SU (chỉ bật trong 08_seed.sql để nạp đơn đã thanh toán trong quá khứ):
--   bỏ qua kiểm tra "thanh toán trong T phút" và gán ThoiGianInVe = ThoiGianDat + 5 phút.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_DonHang_TrangThai
ON dbo.DON_HANG
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Câu lệnh không đụng dòng nào thì thôi
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- UPDATE mà không đụng TrangThai lẫn ThoiGianDat (ví dụ trigger TongTien ghi TongTien) thì thôi.
    -- Nếu không có dòng này, trigger sẽ chạy lại mỗi lần trigger khác ghi vào DON_HANG.
    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(TrangThai) AND NOT UPDATE(ThoiGianDat) RETURN;

    DECLARE @T         INT          = dbo.fn_ThoiHanGiuCho();   -- T phút, không viết cứng số 10
    DECLARE @BayGio    DATETIME2(0) = SYSDATETIME();
    DECLARE @NapLichSu BIT          = IIF(ISNULL(TRY_CAST(SESSION_CONTEXT(N'NAP_LICH_SU') AS INT), 0) = 1, 1, 0);
    DECLARE @ma VARCHAR(10), @tu VARCHAR(14), @den VARCHAR(14), @tg DATETIME2(0), @tgMoi DATETIME2(0),
            @msg NVARCHAR(400);

    /* ==================== INSERT ==================== */
    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        -- Đơn mới phải ở CHO_THANH_TOAN
        SELECT TOP (1) @ma = i.MaDonHang, @den = i.TrangThai
        FROM inserted AS i
        WHERE i.TrangThai <> 'CHO_THANH_TOAN';

        IF @ma IS NOT NULL
        BEGIN
            SET @msg = CONCAT(N'Đơn hàng: đơn mới phải ở trạng thái CHO_THANH_TOAN (', @ma, N' đang là ', @den, N')');
            ROLLBACK;
            THROW 51007, @msg, 1;
        END

        -- Giờ đặt không được ở tương lai (nếu không, đặt giờ ngày mai là giữ ghế cả ngày).
        -- Cho dư 1 phút vì DATETIME2(0) làm tròn tới giây, giờ mặc định có thể nhỉnh hơn @BayGio một chút.
        SELECT TOP (1) @ma = i.MaDonHang, @tg = i.ThoiGianDat
        FROM inserted AS i
        WHERE i.ThoiGianDat > DATEADD(MINUTE, 1, @BayGio);

        IF @ma IS NOT NULL
        BEGIN
            SET @msg = CONCAT(N'Đơn hàng: thời điểm đặt không được ở tương lai (', @ma, N', đặt lúc ',
                              CONVERT(VARCHAR(16), @tg, 120), N')');
            ROLLBACK;
            THROW 51007, @msg, 1;
        END
        RETURN;   -- đơn mới chưa có vé nên chưa có gì khác để kiểm
    END

    /* ==================== UPDATE: kiểm tra ==================== */
    -- Ghép dòng cũ (deleted) với dòng mới (inserted) theo khóa chính để biết đổi từ đâu sang đâu.

    -- (1) Chỉ cho phép chuyển trạng thái từ CHO_THANH_TOAN → DA_THANH_TOAN và CHO_THANH_TOAN → HET_HAN
    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang, @tu = d.TrangThai, @den = i.TrangThai
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE i.TrangThai <> d.TrangThai
      AND NOT (d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai IN ('DA_THANH_TOAN', 'HET_HAN'));

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: không được chuyển trạng thái từ ', @tu, N' sang ', @den, N' (', @ma, N')');
        ROLLBACK;
        THROW 51007, @msg, 1;
    END

    -- (2) Sang HET_HAN chỉ khi đã quá T phút kể từ lúc đặt
    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang, @tg = i.ThoiGianDat
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'HET_HAN'
      AND @BayGio < DATEADD(MINUTE, @T, i.ThoiGianDat);

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: chưa hết ', @T, N' phút giữ chỗ nên chưa được chuyển sang HET_HAN (',
                          @ma, N', giữ chỗ đến ', CONVERT(VARCHAR(16), DATEADD(MINUTE, @T, @tg), 120), N')');
        ROLLBACK;
        THROW 51007, @msg, 1;
    END

    -- (3) Thanh toán: phải còn trong T phút (trừ khi đang nạp lịch sử)
    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang, @tg = i.ThoiGianDat
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN'
      AND @NapLichSu = 0
      AND @BayGio >= DATEADD(MINUTE, @T, i.ThoiGianDat);

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: đã quá ', @T, N' phút giữ chỗ, không thanh toán được (',
                          @ma, N', đặt lúc ', CONVERT(VARCHAR(16), @tg, 120), N')');
        ROLLBACK;
        THROW 51008, @msg, 1;
    END

    -- (4) Thanh toán: đơn phải có ít nhất một vé
    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN'
      AND NOT EXISTS (SELECT 1 FROM dbo.VE AS v WHERE v.MaDonHang = i.MaDonHang);

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: đơn chưa có vé nào, không thanh toán được (', @ma, N')');
        ROLLBACK;
        THROW 51008, @msg, 1;
    END

    -- (5) Khóa ThoiGianDat: không cho sửa giờ đặt sau khi đã tạo đơn (dời trước hay dời sau đều chặn)
    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang, @tg = d.ThoiGianDat, @tgMoi = i.ThoiGianDat
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE i.ThoiGianDat <> d.ThoiGianDat;

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: không được sửa thời điểm đặt (', @ma, N', đặt lúc ',
                          CONVERT(VARCHAR(16), @tg, 120), N', muốn đổi thành ', CONVERT(VARCHAR(16), @tgMoi, 120), N')');
        ROLLBACK;
        THROW 51007, @msg, 1;
    END

    /* ==================== UPDATE: việc trigger tự làm ==================== */

    -- Đơn vừa sang HET_HAN: xóa vé để ghế trống lại (RB8)
    DELETE v
    FROM dbo.VE AS v
    JOIN inserted AS i ON i.MaDonHang = v.MaDonHang
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'HET_HAN';

    -- Đơn vừa sang DA_THANH_TOAN: gán giờ in vé (RB8).
    -- Nạp lịch sử thì lấy ThoiGianDat + 5 phút (vẫn nằm trong T phút) thay cho giờ hiện tại.
    UPDATE v
    SET v.ThoiGianInVe = IIF(@NapLichSu = 1, DATEADD(MINUTE, 5, i.ThoiGianDat), @BayGio)
    FROM dbo.VE AS v
    JOIN inserted AS i ON i.MaDonHang = v.MaDonHang
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN';
END;
GO
