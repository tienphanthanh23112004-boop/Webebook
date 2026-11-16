param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$workspacePath = Split-Path $PSScriptRoot -Parent
$appPath = Join-Path $workspacePath 'Webebook\Webebook'
$manifest = Get-Content (Join-Path $workspacePath 'data\library-samples.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$config = [xml](Get-Content (Join-Path $appPath 'Web.config'))
$connectionString = ($config.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString
$connection = New-Object Data.SqlClient.SqlConnection($connectionString)
$transaction = $null
$report = New-Object 'Collections.Generic.List[object]'
try {
    # Validate the complete input before writing any database record.
    $slugs = @{}
    foreach ($book in $manifest.books) {
        if (!$book.title -or $book.slug -notmatch '^[a-z0-9-]+$' -or $slugs.ContainsKey($book.slug) -or $book.chapters.Count -ne 2 -or $book.price -lt 0) { throw 'Invalid or duplicate book in sample manifest.' }
        $slugs[$book.slug] = $true
        if (!(Test-Path (Join-Path $appPath ('Images\Library\' + $book.slug + '.svg')))) { throw ('Generate cover first: ' + $book.slug) }
        foreach ($chapter in $book.chapters) { if (!$chapter.title -or $chapter.text.Length -lt 250) { throw ('Chapter too short: ' + $book.slug) } }
    }
    $connection.Open()
    $transaction = $connection.BeginTransaction([Data.IsolationLevel]::Serializable)
    foreach ($book in $manifest.books) {
        $cover = '~/Images/Library/' + $book.slug + '.svg'
        $command = $connection.CreateCommand(); $command.Transaction = $transaction
        $command.CommandText = 'SELECT IDSach FROM Sach WITH (UPDLOCK,HOLDLOCK) WHERE DuongDanBiaSach=@Cover'
        [void]$command.Parameters.AddWithValue('@Cover',$cover)
        $existing = $command.ExecuteScalar()
        if ($null -ne $existing -and $existing -ne [DBNull]::Value) {
            $report.Add([pscustomobject]@{Slug=$book.slug; Id=[int]$existing; Action='SkippedExisting'})
            continue
        }
        if (!$Apply) { $report.Add([pscustomobject]@{Slug=$book.slug; Id=$null; Action='WouldInsert'}); continue }
        $command.Parameters.Clear()
        $command.CommandText = @'
INSERT INTO Sach (TenSach,TacGia,GiaSach,MoTa,TrangThaiNoiDung,DuongDanBiaSach,LoaiSach,TheLoaiChuoi,NhaXuatBan,NhomDich,SoLuongTon)
OUTPUT INSERTED.IDSach
VALUES (@Title,@Author,@Price,@Description,@Status,@Cover,@Type,@Genre,NULL,NULL,0)
'@
        $description = $book.description + "`n`n" + $manifest.collection + '. ' + $manifest.note
        $values = @{Title=$book.title; Author=$manifest.author; Price=[decimal]$book.price; Description=$description; Status=$manifest.status; Cover=$cover; Type=$manifest.type; Genre=$book.genre}
        foreach ($pair in $values.GetEnumerator()) { [void]$command.Parameters.AddWithValue(('@'+$pair.Key),$pair.Value) }
        $bookId = [int]$command.ExecuteScalar()
        $chapterNumber = 0
        foreach ($chapter in $book.chapters) {
            $chapterNumber++
            $command.Parameters.Clear()
            $command.CommandText = @'
INSERT INTO NoiDungSach (IDSach,SoChuong,TenChuong,LoaiNoiDung,DuongDan,NoiDungText,NgayTao)
VALUES (@BookId,@Number,@Title,'Text',NULL,@Text,GETDATE())
'@
            [void]$command.Parameters.AddWithValue('@BookId',$bookId)
            [void]$command.Parameters.AddWithValue('@Number',$chapterNumber)
            [void]$command.Parameters.AddWithValue('@Title',$chapter.title)
            [void]$command.Parameters.AddWithValue('@Text',$chapter.text)
            [void]$command.ExecuteNonQuery()
        }
        $report.Add([pscustomobject]@{Slug=$book.slug; Id=$bookId; Action='Inserted'})
    }
    if ($Apply) { $transaction.Commit() } else { $transaction.Rollback() }
    $transaction = $null
    $report | Format-Table -AutoSize
    if ($Apply) { $report | ConvertTo-Json | Set-Content (Join-Path $workspacePath 'data\library-seed-result.json') -Encoding UTF8 }
    else { Write-Host 'Preview only. Use -Apply to add the sample collection.' }
} finally {
    if ($transaction) { $transaction.Rollback() }
    $connection.Dispose()
}
