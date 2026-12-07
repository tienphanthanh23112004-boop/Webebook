IF OBJECT_ID('dbo.GhiChuDocSach','U') IS NULL
CREATE TABLE dbo.GhiChuDocSach (
 IDNguoiDung int NOT NULL REFERENCES dbo.NguoiDung(IDNguoiDung),
 IDSach int NOT NULL REFERENCES dbo.Sach(IDSach),
 SoChuong int NOT NULL CHECK(SoChuong>0),
 NoiDung nvarchar(max) NOT NULL CHECK(LEN(NoiDung)<=5000),
 NgayCapNhat datetime NOT NULL DEFAULT GETDATE(),
 CONSTRAINT PK_GhiChuDocSach PRIMARY KEY(IDNguoiDung,IDSach,SoChuong)
);
