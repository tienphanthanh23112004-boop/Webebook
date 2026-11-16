-- Run after Migration_QuanLyTonKho.sql. Stock is owned by these triggers, never subtracted twice by C#.
-- Pending orders reserve stock (legacy behavior); Completed grants access; cancelled/failed release stock.
SET XACT_ABORT ON;
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_Sach_StockNonNegative')
    ALTER TABLE dbo.Sach WITH CHECK ADD CONSTRAINT CK_Sach_StockNonNegative CHECK (SoLuongTon >= 0);
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietDonHang_Insert ON dbo.ChiTietDonHang AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE SoLuong IS NULL OR SoLuong<=0) THROW 51000, 'Invalid order quantity.', 1;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT i.IDSach,SUM(i.SoLuong) FROM inserted i JOIN dbo.DonHang dh ON dh.IDDonHang=i.IDDonHang
        WHERE dh.TrangThaiThanhToan IN ('Pending','Completed') GROUP BY i.IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon-d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon>=d.Quantity;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51001, 'Insufficient stock.', 1;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietDonHang_Delete ON dbo.ChiTietDonHang AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE s SET SoLuongTon=s.SoLuongTon+d.Quantity FROM dbo.Sach s JOIN (
        SELECT x.IDSach,SUM(x.SoLuong) Quantity FROM deleted x JOIN dbo.DonHang dh ON dh.IDDonHang=x.IDDonHang
        WHERE dh.TrangThaiThanhToan IN ('Pending','Completed') GROUP BY x.IDSach
    ) d ON d.IDSach=s.IDSach;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietDonHang_Update ON dbo.ChiTietDonHang AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE SoLuong IS NULL OR SoLuong<=0) THROW 51000, 'Invalid order quantity.', 1;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT IDSach,SUM(Quantity) FROM (
        SELECT i.IDSach,i.SoLuong Quantity FROM inserted i JOIN dbo.DonHang dh ON dh.IDDonHang=i.IDDonHang WHERE dh.TrangThaiThanhToan IN ('Pending','Completed')
        UNION ALL SELECT d.IDSach,-d.SoLuong FROM deleted d JOIN dbo.DonHang dh ON dh.IDDonHang=d.IDDonHang WHERE dh.TrangThaiThanhToan IN ('Pending','Completed')
    ) q GROUP BY IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon-d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon-d.Quantity>=0;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51001, 'Insufficient stock.', 1;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_DonHang_StockStatus ON dbo.DonHang AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT ct.IDSach,SUM(ct.SoLuong * (
        CASE WHEN i.TrangThaiThanhToan IN ('Pending','Completed') THEN 1 ELSE 0 END -
        CASE WHEN d.TrangThaiThanhToan IN ('Pending','Completed') THEN 1 ELSE 0 END))
        FROM inserted i JOIN deleted d ON d.IDDonHang=i.IDDonHang
        JOIN dbo.ChiTietDonHang ct ON ct.IDDonHang=i.IDDonHang GROUP BY ct.IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon-d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon-d.Quantity>=0;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51001, 'Insufficient stock to reactivate order.', 1;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietNhapSach_Insert ON dbo.ChiTietNhapSach AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE SoLuong IS NULL OR SoLuong<=0) THROW 51002, 'Invalid receipt quantity.', 1;
    UPDATE s SET SoLuongTon=s.SoLuongTon+d.Quantity FROM dbo.Sach s JOIN
        (SELECT IDSach,SUM(SoLuong) Quantity FROM inserted GROUP BY IDSach) d ON d.IDSach=s.IDSach;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietNhapSach_Delete ON dbo.ChiTietNhapSach AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT IDSach,SUM(SoLuong) FROM deleted GROUP BY IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon-d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon>=d.Quantity;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51003, 'Cannot remove receipt: stock has already been sold.', 1;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_ChiTietNhapSach_Update ON dbo.ChiTietNhapSach AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE SoLuong IS NULL OR SoLuong<=0) THROW 51002, 'Invalid receipt quantity.', 1;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT IDSach,SUM(Quantity) FROM (
        SELECT IDSach,SoLuong Quantity FROM inserted UNION ALL SELECT IDSach,-SoLuong FROM deleted
    ) q GROUP BY IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon+d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon+d.Quantity>=0;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51003, 'Cannot change receipt: insufficient stock.', 1;
END;
GO
