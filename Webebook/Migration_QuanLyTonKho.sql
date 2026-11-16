/* =================================================================
   Migration: Bổ sung quản lý số lượng tồn kho cho Webebook
   Tác giả  : Sinh tự động cho dự án Webebook
   Mục tiêu :
     1. Thêm cột [SoLuongTon] vào bảng dbo.Sach
     2. Tạo bảng dbo.NhapSach            (phiếu nhập sách)
     3. Tạo bảng dbo.ChiTietNhapSach     (chi tiết phiếu nhập)
     4. Trigger tự động:
          - Nhập sách     -> CỘNG  SoLuongTon
          - Bán sách      -> TRỪ   SoLuongTon
          - Hủy/xóa đơn   -> HOÀN  SoLuongTon
          - Sửa số lượng  -> ĐIỀU CHỈNH lại
     5. View tổng hợp tồn kho dbo.vw_TonKhoSach
   Lưu ý    : Script idempotent – chạy nhiều lần KHÔNG gây lỗi.
   ================================================================= */

-- (Nếu kết nối bằng sqlcmd với tham số -d thì có thể bỏ phần USE)
-- USE [datawebebook];
-- GO

SET NOCOUNT ON;
GO

/* -----------------------------------------------------------------
   1. THÊM CỘT SoLuongTon vào bảng Sach
   ----------------------------------------------------------------- */
IF COL_LENGTH('dbo.Sach', 'SoLuongTon') IS NULL
BEGIN
    PRINT N'==> Thêm cột [SoLuongTon] INT NOT NULL DEFAULT 0 vào dbo.Sach';
    ALTER TABLE dbo.Sach
        ADD [SoLuongTon] INT NOT NULL CONSTRAINT DF_Sach_SoLuongTon DEFAULT (0);
END
ELSE
    PRINT N'-- Cột [SoLuongTon] đã tồn tại, bỏ qua.';
GO

/* -----------------------------------------------------------------
   2. BẢNG NhapSach (header phiếu nhập)
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.NhapSach', 'U') IS NULL
BEGIN
    PRINT N'==> Tạo bảng dbo.NhapSach';
    CREATE TABLE dbo.NhapSach (
        [IDPhieuNhap] INT             IDENTITY (1, 1) NOT NULL,
        [IDNguoiDung] INT             NOT NULL,
        [NgayNhap]    DATETIME        NOT NULL CONSTRAINT DF_NhapSach_NgayNhap DEFAULT (GETDATE()),
        [NhaCungCap]  NVARCHAR (200)  NULL,
        [TongTien]    DECIMAL (12, 2) NULL CONSTRAINT DF_NhapSach_TongTien DEFAULT (0),
        [GhiChu]      NVARCHAR (500)  NULL,
        CONSTRAINT PK_NhapSach PRIMARY KEY CLUSTERED ([IDPhieuNhap] ASC),
        CONSTRAINT FK_NhapSach_NguoiDung FOREIGN KEY ([IDNguoiDung])
            REFERENCES dbo.NguoiDung ([IDNguoiDung])
    );
END
ELSE
    PRINT N'-- Bảng dbo.NhapSach đã tồn tại, bỏ qua.';
GO

/* -----------------------------------------------------------------
   3. BẢNG ChiTietNhapSach
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.ChiTietNhapSach', 'U') IS NULL
BEGIN
    PRINT N'==> Tạo bảng dbo.ChiTietNhapSach';
    CREATE TABLE dbo.ChiTietNhapSach (
        [IDChiTietNhap] INT             IDENTITY (1, 1) NOT NULL,
        [IDPhieuNhap]   INT             NOT NULL,
        [IDSach]        INT             NOT NULL,
        [SoLuong]       INT             NOT NULL,
        [DonGiaNhap]    DECIMAL (10, 2) NOT NULL CONSTRAINT DF_CTNS_DonGia DEFAULT (0),
        CONSTRAINT PK_ChiTietNhapSach PRIMARY KEY CLUSTERED ([IDChiTietNhap] ASC),
        CONSTRAINT CK_ChiTietNhapSach_SoLuong CHECK ([SoLuong] > 0),
        CONSTRAINT FK_ChiTietNhapSach_PhieuNhap FOREIGN KEY ([IDPhieuNhap])
            REFERENCES dbo.NhapSach ([IDPhieuNhap]) ON DELETE CASCADE,
        CONSTRAINT FK_ChiTietNhapSach_Sach FOREIGN KEY ([IDSach])
            REFERENCES dbo.Sach ([IDSach])
    );
END
ELSE
    PRINT N'-- Bảng dbo.ChiTietNhapSach đã tồn tại, bỏ qua.';
GO

/* -----------------------------------------------------------------
   4a. TRIGGER: AFTER INSERT trên ChiTietNhapSach -> CỘNG tồn kho
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietNhapSach_Insert', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietNhapSach_Insert;
GO
CREATE TRIGGER dbo.trg_ChiTietNhapSach_Insert
ON dbo.ChiTietNhapSach
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon + i.SoLuong
      FROM dbo.Sach s
      JOIN inserted i ON i.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   4b. TRIGGER: AFTER DELETE trên ChiTietNhapSach -> TRỪ lại tồn
        (khi xóa/rollback phiếu nhập)
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietNhapSach_Delete', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietNhapSach_Delete;
GO
CREATE TRIGGER dbo.trg_ChiTietNhapSach_Delete
ON dbo.ChiTietNhapSach
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon - d.SoLuong
      FROM dbo.Sach s
      JOIN deleted d ON d.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   4c. TRIGGER: AFTER UPDATE trên ChiTietNhapSach -> ĐIỀU CHỈNH
        (sửa số lượng đã nhập)
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietNhapSach_Update', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietNhapSach_Update;
GO
CREATE TRIGGER dbo.trg_ChiTietNhapSach_Update
ON dbo.ChiTietNhapSach
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Hoàn lại số cũ
    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon - d.SoLuong
      FROM dbo.Sach s
      JOIN deleted d ON d.IDSach = s.IDSach;

    -- Cộng vào số mới
    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon + i.SoLuong
      FROM dbo.Sach s
      JOIN inserted i ON i.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   5a. TRIGGER: AFTER INSERT trên ChiTietDonHang -> TRỪ tồn (bán)
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietDonHang_Insert', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietDonHang_Insert;
GO
CREATE TRIGGER dbo.trg_ChiTietDonHang_Insert
ON dbo.ChiTietDonHang
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    /*  Bỏ comment khối bên dưới nếu MUỐN chặn bán khi tồn < số lượng.
        Mặc định: KHÔNG chặn (cho phép tồn âm) để không ảnh hưởng
        logic đặt hàng hiện tại của dự án.

    IF EXISTS (
        SELECT 1
          FROM inserted i
          JOIN dbo.Sach s ON s.IDSach = i.IDSach
         WHERE s.SoLuongTon < i.SoLuong
    )
    BEGIN
        ;THROW 51000, N'Số lượng tồn kho không đủ để bán!', 1;
        RETURN;
    END
    */

    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon - i.SoLuong
      FROM dbo.Sach s
      JOIN inserted i ON i.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   5b. TRIGGER: AFTER DELETE trên ChiTietDonHang -> HOÀN tồn
        (hủy/xóa đơn)
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietDonHang_Delete', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietDonHang_Delete;
GO
CREATE TRIGGER dbo.trg_ChiTietDonHang_Delete
ON dbo.ChiTietDonHang
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon + d.SoLuong
      FROM dbo.Sach s
      JOIN deleted d ON d.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   5c. TRIGGER: AFTER UPDATE trên ChiTietDonHang -> ĐIỀU CHỈNH tồn
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.trg_ChiTietDonHang_Update', 'TR') IS NOT NULL
    DROP TRIGGER dbo.trg_ChiTietDonHang_Update;
