-- Migration: Physical book delivery tracking for DonHang and default address for NguoiDung.
-- Safe to run multiple times on an existing database.
SET XACT_ABORT ON;
GO

IF COL_LENGTH('dbo.NguoiDung', 'DiaChi') IS NULL
    ALTER TABLE dbo.NguoiDung ADD DiaChi NVARCHAR(500) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'TenNguoiNhan') IS NULL
    ALTER TABLE dbo.DonHang ADD TenNguoiNhan NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'SoDienThoaiNhan') IS NULL
    ALTER TABLE dbo.DonHang ADD SoDienThoaiNhan NVARCHAR(20) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'DiaChiGiaoHang') IS NULL
    ALTER TABLE dbo.DonHang ADD DiaChiGiaoHang NVARCHAR(500) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'GhiChuGiaoHang') IS NULL
    ALTER TABLE dbo.DonHang ADD GhiChuGiaoHang NVARCHAR(500) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'TrangThaiGiaoHang') IS NULL
    ALTER TABLE dbo.DonHang ADD TrangThaiGiaoHang NVARCHAR(50) NULL
        CONSTRAINT DF_DonHang_TrangThaiGiaoHang DEFAULT ('Pending');
GO

IF COL_LENGTH('dbo.DonHang', 'DonViVanChuyen') IS NULL
    ALTER TABLE dbo.DonHang ADD DonViVanChuyen NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'MaVanDon') IS NULL
    ALTER TABLE dbo.DonHang ADD MaVanDon NVARCHAR(100) NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'NgayCapNhatGiaoHang') IS NULL
    ALTER TABLE dbo.DonHang ADD NgayCapNhatGiaoHang DATETIME NULL;
GO

IF COL_LENGTH('dbo.DonHang', 'NgayGiaoThanhCong') IS NULL
    ALTER TABLE dbo.DonHang ADD NgayGiaoThanhCong DATETIME NULL;
GO

UPDATE dbo.DonHang
SET TrangThaiGiaoHang = CASE
        WHEN TrangThaiThanhToan IN ('Cancelled', 'Failed') THEN 'Cancelled'
        ELSE 'Pending'
    END,
    NgayCapNhatGiaoHang = ISNULL(NgayCapNhatGiaoHang, ISNULL(NgayDat, GETDATE()))
WHERE TrangThaiGiaoHang IS NULL;
GO
