-- trg_DonHang_TrangThai: RB8 vòng đời đơn hàng, câu 1.1 → 51007, 51008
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

    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1 FROM deleted) AND NOT UPDATE(TrangThai) AND NOT UPDATE(ThoiGianDat) AND NOT UPDATE(MaKhuyenMai) RETURN;

    DECLARE @T         INT          = dbo.fn_ThoiHanGiuCho();
    DECLARE @BayGio    DATETIME2(0) = SYSDATETIME();
    DECLARE @NapLichSu BIT          = IIF(ISNULL(TRY_CAST(SESSION_CONTEXT(N'NAP_LICH_SU') AS INT), 0) = 1, 1, 0);
    DECLARE @ma VARCHAR(10), @tu VARCHAR(14), @den VARCHAR(14), @tg DATETIME2(0), @tgMoi DATETIME2(0),
            @msg NVARCHAR(400);

    IF NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        SELECT TOP (1) @ma = i.MaDonHang, @den = i.TrangThai
        FROM inserted AS i
        WHERE i.TrangThai <> 'CHO_THANH_TOAN';

        IF @ma IS NOT NULL
        BEGIN
            SET @msg = CONCAT(N'Đơn hàng: đơn mới phải ở trạng thái CHO_THANH_TOAN (', @ma, N' đang là ', @den, N')');
            ROLLBACK;
            THROW 51007, @msg, 1;
        END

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
        RETURN;
    END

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

    SET @ma = NULL;
    SELECT TOP (1) @ma = i.MaDonHang, @tu = d.TrangThai
    FROM inserted AS i
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai <> 'CHO_THANH_TOAN'
      AND ISNULL(i.MaKhuyenMai, '') <> ISNULL(d.MaKhuyenMai, '');

    IF @ma IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Đơn hàng: chỉ được đổi khuyến mãi của đơn đang CHO_THANH_TOAN (', @ma, N' đang là ', @tu, N')');
        ROLLBACK;
        THROW 51007, @msg, 1;
    END

    DELETE v
    FROM dbo.VE AS v
    JOIN inserted AS i ON i.MaDonHang = v.MaDonHang
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'HET_HAN';

    UPDATE v
    SET v.ThoiGianInVe = IIF(@NapLichSu = 1, DATEADD(MINUTE, 5, i.ThoiGianDat), @BayGio)
    FROM dbo.VE AS v
    JOIN inserted AS i ON i.MaDonHang = v.MaDonHang
    JOIN deleted  AS d ON d.MaDonHang = i.MaDonHang
    WHERE d.TrangThai = 'CHO_THANH_TOAN' AND i.TrangThai = 'DA_THANH_TOAN';
END;
GO
