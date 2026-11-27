-- Hỗ trợ RB8: chuyển mọi đơn CHO_THANH_TOAN đã quá T phút sang HET_HAN.
--   Việc xóa vé (trả ghế trống) do trg_DonHang_TrangThai tự làm khi đơn sang HET_HAN.
--   Trả về 1 dòng: SoDonHetHan = số đơn vừa được chuyển.
--   Ai gọi: ứng dụng trước khi mở sơ đồ ghế; sp_SuatChieu_Xoa trước khi xóa suất;
--           08_seed.sql để tạo đơn hết hạn mẫu; gọi tay khi demo (hoặc job SQL Server Agent).
--   Gọi từ thủ tục khác mà không muốn tập kết quả lọt ra ứng dụng:
--       DECLARE @kq TABLE (SoDonHetHan INT); INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
CREATE OR ALTER PROCEDURE dbo.sp_XuLyDonQuaHan
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;   -- có lỗi giữa chừng thì hủy cả giao dịch, không để dở dang

    DECLARE @T      INT          = dbo.fn_ThoiHanGiuCho();   -- không viết cứng số 10
    DECLARE @BayGio DATETIME2(0) = SYSDATETIME();
    -- Ghi lại mã các đơn vừa chuyển để đếm (không dùng @@ROWCOUNT vì trigger chạy kèm có thể làm đổi nó)
    DECLARE @DaXuLy TABLE (MaDonHang VARCHAR(10) PRIMARY KEY);

    BEGIN TRY
        BEGIN TRAN;

        -- Một câu UPDATE cho mọi đơn quá hạn; trigger trg_DonHang_TrangThai chạy một lần cho cả tập
        UPDATE dbo.DON_HANG
        SET TrangThai = 'HET_HAN'
        OUTPUT inserted.MaDonHang INTO @DaXuLy (MaDonHang)
        WHERE TrangThai = 'CHO_THANH_TOAN'
          AND DATEADD(MINUTE, @T, ThoiGianDat) <= @BayGio;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;   -- đẩy nguyên lỗi (nếu có, từ trigger) lên bên gọi
    END CATCH

    SELECT COUNT(*) AS SoDonHetHan FROM @DaXuLy;
END;
GO
