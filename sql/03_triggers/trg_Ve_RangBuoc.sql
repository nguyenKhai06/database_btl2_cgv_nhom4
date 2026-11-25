-- 03_triggers/trg_Ve_RangBuoc.sql  (Người 1)
-- Câu 1.1: các ràng buộc ngữ nghĩa của VE.
--   RB1  mọi vé trong một đơn cùng một suất chiếu                              → 51001
--   RB5  bảng giá của vé khớp loại ghế, định dạng chiếu, loại ngày của suất    → 51002
--        và GiaVe đúng bằng GiaNiemYet                                         → 51003
--   RB8  ThoiGianInVe rỗng khi đơn chờ; nằm trong T phút sau giờ đặt khi đã TT → 51004
--   RB9  giờ đặt của đơn phải trước giờ bắt đầu suất                           → 51005
--   Chỉ thêm/sửa vé của đơn đang CHO_THANH_TOAN                                → 51006
-- Quy ước: Hợp đồng chung mục 4d (trigger #1), 5 (mã lỗi), 6b (mẫu trigger).
--
-- Vì sao phải tách "vé đổi nội dung" với "vé chỉ đổi giờ in vé":
--   Khi đơn chuyển sang DA_THANH_TOAN, trg_DonHang_TrangThai chạy UPDATE VE SET ThoiGianInVe = ...
--   Lúc đó đơn đã là DA_THANH_TOAN, nếu kiểm luôn "chỉ sửa vé của đơn chờ" (51006) thì việc thanh
--   toán sẽ tự chặn chính nó. Nên vé chỉ đổi ThoiGianInVe thì chỉ kiểm RB8 (giờ in vé hợp lệ).
--
-- Giới hạn đã biết (ghi trong báo cáo):
--   * Ngày lễ không lưu trong CSDL, nên bảng giá loại NGAY_LE được chấp nhận mà không kiểm loại ngày.
--   * DoiTuongKhachHang (người lớn, HSSV, trẻ em) không có trong CSDL để đối chiếu, nên không kiểm.
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_Ve_RangBuoc
ON dbo.VE
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @T INT = dbo.fn_ThoiHanGiuCho();
    DECLARE @ve VARCHAR(10), @dh VARCHAR(10), @tt VARCHAR(14), @sc VARCHAR(10), @sc2 VARCHAR(10),
            @bg VARCHAR(10), @lech NVARCHAR(300), @gia INT, @giaBG INT,
            @tg DATETIME2(0), @bd DATETIME2(0), @in DATETIME2(0), @msg NVARCHAR(400);

    -- Vé "đổi nội dung": vé mới thêm, hoặc vé bị sửa ở bất kỳ cột nào KHÁC ThoiGianInVe.
    -- (Mọi cột khác của VE đều NOT NULL nên so sánh <> là đủ.)
    DECLARE @VeDoi TABLE (MaVe VARCHAR(10) PRIMARY KEY);
    INSERT @VeDoi (MaVe)
    SELECT i.MaVe
    FROM inserted AS i
    LEFT JOIN deleted AS d ON d.MaVe = i.MaVe
    WHERE d.MaVe IS NULL                                   -- vé mới
       OR i.GiaVe <> d.GiaVe OR i.MaBangGia <> d.MaBangGia OR i.MaDonHang <> d.MaDonHang
       OR i.MaSuatChieu <> d.MaSuatChieu OR i.MaChiNhanh <> d.MaChiNhanh
       OR i.MaPhong <> d.MaPhong OR i.SoGhe <> d.SoGhe;

    /* ---------- (1) Chỉ thêm/sửa vé của đơn đang CHO_THANH_TOAN (51006) ---------- */
    -- Đơn mà vé thuộc về (sau khi sửa)
    SELECT TOP (1) @ve = i.MaVe, @dh = dh.MaDonHang, @tt = dh.TrangThai
    FROM inserted AS i
    JOIN @VeDoi      AS x  ON x.MaVe = i.MaVe
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = i.MaDonHang
    WHERE dh.TrangThai <> 'CHO_THANH_TOAN';

    -- Đơn cũ của vé (trường hợp chuyển vé ra khỏi một đơn đã đóng)
    IF @ve IS NULL
        SELECT TOP (1) @ve = d.MaVe, @dh = dh.MaDonHang, @tt = dh.TrangThai
        FROM deleted AS d
        JOIN @VeDoi      AS x  ON x.MaVe = d.MaVe
        JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = d.MaDonHang
        WHERE dh.TrangThai <> 'CHO_THANH_TOAN';

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: chỉ được thêm hoặc sửa vé của đơn đang CHO_THANH_TOAN (vé ', @ve,
                          N', đơn ', @dh, N' đang là ', @tt, N')');
        ROLLBACK;
        THROW 51006, @msg, 1;
    END

    /* ---------- (2) RB1: mọi vé trong một đơn cùng một suất chiếu (51001) ---------- */
    -- Bảng VE lúc này đã chứa cả vé mới, nên so vé mới với mọi vé khác cùng đơn là bắt được cả
    -- trường hợp một câu INSERT nhiều vé khác suất vào cùng một đơn.
    SET @ve = NULL;
    SELECT TOP (1) @ve = i.MaVe, @dh = i.MaDonHang, @sc = i.MaSuatChieu, @sc2 = v.MaSuatChieu
    FROM inserted AS i
    JOIN @VeDoi AS x ON x.MaVe = i.MaVe
    JOIN dbo.VE AS v ON v.MaDonHang = i.MaDonHang AND v.MaSuatChieu <> i.MaSuatChieu;

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: mọi vé trong một đơn phải cùng một suất chiếu (đơn ', @dh,
                          N' đã có vé suất ', @sc2, N', vé ', @ve, N' lại thuộc suất ', @sc, N')');
        ROLLBACK;
        THROW 51001, @msg, 1;
    END

    /* ---------- (3) RB5: bảng giá khớp loại ghế, định dạng, loại ngày (51002) ---------- */
    SET @ve = NULL;
    SELECT TOP (1) @ve = i.MaVe, @bg = bg.MaBangGia,
           -- CONCAT_WS nối các phần khác NULL bằng "; " → chỉ liệt kê đúng những tiêu chí bị lệch
           @lech = CONCAT_WS(N'; ',
               IIF(bg.LoaiGhe <> g.LoaiGhe,
                   CONCAT(N'loại ghế ', bg.LoaiGhe, N' nhưng ghế ', i.SoGhe, N' là ', g.LoaiGhe), NULL),
               IIF(bg.DinhDangChieu <> sc.DinhDangChieu,
                   CONCAT(N'định dạng ', bg.DinhDangChieu, N' nhưng suất chiếu ', sc.DinhDangChieu), NULL),
               IIF(bg.LoaiNgay <> 'NGAY_LE' AND bg.LoaiNgay <> dbo.fn_LoaiNgay(sc.NgayChieu),
                   CONCAT(N'loại ngày ', bg.LoaiNgay, N' nhưng ngày chiếu là ', dbo.fn_LoaiNgay(sc.NgayChieu)), NULL))
    FROM inserted AS i
    JOIN @VeDoi         AS x  ON x.MaVe = i.MaVe
    JOIN dbo.BANG_GIA   AS bg ON bg.MaBangGia = i.MaBangGia
    JOIN dbo.GHE        AS g  ON g.MaChiNhanh = i.MaChiNhanh AND g.MaPhong = i.MaPhong AND g.SoGhe = i.SoGhe
    JOIN dbo.SUAT_CHIEU AS sc ON sc.MaSuatChieu = i.MaSuatChieu
    WHERE bg.LoaiGhe <> g.LoaiGhe
       OR bg.DinhDangChieu <> sc.DinhDangChieu
       OR (bg.LoaiNgay <> 'NGAY_LE' AND bg.LoaiNgay <> dbo.fn_LoaiNgay(sc.NgayChieu));  -- ngày lễ: không kiểm được

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: bảng giá ', @bg, N' không khớp vé ', @ve, N' (', @lech, N')');
        ROLLBACK;
        THROW 51002, @msg, 1;
    END

    /* ---------- (4) RB5: GiaVe đúng bằng giá niêm yết (51003) ---------- */
    SET @ve = NULL;
    SELECT TOP (1) @ve = i.MaVe, @bg = bg.MaBangGia, @gia = i.GiaVe, @giaBG = bg.GiaNiemYet
    FROM inserted AS i
    JOIN @VeDoi       AS x  ON x.MaVe = i.MaVe
    JOIN dbo.BANG_GIA AS bg ON bg.MaBangGia = i.MaBangGia
    WHERE i.GiaVe <> bg.GiaNiemYet;

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: giá vé ', @gia, N' khác giá niêm yết ', @giaBG, N' của bảng giá ', @bg,
                          N' (vé ', @ve, N')');
        ROLLBACK;
        THROW 51003, @msg, 1;
    END

    /* ---------- (5) RB9: giờ đặt của đơn phải trước giờ bắt đầu suất (51005) ---------- */
    SET @ve = NULL;
    SELECT TOP (1) @ve = i.MaVe, @dh = dh.MaDonHang, @tg = dh.ThoiGianDat, @sc = t.MaSuatChieu, @bd = t.BatDau
    FROM inserted AS i
    JOIN @VeDoi                  AS x  ON x.MaVe = i.MaVe
    JOIN dbo.DON_HANG            AS dh ON dh.MaDonHang = i.MaDonHang
    JOIN dbo.v_SuatChieuThoiGian AS t  ON t.MaSuatChieu = i.MaSuatChieu
    WHERE dh.ThoiGianDat >= t.BatDau;

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Vé: đơn ', @dh, N' đặt lúc ', CONVERT(VARCHAR(16), @tg, 120),
                          N', không trước giờ bắt đầu suất ', @sc, N' (', CONVERT(VARCHAR(16), @bd, 120),
                          N') (vé ', @ve, N')');
        ROLLBACK;
        THROW 51005, @msg, 1;
    END

    /* ---------- (6) RB8: ThoiGianInVe theo trạng thái đơn (51004) ---------- */
    -- Xét MỌI vé trong inserted, kể cả vé chỉ đổi giờ in vé:
    --   đơn CHO_THANH_TOAN → giờ in vé phải rỗng
    --   đơn DA_THANH_TOAN  → giờ in vé phải có và nằm trong [giờ đặt, giờ đặt + T phút]
    SET @ve = NULL;
    SELECT TOP (1) @ve = i.MaVe, @dh = dh.MaDonHang, @tt = dh.TrangThai, @tg = dh.ThoiGianDat, @in = i.ThoiGianInVe
    FROM inserted AS i
    JOIN dbo.DON_HANG AS dh ON dh.MaDonHang = i.MaDonHang
    WHERE (dh.TrangThai = 'CHO_THANH_TOAN' AND i.ThoiGianInVe IS NOT NULL)
       OR (dh.TrangThai = 'DA_THANH_TOAN'
           AND (i.ThoiGianInVe IS NULL
                OR i.ThoiGianInVe < dh.ThoiGianDat
                OR i.ThoiGianInVe > DATEADD(MINUTE, @T, dh.ThoiGianDat)));

    IF @ve IS NOT NULL
    BEGIN
        SET @msg = CASE WHEN @tt = 'CHO_THANH_TOAN'
            THEN CONCAT(N'Vé: đơn chưa thanh toán thì vé chưa được có giờ in vé (vé ', @ve, N', đơn ', @dh, N')')
            ELSE CONCAT(N'Vé: giờ in vé phải nằm trong ', @T, N' phút sau giờ đặt (vé ', @ve, N', đơn ', @dh,
                        N' đặt lúc ', CONVERT(VARCHAR(16), @tg, 120), N', in lúc ',
                        ISNULL(CONVERT(VARCHAR(16), @in, 120), N'(rỗng)'), N')')
        END;
        ROLLBACK;
        THROW 51004, @msg, 1;
    END
END;
GO
