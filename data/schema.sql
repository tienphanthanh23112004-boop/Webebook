-- Webebook schema only. No accounts, passwords, orders, rows, or uploaded content are included.
-- Run in a NEW/EMPTY datawebebook database. No DROP or data reset is performed.
IF DB_ID(N'datawebebook') IS NULL EXEC(N'CREATE DATABASE [datawebebook]');
GO
USE [datawebebook];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE TABLE [dbo].[ChiTietDonHang] (
    [IDChiTiet] [int] IDENTITY(1,1) NOT NULL,
    [IDDonHang] [int] NOT NULL,
    [IDSach] [int] NOT NULL,
    [SoLuong] [int] NOT NULL CONSTRAINT [DF__ChiTietDo__SoLuo__4316F928] DEFAULT ((1)),
    [Gia] [decimal](10,2) NOT NULL
);
GO
ALTER TABLE [dbo].[ChiTietDonHang] ADD CONSTRAINT [PK__ChiTietD__EF38009B757DC687] PRIMARY KEY CLUSTERED ([IDChiTiet] ASC);
GO
CREATE TABLE [dbo].[ChiTietNhapSach] (
    [IDChiTietNhap] [int] IDENTITY(1,1) NOT NULL,
    [IDPhieuNhap] [int] NOT NULL,
    [IDSach] [int] NOT NULL,
    [SoLuong] [int] NOT NULL,
    [DonGiaNhap] [decimal](10,2) NOT NULL CONSTRAINT [DF_CTNS_DonGia] DEFAULT ((0))
);
GO
ALTER TABLE [dbo].[ChiTietNhapSach] ADD CONSTRAINT [PK_ChiTietNhapSach] PRIMARY KEY CLUSTERED ([IDChiTietNhap] ASC);
GO
CREATE TABLE [dbo].[DanhGiaSach] (
    [IDDanhGia] [int] IDENTITY(1,1) NOT NULL,
    [IDNguoiDung] [int] NOT NULL,
    [IDSach] [int] NOT NULL,
    [Diem] [int] NOT NULL,
    [NhanXet] [nvarchar](MAX) NULL,
    [NgayDanhGia] [datetime] NOT NULL CONSTRAINT [DF__DanhGiaSa__NgayD__47DBAE45] DEFAULT (getdate())
);
GO
ALTER TABLE [dbo].[DanhGiaSach] ADD CONSTRAINT [PK__DanhGiaS__C216E48DD0F5063D] PRIMARY KEY CLUSTERED ([IDDanhGia] ASC);
GO
CREATE TABLE [dbo].[DonHang] (
    [IDDonHang] [int] IDENTITY(1,1) NOT NULL,
    [IDNguoiDung] [int] NOT NULL,
    [NgayDat] [datetime] NULL CONSTRAINT [DF__DonHang__NgayDat__02FC7413] DEFAULT (getdate()),
    [SoTien] [decimal](10,2) NULL,
    [TrangThaiThanhToan] [nvarchar](50) NULL CONSTRAINT [DF__DonHang__TrangTh__03F0984C] DEFAULT ('Pending'),
    [PhuongThucThanhToan] [nvarchar](50) NULL,
    [TenNguoiNhan] [nvarchar](100) NULL,
    [SoDienThoaiNhan] [nvarchar](20) NULL,
    [DiaChiGiaoHang] [nvarchar](500) NULL,
    [GhiChuGiaoHang] [nvarchar](500) NULL,
    [TrangThaiGiaoHang] [nvarchar](50) NULL CONSTRAINT [DF_DonHang_TrangThaiGiaoHang] DEFAULT ('Pending'),
    [DonViVanChuyen] [nvarchar](100) NULL,
    [MaVanDon] [nvarchar](100) NULL,
    [NgayCapNhatGiaoHang] [datetime] NULL,
    [NgayGiaoThanhCong] [datetime] NULL
);
GO
ALTER TABLE [dbo].[DonHang] ADD CONSTRAINT [PK__DonHang__9CA232F72AF222FC] PRIMARY KEY CLUSTERED ([IDDonHang] ASC);
GO
CREATE TABLE [dbo].[GioHang] (
    [IDGioHang] [int] IDENTITY(1,1) NOT NULL,
    [IDSach] [int] NOT NULL,
    [IDNguoiDung] [int] NOT NULL,
    [SoLuong] [int] NULL
);
GO
ALTER TABLE [dbo].[GioHang] ADD CONSTRAINT [PK__GioHang__0B2CDDAE754BF7C0] PRIMARY KEY CLUSTERED ([IDGioHang] ASC);
GO
CREATE TABLE [dbo].[NguoiDung] (
    [IDNguoiDung] [int] IDENTITY(1,1) NOT NULL,
    [Username] [nvarchar](50) NOT NULL,
    [Email] [nvarchar](100) NOT NULL,
    [MatKhau] [nvarchar](255) NOT NULL,
    [DienThoai] [nvarchar](20) NULL,
    [Ten] [nvarchar](100) NULL,
    [VaiTro] [int] NULL CONSTRAINT [DF__NguoiDung__VaiTr__38996AB5] DEFAULT ((1)),
    [AnhNen] [varbinary](MAX) NULL,
    [TrangThai] [nvarchar](20) NULL CONSTRAINT [DF__NguoiDung__Trang__398D8EEE] DEFAULT ('Active'),
    [DiaChi] [nvarchar](500) NULL
);
GO
ALTER TABLE [dbo].[NguoiDung] ADD CONSTRAINT [PK__NguoiDun__FCD7DB091B3F0CAA] PRIMARY KEY CLUSTERED ([IDNguoiDung] ASC);
GO
ALTER TABLE [dbo].[NguoiDung] ADD CONSTRAINT [UQ__NguoiDun__536C85E49D133134] UNIQUE NONCLUSTERED ([Username] ASC);
GO
ALTER TABLE [dbo].[NguoiDung] ADD CONSTRAINT [UQ__NguoiDun__A9D105349910DDF8] UNIQUE NONCLUSTERED ([Email] ASC);
GO
CREATE TABLE [dbo].[NhapSach] (
    [IDPhieuNhap] [int] IDENTITY(1,1) NOT NULL,
    [IDNguoiDung] [int] NOT NULL,
    [NgayNhap] [datetime] NOT NULL CONSTRAINT [DF_NhapSach_NgayNhap] DEFAULT (getdate()),
    [NhaCungCap] [nvarchar](200) NULL,
    [TongTien] [decimal](12,2) NULL CONSTRAINT [DF_NhapSach_TongTien] DEFAULT ((0)),
    [GhiChu] [nvarchar](500) NULL
);
GO
ALTER TABLE [dbo].[NhapSach] ADD CONSTRAINT [PK_NhapSach] PRIMARY KEY CLUSTERED ([IDPhieuNhap] ASC);
GO
CREATE TABLE [dbo].[NoiDungSach] (
    [IDNoiDung] [int] IDENTITY(1,1) NOT NULL,
    [IDSach] [int] NOT NULL,
    [SoChuong] [int] NOT NULL,
    [TenChuong] [nvarchar](255) NULL,
    [LoaiNoiDung] [nvarchar](50) NOT NULL,
    [DuongDan] [nvarchar](MAX) NULL,
    [NoiDungText] [nvarchar](MAX) NULL,
    [NgayTao] [datetime] NULL CONSTRAINT [DF__NoiDungSa__NgayT__52593CB8] DEFAULT (getdate())
);
GO
ALTER TABLE [dbo].[NoiDungSach] ADD CONSTRAINT [PK__NoiDungS__96621A0B9D90913D] PRIMARY KEY CLUSTERED ([IDNoiDung] ASC);
GO
ALTER TABLE [dbo].[NoiDungSach] ADD CONSTRAINT [UQ_Sach_Chuong] UNIQUE NONCLUSTERED ([IDSach] ASC, [SoChuong] ASC);
GO
CREATE TABLE [dbo].[Sach] (
    [IDSach] [int] IDENTITY(1,1) NOT NULL,
    [TenSach] [nvarchar](255) NULL,
    [TacGia] [nvarchar](100) NULL,
    [GiaSach] [decimal](10,2) NULL,
    [MoTa] [nvarchar](MAX) NULL,
    [TrangThaiNoiDung] [nvarchar](50) NULL,
    [DuongDanBiaSach] [nvarchar](500) NULL,
    [LoaiSach] [nvarchar](50) NULL,
    [TheLoaiChuoi] [nvarchar](MAX) NULL,
    [NhaXuatBan] [nvarchar](100) NULL,
    [NhomDich] [nvarchar](100) NULL,
    [SoLuongTon] [int] NOT NULL CONSTRAINT [DF_Sach_SoLuongTon] DEFAULT ((0))
);
GO
ALTER TABLE [dbo].[Sach] ADD CONSTRAINT [PK__Sach__C6F2F76BCDD0F23C] PRIMARY KEY CLUSTERED ([IDSach] ASC);
GO
CREATE TABLE [dbo].[TuongTac] (
    [IDTuongTac] [int] IDENTITY(1,1) NOT NULL,
    [IDNguoiDung] [int] NOT NULL,
    [IDSach] [int] NOT NULL,
    [SoChap] [int] NULL,
    [BinhLuan] [nvarchar](MAX) NULL,
    [NgayBinhLuan] [datetime] NULL CONSTRAINT [DF__TuongTac__NgayBi__5629CD9C] DEFAULT (getdate())
);
GO
ALTER TABLE [dbo].[TuongTac] ADD CONSTRAINT [PK__TuongTac__061BD17A138814CD] PRIMARY KEY CLUSTERED ([IDTuongTac] ASC);
GO
CREATE TABLE [dbo].[TuSach] (
    [IDNguoiDung] [int] NOT NULL,
    [IDSach] [int] NOT NULL,
    [NgayThem] [datetime] NULL CONSTRAINT [DF__TuSach__NgayThem__5AEE82B9] DEFAULT (getdate()),
    [ViTriDoc] [nvarchar](50) NULL
);
GO
ALTER TABLE [dbo].[TuSach] ADD CONSTRAINT [PK__TuSach__50B8F47F6D7C8565] PRIMARY KEY CLUSTERED ([IDNguoiDung] ASC, [IDSach] ASC);
GO
ALTER TABLE [dbo].[ChiTietNhapSach] WITH CHECK ADD CONSTRAINT [CK_ChiTietNhapSach_SoLuong] CHECK ([SoLuong]>(0));
GO
ALTER TABLE [dbo].[DanhGiaSach] WITH CHECK ADD CONSTRAINT [CK_DanhGiaSach_Diem] CHECK ([Diem]>=(1) AND [Diem]<=(5));
GO
ALTER TABLE [dbo].[Sach] WITH CHECK ADD CONSTRAINT [CK_Sach_StockNonNegative] CHECK ([SoLuongTon]>=(0));
GO
ALTER TABLE [dbo].[ChiTietNhapSach] WITH CHECK ADD CONSTRAINT [FK_ChiTietNhapSach_PhieuNhap] FOREIGN KEY ([IDPhieuNhap]) REFERENCES [dbo].[NhapSach] ([IDPhieuNhap]) ON DELETE CASCADE ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[DonHang] WITH CHECK ADD CONSTRAINT [FK__DonHang__IDNguoi__04E4BC85] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[NhapSach] WITH CHECK ADD CONSTRAINT [FK_NhapSach_NguoiDung] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[DanhGiaSach] WITH CHECK ADD CONSTRAINT [FK__DanhGiaSa__IDNgu__48CFD27E] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE CASCADE ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[GioHang] WITH CHECK ADD CONSTRAINT [FK__GioHang__IDNguoi__4E88ABD4] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[TuongTac] WITH CHECK ADD CONSTRAINT [FK__TuongTac__IDNguo__5812160E] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[TuSach] WITH CHECK ADD CONSTRAINT [FK__TuSach__IDNguoiD__5CD6CB2B] FOREIGN KEY ([IDNguoiDung]) REFERENCES [dbo].[NguoiDung] ([IDNguoiDung]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[ChiTietNhapSach] WITH CHECK ADD CONSTRAINT [FK_ChiTietNhapSach_Sach] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[ChiTietDonHang] WITH CHECK ADD CONSTRAINT [FK__ChiTietDo__IDSac__440B1D61] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[DanhGiaSach] WITH CHECK ADD CONSTRAINT [FK__DanhGiaSa__IDSac__49C3F6B7] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE CASCADE ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[GioHang] WITH CHECK ADD CONSTRAINT [FK__GioHang__IDSach__4D94879B] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[NoiDungSach] WITH CHECK ADD CONSTRAINT [FK__NoiDungSa__IDSac__534D60F1] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE CASCADE ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[TuongTac] WITH CHECK ADD CONSTRAINT [FK__TuongTac__IDSach__571DF1D5] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE NO ACTION ON UPDATE NO ACTION;
GO
ALTER TABLE [dbo].[TuSach] WITH CHECK ADD CONSTRAINT [FK__TuSach__IDSach__5BE2A6F2] FOREIGN KEY ([IDSach]) REFERENCES [dbo].[Sach] ([IDSach]) ON DELETE NO ACTION ON UPDATE NO ACTION;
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

CREATE   TRIGGER dbo.trg_ChiTietDonHang_Delete ON dbo.ChiTietDonHang AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE s SET SoLuongTon=s.SoLuongTon+d.Quantity FROM dbo.Sach s JOIN (
        SELECT x.IDSach,SUM(x.SoLuong) Quantity FROM deleted x JOIN dbo.DonHang dh ON dh.IDDonHang=x.IDDonHang
        WHERE dh.TrangThaiThanhToan IN ('Pending','Completed') GROUP BY x.IDSach
    ) d ON d.IDSach=s.IDSach;
END;

GO

CREATE   TRIGGER dbo.trg_ChiTietDonHang_Insert ON dbo.ChiTietDonHang AFTER INSERT AS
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

CREATE   TRIGGER dbo.trg_ChiTietDonHang_Update ON dbo.ChiTietDonHang AFTER UPDATE AS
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

CREATE   TRIGGER dbo.trg_ChiTietNhapSach_Delete ON dbo.ChiTietNhapSach AFTER DELETE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @delta TABLE (IDSach INT PRIMARY KEY, Quantity INT NOT NULL);
    INSERT @delta SELECT IDSach,SUM(SoLuong) FROM deleted GROUP BY IDSach;
    UPDATE s WITH (UPDLOCK,HOLDLOCK) SET SoLuongTon=s.SoLuongTon-d.Quantity
        FROM dbo.Sach s JOIN @delta d ON d.IDSach=s.IDSach WHERE s.SoLuongTon>=d.Quantity;
    IF @@ROWCOUNT<>(SELECT COUNT(*) FROM @delta) THROW 51003, 'Cannot remove receipt: stock has already been sold.', 1;
END;

GO

CREATE   TRIGGER dbo.trg_ChiTietNhapSach_Insert ON dbo.ChiTietNhapSach AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE SoLuong IS NULL OR SoLuong<=0) THROW 51002, 'Invalid receipt quantity.', 1;
    UPDATE s SET SoLuongTon=s.SoLuongTon+d.Quantity FROM dbo.Sach s JOIN
        (SELECT IDSach,SUM(SoLuong) Quantity FROM inserted GROUP BY IDSach) d ON d.IDSach=s.IDSach;
END;

GO

CREATE   TRIGGER dbo.trg_ChiTietNhapSach_Update ON dbo.ChiTietNhapSach AFTER UPDATE AS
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

CREATE   TRIGGER dbo.trg_DonHang_StockStatus ON dbo.DonHang AFTER UPDATE AS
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

GO
IF OBJECT_ID('dbo.GhiChuDocSach','U') IS NULL
CREATE TABLE dbo.GhiChuDocSach (
 IDNguoiDung int NOT NULL REFERENCES dbo.NguoiDung(IDNguoiDung),
 IDSach int NOT NULL REFERENCES dbo.Sach(IDSach),
 SoChuong int NOT NULL CHECK(SoChuong>0),
 NoiDung nvarchar(max) NOT NULL CHECK(LEN(NoiDung)<=5000),
 NgayCapNhat datetime NOT NULL DEFAULT GETDATE(),
 CONSTRAINT PK_GhiChuDocSach PRIMARY KEY(IDNguoiDung,IDSach,SoChuong)
);