GO
CREATE TRIGGER dbo.trg_ChiTietDonHang_Update
ON dbo.ChiTietDonHang
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Hoàn lại số cũ
    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon + d.SoLuong
      FROM dbo.Sach s
      JOIN deleted d ON d.IDSach = s.IDSach;

    -- Trừ tồn theo số mới
    UPDATE s
       SET s.SoLuongTon = s.SoLuongTon - i.SoLuong
      FROM dbo.Sach s
      JOIN inserted i ON i.IDSach = s.IDSach;
END
GO

/* -----------------------------------------------------------------
   6. VIEW vw_TonKhoSach: Tổng nhập / Tổng bán / Tồn hiện tại
   ----------------------------------------------------------------- */
IF OBJECT_ID('dbo.vw_TonKhoSach', 'V') IS NOT NULL
    DROP VIEW dbo.vw_TonKhoSach;
GO
CREATE VIEW dbo.vw_TonKhoSach
AS
SELECT
    s.IDSach,
    s.TenSach,
    s.TacGia,
    s.GiaSach,
    s.SoLuongTon                              AS TonHienTai,
    ISNULL(nhap.TongNhap, 0)                  AS TongDaNhap,
    ISNULL(ban.TongBan, 0)                    AS TongDaBan
FROM dbo.Sach s
LEFT JOIN (
    SELECT IDSach, SUM(SoLuong) AS TongNhap
      FROM dbo.ChiTietNhapSach
     GROUP BY IDSach
) nhap ON nhap.IDSach = s.IDSach
LEFT JOIN (
    SELECT IDSach, SUM(SoLuong) AS TongBan
      FROM dbo.ChiTietDonHang
     GROUP BY IDSach
) ban  ON ban.IDSach = s.IDSach;
GO

PRINT N'=================================================';
PRINT N'  Hoàn tất Migration_QuanLyTonKho';
PRINT N'  - Bảng mới : dbo.NhapSach, dbo.ChiTietNhapSach';
PRINT N'  - Cột mới  : dbo.Sach.SoLuongTon';
PRINT N'  - View     : dbo.vw_TonKhoSach';
PRINT N'  - Triggers : 6 trigger nhập/bán/sửa/xóa';
PRINT N'=================================================';
GO
