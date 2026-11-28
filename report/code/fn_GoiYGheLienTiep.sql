CREATE OR ALTER FUNCTION dbo.fn_GoiYGheLienTiep(@MaSuatChieu VARCHAR(10), @SoGhe INT)
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @BayGio     DATETIME2(7) = SYSDATETIME(),
            @T          INT          = dbo.fn_ThoiHanGiuCho(),
            @BatDau     DATETIME2(0),
            @MaChiNhanh VARCHAR(10),
            @MaPhong    VARCHAR(5);

    -- 1. Kiểm tham số
    SELECT @BatDau     = t.BatDau,
           @MaChiNhanh = t.MaChiNhanh,
           @MaPhong    = t.MaPhong
    FROM dbo.v_SuatChieuThoiGian AS t
    WHERE t.MaSuatChieu = @MaSuatChieu;

    IF @BatDau IS NULL                                  -- gồm cả trường hợp @MaSuatChieu rỗng
        RETURN N'Lỗi: suất chiếu không tồn tại';
    IF @BatDau <= @BayGio
        RETURN N'Lỗi: suất chiếu đã bắt đầu';
    IF @SoGhe IS NULL OR @SoGhe < 1 OR @SoGhe > 10
        RETURN N'Lỗi: số ghế phải từ 1 đến 10';

    -- 2. Con trỏ duyệt ghế của phòng, kèm cờ ghế bận theo RB8d
    DECLARE @Ghe       VARCHAR(4),
            @Ban       BIT,
            @Hang      CHAR(1),
            @So        INT,
            @HangTruoc CHAR(1)      = NULL,
            @SoTruoc   INT          = NULL,
            @DemLienTiep INT        = 0,          -- số ghế trống liên tiếp của dãy đang xét
            @GheDauDay VARCHAR(4)   = NULL,       -- ghế đầu của dãy đang xét
            @KetQua    NVARCHAR(50) = NULL;

    DECLARE cur_Ghe CURSOR LOCAL FAST_FORWARD FOR
        SELECT g.SoGhe,
               CAST(CASE WHEN EXISTS (
                        SELECT 1
                        FROM dbo.VE       AS v
                        JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = v.MaDonHang
                        WHERE v.MaSuatChieu = @MaSuatChieu
                          AND v.MaChiNhanh  = g.MaChiNhanh
                          AND v.MaPhong     = g.MaPhong
                          AND v.SoGhe       = g.SoGhe
                          AND (dh.TrangThai = 'DA_THANH_TOAN'
                               OR (dh.TrangThai = 'CHO_THANH_TOAN'
                                   AND DATEADD(MINUTE, @T, dh.ThoiGianDat) > CAST(@BayGio AS DATETIME2(0)))))
                    THEN 1 ELSE 0 END AS BIT) AS Ban
        FROM dbo.GHE AS g
        WHERE g.MaChiNhanh = @MaChiNhanh
          AND g.MaPhong    = @MaPhong
        ORDER BY g.SoGhe;

    -- 3. Vòng lặp đếm ghế trống liên tiếp
    OPEN cur_Ghe;
    FETCH NEXT FROM cur_Ghe INTO @Ghe, @Ban;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Hang = LEFT(@Ghe, 1);
        SET @So   = CAST(SUBSTRING(@Ghe, 2, 2) AS INT);

        IF @Ban = 1
            SET @DemLienTiep = 0;                                   -- ghế bận: dãy bị ngắt
        ELSE IF @DemLienTiep > 0 AND @Hang = @HangTruoc AND @So = @SoTruoc + 1
            SET @DemLienTiep += 1;                                  -- nối tiếp dãy đang đếm
        ELSE
        BEGIN                                                       -- mở dãy mới: sau ghế bận,
            SET @DemLienTiep = 1;                                   -- sang hàng mới hoặc số ghế nhảy
            SET @GheDauDay   = @Ghe;
        END

        IF @DemLienTiep = @SoGhe
        BEGIN
            SET @KetQua = CONCAT(@GheDauDay, '-', @Ghe);
            BREAK;                                                  -- thoát vòng lặp, vẫn đóng con trỏ bên dưới
        END

        SET @HangTruoc = @Hang;
        SET @SoTruoc   = @So;
        FETCH NEXT FROM cur_Ghe INTO @Ghe, @Ban;
    END
    CLOSE cur_Ghe;
    DEALLOCATE cur_Ghe;

    RETURN @KetQua;                                                 -- NULL nếu không có dãy nào
END;
