-- 00_create_db.sql  (Người 1)
-- Xóa CSDL cũ (nếu có) rồi tạo lại từ đầu. Chạy lại an toàn nhiều lần.
USE master;
GO

IF DB_ID(N'CGV_Nhom4') IS NOT NULL
BEGIN
    -- Ngắt mọi kết nối đang mở (kể cả Flask) trước khi xóa
    ALTER DATABASE CGV_Nhom4 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE CGV_Nhom4;
END
GO

CREATE DATABASE CGV_Nhom4 COLLATE Vietnamese_CI_AS;
GO
