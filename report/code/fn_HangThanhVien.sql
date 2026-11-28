CREATE OR ALTER FUNCTION dbo.fn_HangThanhVien(@MaKhachHang VARCHAR(10), @Nam SMALLINT)
RETURNS NVARCHAR(50)
AS
BEGIN
    DECLARE @NamToiThieu SMALLINT = 2000;
    DECLARE @NamHienTai  SMALLINT = YEAR(SYSDATETIME());

    -- 1. Kiểm tham số
    IF @MaKhachHang IS NULL
       OR NOT EXISTS (SELECT 1 FROM dbo.KHACH_HANG WHERE MaKhachHang = @MaKhachHang)
        RETURN N'Lỗi: khách hàng không tồn tại';

    IF @Nam IS NULL OR @Nam < @NamToiThieu OR @Nam > @NamHienTai
        RETURN CONCAT(N'Lỗi: năm phải từ ', @NamToiThieu, N' đến ', @NamHienTai);

    -- 2. Khoảng thời gian của năm: [01/01/@Nam 00:00:00, 01/01/(@Nam+1) 00:00:00)
    --    So sánh trực tiếp trên cột ThoiGianDat (không bọc YEAR()) để dùng được chỉ mục nếu có.
    DECLARE @DauNam    DATETIME2(0) = DATEFROMPARTS(@Nam, 1, 1);
    DECLARE @DauNamSau DATETIME2(0) = DATEADD(YEAR, 1, @DauNam);

    -- 3. Con trỏ duyệt đơn đã thanh toán của khách trong năm, cộng tiền và đếm đơn.
    --    Tổng dùng BIGINT: mỗi TongTien là INT, cộng nhiều đơn có thể vượt 2.147.483.647.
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

    -- 4. Xét ngưỡng, hạng cao trước
    IF @TongChiTieu >= 4000000 AND @SoDon >= 8
        RETURN N'VVIP';
    IF @TongChiTieu >= 1000000 AND @SoDon >= 3
        RETURN N'VIP';
    RETURN N'THUONG';
END;
