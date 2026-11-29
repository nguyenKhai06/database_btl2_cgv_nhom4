-- RB8: chuyển đơn chờ quá T phút sang HET_HAN
-- Gọi từ thủ tục khác: DECLARE @kq TABLE (SoDonHetHan INT); INSERT INTO @kq EXEC dbo.sp_XuLyDonQuaHan;
CREATE OR ALTER PROCEDURE dbo.sp_XuLyDonQuaHan
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @T      INT          = dbo.fn_ThoiHanGiuCho();
    DECLARE @BayGio DATETIME2(0) = SYSDATETIME();
    DECLARE @DaXuLy TABLE (MaDonHang VARCHAR(10) PRIMARY KEY);

    BEGIN TRY
        BEGIN TRAN;

        UPDATE dbo.DON_HANG
        SET TrangThai = 'HET_HAN'
        OUTPUT inserted.MaDonHang INTO @DaXuLy (MaDonHang)
        WHERE TrangThai = 'CHO_THANH_TOAN'
          AND DATEADD(MINUTE, @T, ThoiGianDat) <= @BayGio;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH

    SELECT COUNT(*) AS SoDonHetHan FROM @DaXuLy;
END;
GO
