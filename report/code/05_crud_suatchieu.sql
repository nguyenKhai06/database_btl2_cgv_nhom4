-- 05_crud_suatchieu.sql: 2.1, sp_SuatChieu_Them / _Sua / _Xoa → 52001–52011
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Them
    @MaSuatChieu   VARCHAR(10),
    @MaPhim        VARCHAR(10),
    @MaChiNhanh    VARCHAR(10),
    @MaPhong       VARCHAR(5),
    @NgayChieu     DATE,
    @KhungGioChieu TIME(0),
    @DinhDangChieu VARCHAR(4),
    @LongTieng     CHAR(1)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @msg NVARCHAR(400), @thieu VARCHAR(20), @ThoiLuong INT, @KhoiChieu DATE, @LoaiPhong VARCHAR(4),
            @BD DATETIME2(0), @KT DATETIME2(0), @b VARCHAR(10), @bBD DATETIME2(0), @bKT DATETIME2(0);

    SELECT @MaSuatChieu   = NULLIF(LTRIM(RTRIM(@MaSuatChieu)), ''),
           @MaPhim        = NULLIF(LTRIM(RTRIM(@MaPhim)), ''),
           @MaChiNhanh    = NULLIF(LTRIM(RTRIM(@MaChiNhanh)), ''),
           @MaPhong       = NULLIF(LTRIM(RTRIM(@MaPhong)), ''),
           @DinhDangChieu = UPPER(NULLIF(LTRIM(RTRIM(@DinhDangChieu)), '')),
           @LongTieng     = UPPER(NULLIF(LTRIM(RTRIM(@LongTieng)), ''));

    SET @thieu = CASE WHEN @MaSuatChieu   IS NULL THEN 'MaSuatChieu'
                      WHEN @MaPhim        IS NULL THEN 'MaPhim'
                      WHEN @MaChiNhanh    IS NULL THEN 'MaChiNhanh'
                      WHEN @MaPhong       IS NULL THEN 'MaPhong'
                      WHEN @NgayChieu     IS NULL THEN 'NgayChieu'
                      WHEN @KhungGioChieu IS NULL THEN 'KhungGioChieu'
                      WHEN @DinhDangChieu IS NULL THEN 'DinhDangChieu'
                      WHEN @LongTieng     IS NULL THEN 'LongTieng' END;
    IF @thieu IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: thiếu ', @thieu);
        THROW 52001, @msg, 1;
    END
    IF @LongTieng NOT IN ('Y', 'N')
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: LongTieng phải là Y/N (', @LongTieng, N')');
        THROW 52001, @msg, 1;
    END

    IF EXISTS (SELECT 1 FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = @MaSuatChieu)
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: mã đã tồn tại (', @MaSuatChieu, N')');
        THROW 52002, @msg, 1;
    END

    SELECT @ThoiLuong = ThoiLuong, @KhoiChieu = NgayKhoiChieu FROM dbo.BO_PHIM WHERE MaPhim = @MaPhim;
    IF @ThoiLuong IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phim không tồn tại (', @MaPhim, N')');
        THROW 52003, @msg, 1;
    END

    SELECT @LoaiPhong = LoaiPhong FROM dbo.PHONG_CHIEU WHERE MaChiNhanh = @MaChiNhanh AND MaPhong = @MaPhong;
    IF @LoaiPhong IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phòng không tồn tại ở chi nhánh (', @MaChiNhanh, N'-', @MaPhong, N')');
        THROW 52004, @msg, 1;
    END

    SET @BD = DATEADD(SECOND, DATEDIFF(SECOND, CAST('00:00:00' AS TIME(0)), @KhungGioChieu),
                      CAST(@NgayChieu AS DATETIME2(0)));
    SET @KT = DATEADD(MINUTE, @ThoiLuong, @BD);

    IF @NgayChieu < @KhoiChieu
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: ngày chiếu ', CONVERT(CHAR(10), @NgayChieu, 103),
                          N' trước ngày khởi chiếu ', CONVERT(CHAR(10), @KhoiChieu, 103), N' của phim ', @MaPhim);
        THROW 52005, @msg, 1;
    END
    IF @BD <= SYSDATETIME()
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: thời điểm chiếu đã qua (', CONVERT(CHAR(10), @BD, 103), N' ',
                          CONVERT(CHAR(5), @BD, 108), N')');
        THROW 52005, @msg, 1;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.DINH_DANG_PHIM WHERE MaPhim = @MaPhim AND DinhDang = @DinhDangChieu)
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phim ', @MaPhim, N' không có định dạng ', @DinhDangChieu);
        THROW 52006, @msg, 1;
    END
    IF @DinhDangChieu <> @LoaiPhong
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: định dạng ', @DinhDangChieu, N' không khớp phòng ',
                          @MaChiNhanh, N'-', @MaPhong, N' (', @LoaiPhong, N')');
        THROW 52006, @msg, 1;
    END

    SELECT TOP (1) @b = MaSuatChieu, @bBD = BatDau, @bKT = KetThuc
    FROM dbo.v_SuatChieuThoiGian
    WHERE MaChiNhanh = @MaChiNhanh AND MaPhong = @MaPhong
      AND @BD < KetThuc AND BatDau < @KT
    ORDER BY BatDau;
    IF @b IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: chồng giờ với suất ', @b, N' (', CONVERT(CHAR(5), @bBD, 108), N'–',
                          CONVERT(CHAR(5), @bKT, 108), N') tại ', @MaChiNhanh, N'-', @MaPhong);
        THROW 52007, @msg, 1;
    END

    BEGIN TRY
        BEGIN TRAN;
        INSERT dbo.SUAT_CHIEU (MaSuatChieu, NgayChieu, KhungGioChieu, DinhDangChieu, LongTieng, MaPhim, MaChiNhanh, MaPhong)
        VALUES (@MaSuatChieu, @NgayChieu, @KhungGioChieu, @DinhDangChieu, @LongTieng, @MaPhim, @MaChiNhanh, @MaPhong);
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Sua
    @MaSuatChieu   VARCHAR(10),
    @MaPhim        VARCHAR(10),
    @MaChiNhanh    VARCHAR(10),
    @MaPhong       VARCHAR(5),
    @NgayChieu     DATE,
    @KhungGioChieu TIME(0),
    @DinhDangChieu VARCHAR(4),
    @LongTieng     CHAR(1)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @msg NVARCHAR(400), @thieu VARCHAR(20), @ThoiLuong INT, @KhoiChieu DATE, @LoaiPhong VARCHAR(4),
            @BD DATETIME2(0), @KT DATETIME2(0), @b VARCHAR(10), @bBD DATETIME2(0), @bKT DATETIME2(0),
            @cuBD DATETIME2(0), @SoVe INT;
    DECLARE @kq TABLE (SoDonHetHan INT);
    DECLARE @cu TABLE (MaPhim VARCHAR(10), MaChiNhanh VARCHAR(10), MaPhong VARCHAR(5), NgayChieu DATE,
                       KhungGioChieu TIME(0), DinhDangChieu VARCHAR(4));

    SELECT @MaSuatChieu   = NULLIF(LTRIM(RTRIM(@MaSuatChieu)), ''),
           @MaPhim        = NULLIF(LTRIM(RTRIM(@MaPhim)), ''),
           @MaChiNhanh    = NULLIF(LTRIM(RTRIM(@MaChiNhanh)), ''),
           @MaPhong       = NULLIF(LTRIM(RTRIM(@MaPhong)), ''),
           @DinhDangChieu = UPPER(NULLIF(LTRIM(RTRIM(@DinhDangChieu)), '')),
           @LongTieng     = UPPER(NULLIF(LTRIM(RTRIM(@LongTieng)), ''));

    SET @thieu = CASE WHEN @MaSuatChieu   IS NULL THEN 'MaSuatChieu'
                      WHEN @MaPhim        IS NULL THEN 'MaPhim'
                      WHEN @MaChiNhanh    IS NULL THEN 'MaChiNhanh'
                      WHEN @MaPhong       IS NULL THEN 'MaPhong'
                      WHEN @NgayChieu     IS NULL THEN 'NgayChieu'
                      WHEN @KhungGioChieu IS NULL THEN 'KhungGioChieu'
                      WHEN @DinhDangChieu IS NULL THEN 'DinhDangChieu'
                      WHEN @LongTieng     IS NULL THEN 'LongTieng' END;
    IF @thieu IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: thiếu ', @thieu);
        THROW 52001, @msg, 1;
    END
    IF @LongTieng NOT IN ('Y', 'N')
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: LongTieng phải là Y/N (', @LongTieng, N')');
        THROW 52001, @msg, 1;
    END

    SELECT @cuBD = BatDau FROM dbo.v_SuatChieuThoiGian WHERE MaSuatChieu = @MaSuatChieu;
    IF @cuBD IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: không tồn tại (', @MaSuatChieu, N')');
        THROW 52008, @msg, 1;
    END
    IF @cuBD <= SYSDATETIME()
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: đã diễn ra, không sửa hoặc xóa được (', @MaSuatChieu, N', ',
                          CONVERT(CHAR(10), @cuBD, 103), N' ', CONVERT(CHAR(5), @cuBD, 108), N')');
        THROW 52009, @msg, 1;
    END

    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    SELECT @SoVe = COUNT(*) FROM dbo.VE WHERE MaSuatChieu = @MaSuatChieu;

    IF @SoVe > 0
    BEGIN
        INSERT @cu SELECT MaPhim, MaChiNhanh, MaPhong, NgayChieu, KhungGioChieu, DinhDangChieu
                   FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = @MaSuatChieu;
        IF NOT EXISTS (SELECT 1 FROM @cu
                       WHERE MaPhim = @MaPhim AND MaChiNhanh = @MaChiNhanh AND MaPhong = @MaPhong
                         AND NgayChieu = @NgayChieu AND KhungGioChieu = @KhungGioChieu
                         AND DinhDangChieu = @DinhDangChieu)
        BEGIN
            SET @msg = CONCAT(N'Suất chiếu: đã có ', @SoVe, N' vé, chỉ được sửa LongTieng (', @MaSuatChieu, N')');
            THROW 52010, @msg, 1;
        END

        BEGIN TRY
            BEGIN TRAN;
            UPDATE dbo.SUAT_CHIEU SET LongTieng = @LongTieng WHERE MaSuatChieu = @MaSuatChieu;
            COMMIT;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            THROW;
        END CATCH
        RETURN;
    END

    SELECT @ThoiLuong = ThoiLuong, @KhoiChieu = NgayKhoiChieu FROM dbo.BO_PHIM WHERE MaPhim = @MaPhim;
    IF @ThoiLuong IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phim không tồn tại (', @MaPhim, N')');
        THROW 52003, @msg, 1;
    END

    SELECT @LoaiPhong = LoaiPhong FROM dbo.PHONG_CHIEU WHERE MaChiNhanh = @MaChiNhanh AND MaPhong = @MaPhong;
    IF @LoaiPhong IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phòng không tồn tại ở chi nhánh (', @MaChiNhanh, N'-', @MaPhong, N')');
        THROW 52004, @msg, 1;
    END

    SET @BD = DATEADD(SECOND, DATEDIFF(SECOND, CAST('00:00:00' AS TIME(0)), @KhungGioChieu),
                      CAST(@NgayChieu AS DATETIME2(0)));
    SET @KT = DATEADD(MINUTE, @ThoiLuong, @BD);

    IF @NgayChieu < @KhoiChieu
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: ngày chiếu ', CONVERT(CHAR(10), @NgayChieu, 103),
                          N' trước ngày khởi chiếu ', CONVERT(CHAR(10), @KhoiChieu, 103), N' của phim ', @MaPhim);
        THROW 52005, @msg, 1;
    END
    IF @BD <= SYSDATETIME()
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: thời điểm chiếu đã qua (', CONVERT(CHAR(10), @BD, 103), N' ',
                          CONVERT(CHAR(5), @BD, 108), N')');
        THROW 52005, @msg, 1;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.DINH_DANG_PHIM WHERE MaPhim = @MaPhim AND DinhDang = @DinhDangChieu)
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: phim ', @MaPhim, N' không có định dạng ', @DinhDangChieu);
        THROW 52006, @msg, 1;
    END
    IF @DinhDangChieu <> @LoaiPhong
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: định dạng ', @DinhDangChieu, N' không khớp phòng ',
                          @MaChiNhanh, N'-', @MaPhong, N' (', @LoaiPhong, N')');
        THROW 52006, @msg, 1;
    END

    SELECT TOP (1) @b = MaSuatChieu, @bBD = BatDau, @bKT = KetThuc
    FROM dbo.v_SuatChieuThoiGian
    WHERE MaChiNhanh = @MaChiNhanh AND MaPhong = @MaPhong AND MaSuatChieu <> @MaSuatChieu
      AND @BD < KetThuc AND BatDau < @KT
    ORDER BY BatDau;
    IF @b IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: chồng giờ với suất ', @b, N' (', CONVERT(CHAR(5), @bBD, 108), N'–',
                          CONVERT(CHAR(5), @bKT, 108), N') tại ', @MaChiNhanh, N'-', @MaPhong);
        THROW 52007, @msg, 1;
    END

    BEGIN TRY
        BEGIN TRAN;
        UPDATE dbo.SUAT_CHIEU
        SET MaPhim = @MaPhim, MaChiNhanh = @MaChiNhanh, MaPhong = @MaPhong, NgayChieu = @NgayChieu,
            KhungGioChieu = @KhungGioChieu, DinhDangChieu = @DinhDangChieu, LongTieng = @LongTieng
        WHERE MaSuatChieu = @MaSuatChieu;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SuatChieu_Xoa
    @MaSuatChieu VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @msg NVARCHAR(400), @cuBD DATETIME2(0), @SoVe INT;
    DECLARE @kq TABLE (SoDonHetHan INT);

    SET @MaSuatChieu = NULLIF(LTRIM(RTRIM(@MaSuatChieu)), '');
    IF @MaSuatChieu IS NULL
        THROW 52001, N'Suất chiếu: thiếu MaSuatChieu', 1;

    SELECT @cuBD = BatDau FROM dbo.v_SuatChieuThoiGian WHERE MaSuatChieu = @MaSuatChieu;
    IF @cuBD IS NULL
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: không tồn tại (', @MaSuatChieu, N')');
        THROW 52008, @msg, 1;
    END
    IF @cuBD <= SYSDATETIME()
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: đã diễn ra, không sửa hoặc xóa được (', @MaSuatChieu, N', ',
                          CONVERT(CHAR(10), @cuBD, 103), N' ', CONVERT(CHAR(5), @cuBD, 108), N')');
        THROW 52009, @msg, 1;
    END

    INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
    SELECT @SoVe = COUNT(*) FROM dbo.VE WHERE MaSuatChieu = @MaSuatChieu;
    IF @SoVe > 0
    BEGIN
        SET @msg = CONCAT(N'Suất chiếu: đã có ', @SoVe, N' vé, không xóa được (', @MaSuatChieu, N')');
        THROW 52011, @msg, 1;
    END

    BEGIN TRY
        BEGIN TRAN;
        DELETE FROM dbo.SUAT_CHIEU WHERE MaSuatChieu = @MaSuatChieu;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO
