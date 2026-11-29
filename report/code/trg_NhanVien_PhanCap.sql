-- trg_NhanVien_PhanCap: RB12 và rời nhau trên NHAN_VIEN, câu 1.1 → 52301, 52401
USE CGV_Nhom4;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER TRIGGER dbo.trg_NhanVien_PhanCap
ON dbo.NHAN_VIEN
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;
    IF EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE(MaQuanLy) OR UPDATE(MaChiNhanh) OR UPDATE(MaNhanVien))
        RETURN;

    DECLARE @nv VARCHAR(10), @cn VARCHAR(10), @ql VARCHAR(10), @cnQL VARCHAR(10),
            @vong NVARCHAR(MAX), @msg NVARCHAR(400);

    SELECT TOP (1) @nv = i.MaNhanVien
    FROM inserted AS i
    JOIN dbo.KHACH_HANG AS kh ON kh.MaKhachHang = i.MaNhanVien
    ORDER BY i.MaNhanVien;
    IF @nv IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Nhân viên: ', @nv, N' đang là khách hàng, không được đồng thời là nhân viên');
        ROLLBACK;
        THROW 52401, @msg, 1;
    END

    ;WITH Chuoi AS (
        SELECT i.MaNhanVien AS Goc, i.MaQuanLy AS Dang,
               CAST(CONCAT(i.MaNhanVien, N' → ', i.MaQuanLy) AS NVARCHAR(MAX)) AS DuongDi, 1 AS Buoc
        FROM inserted AS i
        WHERE i.MaQuanLy IS NOT NULL
        UNION ALL
        SELECT c.Goc, nv.MaQuanLy, CAST(CONCAT(c.DuongDi, N' → ', nv.MaQuanLy) AS NVARCHAR(MAX)), c.Buoc + 1
        FROM Chuoi AS c
        JOIN dbo.NHAN_VIEN AS nv ON nv.MaNhanVien = c.Dang
        WHERE nv.MaQuanLy IS NOT NULL AND c.Dang <> c.Goc AND c.Buoc < 100
    )
    SELECT TOP (1) @vong = DuongDi
    FROM Chuoi
    WHERE Dang = Goc
    ORDER BY Goc, Buoc
    OPTION (MAXRECURSION 100);
    IF @vong IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Nhân viên: phân cấp quản lý tạo vòng lặp (', @vong, N')');
        ROLLBACK;
        THROW 52301, @msg, 1;
    END

    SELECT TOP (1) @nv = e.MaNhanVien, @cn = e.MaChiNhanh, @ql = m.MaNhanVien, @cnQL = m.MaChiNhanh
    FROM dbo.NHAN_VIEN AS e
    JOIN dbo.NHAN_VIEN AS m ON m.MaNhanVien = e.MaQuanLy
    WHERE e.MaChiNhanh <> m.MaChiNhanh
      AND (e.MaNhanVien IN (SELECT MaNhanVien FROM inserted)
           OR e.MaQuanLy IN (SELECT MaNhanVien FROM inserted))
    ORDER BY e.MaNhanVien;
    IF @nv IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Nhân viên: ', @nv, N' làm ở ', @cn, N' nhưng cấp trên ', @ql, N' làm ở ', @cnQL);
        ROLLBACK;
        THROW 52301, @msg, 1;
    END

    SELECT TOP (1) @nv = i.MaNhanVien, @cnQL = cn.MaChiNhanh, @cn = i.MaChiNhanh, @ql = i.MaQuanLy
    FROM inserted AS i
    JOIN dbo.CHI_NHANH AS cn ON cn.MaNVQuanLy = i.MaNhanVien
    WHERE cn.MaChiNhanh <> i.MaChiNhanh OR i.MaQuanLy IS NOT NULL
    ORDER BY i.MaNhanVien;
    IF @nv IS NOT NULL
    BEGIN
        SET @msg = IIF(@cn <> @cnQL,
                       CONCAT(N'Nhân viên: ', @nv, N' đang quản lý ', @cnQL, N' nên không được chuyển sang ', @cn),
                       CONCAT(N'Nhân viên: ', @nv, N' đang quản lý ', @cnQL, N' nên không được có cấp trên (', @ql, N')'));
        ROLLBACK;
        THROW 52301, @msg, 1;
    END

    SELECT TOP (1) @nv = i.MaNhanVien, @cn = i.MaChiNhanh, @ql = cn.MaNVQuanLy
    FROM inserted AS i
    JOIN dbo.CHI_NHANH AS cn ON cn.MaChiNhanh = i.MaChiNhanh
    WHERE i.MaQuanLy IS NULL AND cn.MaNVQuanLy IS NOT NULL AND cn.MaNVQuanLy <> i.MaNhanVien
    ORDER BY i.MaNhanVien;
    IF @nv IS NOT NULL
    BEGIN
        SET @msg = CONCAT(N'Nhân viên: ', @nv, N' không có cấp trên nhưng không phải quản lý ', @cn,
                          N' (quản lý là ', @ql, N')');
        ROLLBACK;
        THROW 52301, @msg, 1;
    END
END;
GO
