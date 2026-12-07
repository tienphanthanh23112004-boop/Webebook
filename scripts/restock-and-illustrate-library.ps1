param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$app = Join-Path $root 'Webebook\Webebook'
$marker = 'Library restock +50 and illustrations 2026-11-22 v1'
$slugs = @('ben-kia-deo-gio', 'ngon-hai-dang-cuoi-vinh', 'chu-cao-va-chiec-chuong-gio')
$config = [xml](Get-Content (Join-Path $app 'Web.config'))
$cs = ($config.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString
$connection = New-Object Data.SqlClient.SqlConnection($cs)
$tx = $null
try {
    $connection.Open()
    $tx = $connection.BeginTransaction([Data.IsolationLevel]::Serializable)
    $command = $connection.CreateCommand()
    $command.Transaction = $tx
    $command.CommandText = 'SELECT COUNT(*) FROM dbo.NhapSach WITH (UPDLOCK,HOLDLOCK) WHERE GhiChu=@Marker'
    [void]$command.Parameters.AddWithValue('@Marker', $marker)
    if ([int]$command.ExecuteScalar() -gt 0) {
        $tx.Rollback(); $tx = $null
        Write-Output 'Already applied; no additional stock added.'
        return
    }
    $command.Parameters.Clear()
    $command.CommandText = 'SELECT IDSach,TenSach,SoLuongTon FROM dbo.Sach WITH (UPDLOCK,HOLDLOCK) ORDER BY IDSach'
    $before = New-Object Data.DataTable
    $before.Load($command.ExecuteReader())
    if ($before.Rows.Count -eq 0) { throw 'No books found.' }
    $illustrations = @()
    foreach ($slug in $slugs) {
        $command.Parameters.Clear()
        $command.CommandText = 'SELECT IDSach FROM dbo.Sach WHERE DuongDanBiaSach=@Cover'
        [void]$command.Parameters.AddWithValue('@Cover', ('~/Images/Library/' + $slug + '.svg'))
        $id = $command.ExecuteScalar()
        if ($null -eq $id -or $id -is [DBNull]) { throw "Missing book: $slug" }
        $paths = @()
        for ($page = 1; $page -le 2; $page++) {
            $source = Join-Path $root "output\reading-illustrations\$slug-$page.png"
            if (!(Test-Path -LiteralPath $source)) { throw "Generate illustration first: $source" }
            $relative = "/BookContent/Sach_$id/LibraryIllustrations/page_00$page.png"
            $destination = Join-Path $app $relative.TrimStart('/')
            if ($Apply) {
                New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
                Copy-Item -LiteralPath $source -Destination $destination -Force
            }
            $paths += $relative
        }
        $illustrations += [pscustomobject]@{BookId=[int]$id; Slug=$slug; Paths=($paths -join ',')}
    }
    if (!$Apply) {
        $tx.Rollback(); $tx = $null
        Write-Output ("Preview: {0} books +50 each, 6 images in 3 illustration chapters. Use -Apply." -f $before.Rows.Count)
        return
    }
    $command.Parameters.Clear()
    $command.CommandText = @'
DECLARE @AdminId int = (SELECT TOP (1) IDNguoiDung FROM dbo.NguoiDung WHERE VaiTro=0 ORDER BY IDNguoiDung);
IF @AdminId IS NULL THROW 51000, 'No admin available for stock receipt.', 1;
INSERT INTO dbo.NhapSach (IDNguoiDung,NhaCungCap,TongTien,GhiChu)
OUTPUT INSERTED.IDPhieuNhap
VALUES (@AdminId,N'Webebook - bổ sung kho mẫu',0,@Marker);
'@
    [void]$command.Parameters.AddWithValue('@Marker', $marker)
    $receiptId = [int]$command.ExecuteScalar()
    $command.Parameters.Clear()
    $command.CommandText = 'INSERT INTO dbo.ChiTietNhapSach (IDPhieuNhap,IDSach,SoLuong,DonGiaNhap) SELECT @Receipt,IDSach,50,0 FROM dbo.Sach'
    [void]$command.Parameters.AddWithValue('@Receipt', $receiptId)
    [void]$command.ExecuteNonQuery()
    foreach ($item in $illustrations) {
        $command.Parameters.Clear()
        $command.CommandText = @'
INSERT INTO dbo.NoiDungSach (IDSach,SoChuong,TenChuong,LoaiNoiDung,DuongDan,NoiDungText,NgayTao)
SELECT @Book,ISNULL(MAX(SoChuong),0)+1,N'Phụ lục tranh minh họa','Image',@Paths,NULL,GETDATE()
FROM dbo.NoiDungSach WHERE IDSach=@Book;
'@
        [void]$command.Parameters.AddWithValue('@Book', $item.BookId)
        [void]$command.Parameters.AddWithValue('@Paths', $item.Paths)
        [void]$command.ExecuteNonQuery()
    }
    $command.Parameters.Clear()
    $command.CommandText = 'SELECT IDSach,SoLuongTon FROM dbo.Sach ORDER BY IDSach'
    $after = New-Object Data.DataTable
    $after.Load($command.ExecuteReader())
    foreach ($row in $before.Rows) {
        $newRow = @($after.Select("IDSach = $($row.IDSach)"))
        if ($newRow.Count -ne 1 -or [int]$newRow[0].SoLuongTon -ne ([int]$row.SoLuongTon + 50)) { throw "Stock verification failed: $($row.IDSach)" }
    }
    $tx.Commit(); $tx = $null
    $report = [pscustomobject]@{ReceiptId=$receiptId; BooksRestocked=$before.Rows.Count; AddedPerBook=50; ImagesAdded=6; IllustratedBooks=$illustrations}
    $report | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $root 'output\library-restock-illustrations-result.json') -Encoding UTF8
    $report | ConvertTo-Json -Depth 5 | Write-Output
} finally {
    if ($tx) { $tx.Rollback() }
    $connection.Dispose()
}
