-- 07_functions.sql  (Người 4)
-- Câu 2.4: fn_HangThanhVien, fn_GoiYGheLienTiep.
-- Quy ước: xem tài liệu "Hợp đồng chung BTL2 - Nhóm 4" (mục 1c, 4b, 6c, RB8d ở mục 3).
-- Mỗi đối tượng (thủ tục, hàm, view, trigger) kết thúc bằng GO.
-- Hàm không được THROW: tham số sai thì trả chuỗi bắt đầu bằng N'Lỗi: '.
-- Con trỏ khai báo LOCAL FAST_FORWARD và luôn CLOSE, DEALLOCATE trước khi RETURN.
USE CGV_Nhom4;
GO

/* =====================================================================
   fn_HangThanhVien(@MaKhachHang, @Nam) → THUONG | VIP | VVIP | 'Lỗi: …'
   Xét hạng thành viên theo chi tiêu của khách trong một năm dương lịch.
     - Chỉ tính đơn DA_THANH_TOAN (đơn chờ và đơn hết hạn không phải chi tiêu thật).
     - Năm của đơn lấy theo DON_HANG.ThoiGianDat. Đơn đã thanh toán luôn được trả trong T phút
       sau giờ đặt (RB8), và trigger trg_DonHang_TrangThai khóa không cho sửa ThoiGianDat, nên
       đây là mốc ổn định của giao dịch. Giờ in vé nằm ở VE (mỗi vé một dòng) chứ không ở đơn.
     - Ngưỡng (đề xuất ở Hợp đồng mục 4b): VVIP từ 4.000.000 đ và 8 đơn; VIP từ 1.000.000 đ
       và 3 đơn; còn lại THUONG. Phải đạt CẢ tiền lẫn số đơn. Xét VVIP trước vì VVIP cũng đạt VIP.
     - Giả định miền năm (hợp đồng chưa chốt): từ 2000 đến năm hiện tại. Năm tương lai chưa có
       chi tiêu nên báo lỗi thay vì trả THUONG gây hiểu nhầm.
   ===================================================================== */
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
GO

/* =====================================================================
   fn_GoiYGheLienTiep(@MaSuatChieu, @SoGhe) → 'B03-B06' | NULL | 'Lỗi: …'
   Gợi ý dãy @SoGhe ghế trống liền nhau trong cùng một hàng của phòng chiếu suất đó.
     - Kiểm theo thứ tự ở Hợp đồng mục 4b: suất tồn tại, chưa bắt đầu (BatDau lấy từ
       v_SuatChieuThoiGian, mục 1c), 1 ≤ @SoGhe ≤ 10.
     - Trạng thái ghế theo RB8d: ghế BẬN nếu có vé của suất này thuộc đơn DA_THANH_TOAN, hoặc
       thuộc đơn CHO_THANH_TOAN còn hạn T phút (T lấy từ fn_ThoiHanGiuCho(), mục 1c).
       Mốc hết hạn dùng DATETIME2(0) giống sp_XuLyDonQuaHan.
       Đơn hết hạn khi ThoiGianDat + T <= thời điểm hiện tại đã làm tròn tới giây.
       Đơn chờ hết hạn chưa được dọn thì ghế vẫn được coi là trống.
     - Con trỏ duyệt ghế của phòng theo SoGhe tăng dần. SoGhe luôn có dạng chữ cái + 2 chữ số
       (CK_Ghe_SoGhe) nên thứ tự chuỗi chính là thứ tự hàng rồi số: A01, A02, …, A10, B01.
     - Vòng lặp đếm ghế trống liên tiếp; đếm lại từ đầu khi gặp ghế bận, sang hàng mới, hoặc
       số ghế bị nhảy (ví dụ phòng không có ghế D03 thì D02 và D04 không liền nhau).
     - Trả dãy ĐẦU TIÊN tìm được, dạng <ghế đầu>-<ghế cuối>; cần 1 ghế thì ra 'A01-A01'.
       Không có dãy nào thì trả NULL.
   ===================================================================== */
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
GO
