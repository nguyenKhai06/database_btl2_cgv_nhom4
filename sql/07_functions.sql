-- 07_functions.sql: câu 2.4, hai hàm dùng con trỏ, vòng lặp, IF
USE CGV_Nhom4;
GO

-- Câu 2.4: fn_HangThanhVien(@MaKhachHang, @Nam) -> THUONG | VIP | VVIP
CREATE OR ALTER FUNCTION dbo.fn_HangThanhVien(@MaKhachHang VARCHAR(10), @Nam SMALLINT)
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @NamToiThieu SMALLINT = 2000;
    DECLARE @NamHienTai  SMALLINT = YEAR(SYSDATETIME());

    IF @MaKhachHang IS NULL
       OR NOT EXISTS (SELECT 1 FROM dbo.KHACH_HANG WHERE MaKhachHang = @MaKhachHang)
        RETURN N'Lỗi: khách hàng không tồn tại';

    IF @Nam IS NULL OR @Nam < @NamToiThieu OR @Nam > @NamHienTai
        RETURN CONCAT(N'Lỗi: năm phải từ ', @NamToiThieu, N' đến ', @NamHienTai);

    DECLARE @DauNam    DATETIME2(0) = DATEFROMPARTS(@Nam, 1, 1);
    DECLARE @DauNamSau DATETIME2(0) = DATEADD(YEAR, 1, @DauNam);

    DECLARE @TongChiTieu BIGINT = 0,
            @SoDon       INT    = 0,
            @TienDon     INT;

    DECLARE cur_DonHang CURSOR LOCAL FAST_FORWARD FOR
        SELECT dh.TongTien
        FROM dbo.DON_HANG AS dh
        WHERE dh.MaKhachHang = @MaKhachHang
          AND dh.TrangThai   = 'DA_THANH_TOAN'
          AND dh.ThoiGianDat >= @DauNam
          AND dh.ThoiGianDat <  @DauNamSau;

    OPEN cur_DonHang;
    FETCH NEXT FROM cur_DonHang INTO @TienDon;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @TongChiTieu += @TienDon;
        SET @SoDon       += 1;
        FETCH NEXT FROM cur_DonHang INTO @TienDon;
    END
    CLOSE cur_DonHang;
    DEALLOCATE cur_DonHang;

    IF @TongChiTieu >= 4000000 AND @SoDon >= 8
        RETURN N'VVIP';
    IF @TongChiTieu >= 1000000 AND @SoDon >= 3
        RETURN N'VIP';
    RETURN N'THUONG';
END;
GO

-- Câu 2.4: fn_GoiYGheLienTiep(@MaSuatChieu, @SoGhe) -> dãy ghế trống liền nhau
CREATE OR ALTER FUNCTION dbo.fn_GoiYGheLienTiep(@MaSuatChieu VARCHAR(10), @SoGhe INT)
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @BayGio     DATETIME2(7) = SYSDATETIME(),
            @T          INT          = dbo.fn_ThoiHanGiuCho(),
            @BatDau     DATETIME2(0),
            @MaChiNhanh VARCHAR(10),
            @MaPhong    VARCHAR(5);

    SELECT @BatDau     = t.BatDau,
           @MaChiNhanh = t.MaChiNhanh,
           @MaPhong    = t.MaPhong
    FROM dbo.v_SuatChieuThoiGian AS t
    WHERE t.MaSuatChieu = @MaSuatChieu;

    IF @BatDau IS NULL
        RETURN N'Lỗi: suất chiếu không tồn tại';
    IF @BatDau <= @BayGio
        RETURN N'Lỗi: suất chiếu đã bắt đầu';
    IF @SoGhe IS NULL OR @SoGhe < 1 OR @SoGhe > 10
        RETURN N'Lỗi: số ghế phải từ 1 đến 10';

    DECLARE @Ghe       VARCHAR(4),
            @Ban       BIT,
            @Hang      CHAR(1),
            @So        INT,
            @HangTruoc CHAR(1)      = NULL,
            @SoTruoc   INT          = NULL,
            @DemLienTiep INT        = 0,
            @GheDauDay VARCHAR(4)   = NULL,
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

    OPEN cur_Ghe;
    FETCH NEXT FROM cur_Ghe INTO @Ghe, @Ban;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Hang = LEFT(@Ghe, 1);
        SET @So   = CAST(SUBSTRING(@Ghe, 2, 2) AS INT);

        IF @Ban = 1
            SET @DemLienTiep = 0;
        ELSE IF @DemLienTiep > 0 AND @Hang = @HangTruoc AND @So = @SoTruoc + 1
            SET @DemLienTiep += 1;
        ELSE
        BEGIN
            SET @DemLienTiep = 1;
            SET @GheDauDay   = @Ghe;
        END

        IF @DemLienTiep = @SoGhe
        BEGIN
            SET @KetQua = CONCAT(@GheDauDay, '-', @Ghe);
            BREAK;
        END

        SET @HangTruoc = @Hang;
        SET @SoTruoc   = @So;
        FETCH NEXT FROM cur_Ghe INTO @Ghe, @Ban;
    END
    CLOSE cur_Ghe;
    DEALLOCATE cur_Ghe;

    RETURN @KetQua;
END;
GO
