param([int]$Port=5196,[switch]$Visual,[switch]$LocalDb)
$ErrorActionPreference='Stop'
# Reuse the HTTP/login and disposable database helpers, never the live database contents.
$helperText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'reading-security.ps1'))
$helperText=$helperText.Substring($helperText.IndexOf("`n")+1)
$helperText=$helperText.Substring(0,$helperText.IndexOf("`ntry {"))
$bulkTestScriptRoot=$PSScriptRoot
Invoke-Expression ($helperText.Replace('$PSScriptRoot','$bulkTestScriptRoot'))
if($LocalDb){
    $masterBuilder=New-Object Data.SqlClient.SqlConnectionStringBuilder('Server=(LocalDB)\MSSQLLocalDB;Integrated Security=true;Initial Catalog=master;TrustServerCertificate=true')
    $testBuilder=New-Object Data.SqlClient.SqlConnectionStringBuilder($masterBuilder.ConnectionString);$testBuilder['Initial Catalog']=$testDatabase
}
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$token=$null
function Api($action,$cookies,$body=$null,$id=$null,[int]$book=201,[string]$csrf=$token){
    $url='http://localhost:'+$Port+'/Handlers/BulkImport.ashx?action='+$action+'&book='+$book
    if($id){$url+='&id='+$id}
    $req=[Net.HttpWebRequest]::Create($url);$req.CookieContainer=$cookies;$req.AllowAutoRedirect=$false;$req.Timeout=120000
    if($null -ne $body){$req.Method='POST';$req.ContentType='application/json';$req.Headers['X-Import-Token']=$csrf;$bytes=[Text.Encoding]::UTF8.GetBytes(($body|ConvertTo-Json -Depth 10 -Compress));$req.ContentLength=$bytes.Length;$s=$req.GetRequestStream();$s.Write($bytes,0,$bytes.Length);$s.Dispose()}
    try{$response=$req.GetResponse()}catch [Net.WebException]{if(!$_.Exception.Response){throw};$response=$_.Exception.Response}
    try{$reader=New-Object IO.StreamReader($response.GetResponseStream());$text=$reader.ReadToEnd();$reader.Dispose();$value=$null;try{$value=$text|ConvertFrom-Json}catch{};return [pscustomobject]@{Status=[int]$response.StatusCode;Data=$value;Text=$text}}finally{$response.Dispose()}
}
function Upload($file,[int]$book=201,$cookies=$admin){
    $handler=New-Object Net.Http.HttpClientHandler;$handler.CookieContainer=$cookies;$handler.AllowAutoRedirect=$false;$handler.UseProxy=$false;$client=New-Object Net.Http.HttpClient($handler);$client.Timeout=[TimeSpan]::FromMinutes(2)
    try{$content=New-Object Net.Http.MultipartFormDataContent;$part=New-Object Net.Http.ByteArrayContent(,[IO.File]::ReadAllBytes($file));$content.Add($part,'file',[IO.Path]::GetFileName($file));$client.DefaultRequestHeaders.Add('X-Import-Token',$token);$r=$client.PostAsync(('http://localhost:'+$Port+'/Handlers/BulkImport.ashx?action=upload&book='+$book),$content).Result;$text=$r.Content.ReadAsStringAsync().Result;return [pscustomobject]@{Status=[int]$r.StatusCode;Data=($text|ConvertFrom-Json);Text=$text}}finally{$client.Dispose();$handler.Dispose()}
}
function WaitJob($id,[string]$state='Review'){
    for($i=0;$i -lt 120;$i++){$r=Api 'status' $admin $null $id;if($r.Status -ne 200){throw $r.Text};if($r.Data.State -eq $state){return $r.Data};if($r.Data.State -eq 'Failed'){throw ('Job failed: '+$r.Data.Error)};Start-Sleep -Milliseconds 250};throw 'Import did not reach expected state.'
}
function Publish($job,[int]$number=0,[string]$title=$null,[string]$action='skip'){
    $chapters=@($job.Chapters|ForEach-Object {[pscustomobject]@{Key=$_.Key;Number=$(if($number){$number}else{$_.Number});Title=$(if($title){$title}else{$_.Title});Selected=$true;Action=$action}})
    $reply=Api 'commit' $admin @{revision=$job.Revision;chapters=$chapters} $job.Id
    if($reply.Status -ne 200){throw $reply.Text};WaitJob $job.Id 'Completed'
}
function Zip([string]$name,[hashtable]$entries){
    $file=Join-Path $testRoot $name;$archive=[IO.Compression.ZipFile]::Open($file,[IO.Compression.ZipArchiveMode]::Create)
    try{foreach($key in $entries.Keys){$entry=$archive.CreateEntry($key);$stream=$entry.Open();try{$bytes=if($entries[$key] -is [byte[]]){$entries[$key]}else{[Text.Encoding]::UTF8.GetBytes([string]$entries[$key])};$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}}}finally{$archive.Dispose()};return $file
}
try{
    New-Item -ItemType Directory -Path $testApp -Force|Out-Null
    foreach($directory in @('bin','WebForm','Content','Images','Scripts','Handlers','Controls')){Copy-Item -LiteralPath (Join-Path $appPath $directory) -Destination $testApp -Recurse}
    Copy-Item -LiteralPath (Join-Path $appPath 'Global.asax') -Destination $testApp
    New-Item -ItemType Directory -Path (Join-Path $testApp 'BookContent') -Force|Out-Null
    [void](Query $masterBuilder.ConnectionString "CREATE DATABASE [$testDatabase]");$databaseCreated=$true
    if($LocalDb){
        $schema=[IO.File]::ReadAllText((Join-Path $workspacePath 'data/schema.sql'))
        foreach($batch in [regex]::Split($schema,'(?m)^\s*GO\s*\r?$')){if(!$batch.Trim() -or $batch -match 'CREATE DATABASE' -or $batch -match '(?m)^USE '){continue};[void](Query $testBuilder.ConnectionString $batch)}
    }else{
        $metadata=Query $originalConnection 'SELECT DB_NAME() DbName; SELECT name FROM sys.tables WHERE is_ms_shipped=0'
        $db=([string]$metadata.Tables[0].Rows[0].DbName).Replace(']',']]')
        foreach($table in $metadata.Tables[1].Rows){$name=([string]$table.name).Replace(']',']]');[void](Query $testBuilder.ConnectionString "SELECT TOP(0) * INTO dbo.[$name] FROM [$db].dbo.[$name]")}
    }
    [void](Query $testBuilder.ConnectionString @'
SET IDENTITY_INSERT NguoiDung ON;
INSERT NguoiDung(IDNguoiDung,Username,Email,MatKhau,Ten,VaiTro,TrangThai) VALUES
(101,'fixture_buyer','buyer@example.test','TestOnly_5w!2026','Buyer',1,'Active'),
(104,'fixture_admin','admin@example.test','TestOnly_5w!2026','Admin',0,'Active'),
(105,'fixture_admin2','admin2@example.test','TestOnly_5w!2026','Admin 2',0,'Active');
SET IDENTITY_INSERT NguoiDung OFF;
SET IDENTITY_INSERT Sach ON;
INSERT Sach(IDSach,TenSach,GiaSach,LoaiSach,SoLuongTon) VALUES (201,N'Bản thảo tác giả',10000,N'Truyện Chữ',100),(202,N'Truyện tranh',20000,N'Truyện Tranh',100);
SET IDENTITY_INSERT Sach OFF;
CREATE UNIQUE INDEX IX_ImportChapter ON NoiDungSach(IDSach,SoChuong);
'@)
    ($config.configuration.connectionStrings.add|Where-Object name -eq 'datawebebookConnectionString').connectionString=$testBuilder.ConnectionString
    $mail=$config.SelectSingleNode('/configuration/system.net');if($mail){[void]$mail.ParentNode.RemoveChild($mail)}
    foreach($key in @($config.configuration.appSettings.add|Where-Object {$_.key -eq 'AI.ApiKey'})){$key.value=''}
    $config.Save((Join-Path $testApp 'Web.config'))
    $serverProcess=Start-Process 'C:/Program Files/IIS Express/iisexpress.exe' -ArgumentList ('/path:"'+$testApp+'"'),('/port:'+$Port),'/systray:false' -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $testRoot 'iis.log') -RedirectStandardError (Join-Path $testRoot 'iis-error.log')
    $anonymous=New-Object Net.CookieContainer
    for($i=0;$i -lt 20;$i++){try{$r=Request '/Content/Styles/commerce.css' $anonymous;break}catch{Start-Sleep -Milliseconds 500}}
    $admin=Login 'fixture_admin';$user=Login 'fixture_buyer';$other=Login 'fixture_admin2'
    $page=Request '/WebForm/Admin/NhapTruyen.aspx?sachId=201' $admin
    Assert ($page.Status -eq 200 -and $page.Text.Contains('data-token=')) 'Bulk import page compiles for admin'
    $token=[regex]::Match($page.Text,'data-token="([^"]+)"').Groups[1].Value
    foreach($route in @('/WebForm/Admin/ThemChuongMoi.aspx?sachId=201','/WebForm/Admin/ThemChuongMoi.aspx?sachId=202','/WebForm/Admin/SuaNoiDungSach.aspx?id=201')){
        $legacy=Request $route $admin
        Assert ($legacy.Status -eq 200 -and $legacy.Text.Contains('NhapTruyen.aspx?sachId=') -and !$legacy.Text.Contains('txtAiComicOcr')) ('Existing chapter screen links to bulk workflow: '+$route)
    }
    $r=Api 'book' $user;Assert ($r.Status -eq 403) 'Customer cannot access bulk import API'
    $r=Api 'commit' $admin @{} ('a'*32) 201 'bad-token';Assert ($r.Status -eq 403) 'CSRF is checked before import writes'
    $textFile=Join-Path $testRoot 'novel.txt';[IO.File]::WriteAllText($textFile,"Chương 7 - Gặp gỡ`nNội dung gốc thứ nhất.`n`nChương 9 - Trở về`nGiữ nguyên dấu và câu chữ.",(New-Object Text.UTF8Encoding($false)))
    $uploaded=Upload $textFile;Assert ($uploaded.Status -eq 200) 'TXT upload starts background analysis without an AI key'
    $job=WaitJob $uploaded.Data.Id
    Assert ($job.Chapters.Count -eq 2 -and $job.Chapters[0].Number -eq 7 -and $job.Chapters[1].Number -eq 9) 'Source chapter numbers including gaps are preserved'
    $r=Api 'status' $other $null $job.Id;Assert ($r.Status -eq 403) 'Another administrator cannot inspect private source uploads'
    $r=Request ('/App_Data/Imports/'+$job.Id+'/source.txt') $anonymous;Assert ($r.Status -eq 404) 'Uploaded manuscripts are never publicly downloadable'
    $empty=(Query $testBuilder.ConnectionString 'SELECT COUNT(*) Total FROM NoiDungSach').Tables[0].Rows[0].Total
    Assert ($empty -eq 0) 'Analysis and preview do not publish chapters'
    $completed=Publish $job
    $text=(Query $testBuilder.ConnectionString 'SELECT NoiDungText FROM NoiDungSach WHERE IDSach=201 AND SoChuong=7').Tables[0].Rows[0].NoiDungText
    Assert ($text -eq 'Nội dung gốc thứ nhất.') 'Publishing preserves author text without rewriting'
    $job=WaitJob (Upload $textFile).Data.Id;$completed=Publish $job
    Assert (@($completed.Chapters|Where-Object State -eq 'Unchanged').Count -eq 2) 'Reimporting identical chapters is idempotent'
    $entries=@{};for($i=1;$i -le 120;$i++){$entries[('Chuong_'+$i+'.txt')]='Chương nguồn '+$i}
    $zipFile=Zip '120-chapters.zip' $entries;$job=WaitJob (Upload $zipFile).Data.Id
    Assert ($job.Chapters.Count -eq 120 -and $job.Chapters[9].Number -eq 10 -and $job.Chapters[99].Number -eq 100) '120 chapter files use numeric ordering, not alphabetical ordering'
    $completed=Publish $job
    Assert (@($completed.Chapters|Where-Object State -eq 'Skipped').Count -eq 2) 'Existing differing chapters are skipped by default'
    $docx=Zip 'author.docx' @{'word/document.xml'='<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:r><w:t>Chương 150 - Một ngày mới</w:t></w:r></w:p><w:p><w:r><w:t>Nội dung DOCX giữ nguyên.</w:t></w:r></w:p></w:body></w:document>'}
    $job=WaitJob (Upload $docx).Data.Id;Assert ($job.Chapters.Count -eq 1 -and $job.Chapters[0].Number -eq 150) 'DOCX paragraphs are extracted without AI'
    [void](Publish $job)
    $epub=Zip 'author.epub' @{'META-INF/container.xml'='<container><rootfiles><rootfile full-path="OPS/book.opf" /></rootfiles></container>'; 'OPS/book.opf'='<package><manifest><item id="b" href="b.xhtml"/><item id="a" href="a.xhtml"/></manifest><spine><itemref idref="a"/><itemref idref="b"/></spine></package>'; 'OPS/a.xhtml'='<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>Chương 160 - Đầu tiên</h1><p>Văn bản A.</p></body></html>'; 'OPS/b.xhtml'='<html xmlns="http://www.w3.org/1999/xhtml"><body><h1>Chương 161 - Tiếp theo</h1><p>Văn bản B.</p></body></html>'}
    $job=WaitJob (Upload $epub).Data.Id;Assert ($job.Chapters.Count -eq 2 -and $job.Chapters[0].Number -eq 160) 'EPUB follows spine reading order'
    [void](Publish $job)
    $bitmap=New-Object Drawing.Bitmap(90,70);$graphics=[Drawing.Graphics]::FromImage($bitmap);$graphics.Clear([Drawing.Color]::CornflowerBlue);$ms=New-Object IO.MemoryStream;$bitmap.Save($ms,[Drawing.Imaging.ImageFormat]::Png);$image=$ms.ToArray();$ms.Dispose();$graphics.Dispose();$bitmap.Dispose()
    $comic=Zip 'comic.zip' @{'Book/Chapter_1/10.png'=$image;'Book/Chapter_1/2.png'=$image;'Book/Chapter_2/1.png'=$image}
    $job=WaitJob (Upload $comic 202).Data.Id
    Assert ($job.Comic -and $job.Chapters.Count -eq 2 -and $job.Chapters[0].Pages -eq 2) 'Comic ZIP groups pages into chapters without OCR'
    $completed=Publish $job
    $paths=(Query $testBuilder.ConnectionString 'SELECT DuongDan FROM NoiDungSach WHERE IDSach=202 AND SoChuong=1').Tables[0].Rows[0].DuongDan
    Assert ($paths.Split(',').Count -eq 2 -and $paths.Contains('/Import_')) 'Published comic uses private immutable content versions'
    $job=WaitJob (Upload $comic 202).Data.Id;$completed=Publish $job
    Assert (@($completed.Chapters|Where-Object State -eq 'Unchanged').Count -eq 2) 'Comic duplicate import compares actual page content'
    $mixed=Zip 'mixed.zip' @{'Chapter_3/1.png'=[byte[]](1,2,3,4);'Chapter_4/1.png'=$image}
    $job=WaitJob (Upload $mixed 202).Data.Id
    Assert ($job.Chapters.Count -eq 2 -and $job.Chapters[0].State -eq 'Invalid' -and !$job.Chapters[0].Selected) 'A corrupt image excludes its chapter without losing valid chapters'
    $edits=@($job.Chapters|ForEach-Object {@{Key=$_.Key;Number=$_.Number;Title=$_.Title;Selected=$_.Selected;Action='skip'}})
    $r=Api 'commit' $admin @{revision=$job.Revision;chapters=$edits} $job.Id
    $done=WaitJob $job.Id 'Completed';Assert ($done.Chapters[1].State -eq 'Imported') 'Valid chapters can publish while the broken source chapter stays unpublished'
    $changed=Zip 'changed-comic.zip' @{'Chapter_1/1.png'=$image}
    $job=WaitJob (Upload $changed 202).Data.Id
    $manifestPath=Join-Path $testApp ('App_Data/Imports/'+$job.Id+'/job.json');$manifest=Get-Content $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json
    $staged=Join-Path (Split-Path $manifestPath) $manifest.Chapters[0].Pages[0];$savedImage=[IO.File]::ReadAllBytes($staged);Remove-Item -LiteralPath $staged
    $edits=@(@{Key=$job.Chapters[0].Key;Number=1;Title='Updated chapter';Selected=$true;Action='replace'})
    $r=Api 'commit' $admin @{revision=$job.Revision;chapters=$edits} $job.Id
    $failed=WaitJob $job.Id 'CompletedWithErrors'
    $afterFailure=(Query $testBuilder.ConnectionString 'SELECT DuongDan FROM NoiDungSach WHERE IDSach=202 AND SoChuong=1').Tables[0].Rows[0].DuongDan
    Assert ($failed.Chapters[0].State -eq 'Error' -and $afterFailure -eq $paths -and (Test-Path (Join-Path $testApp $paths.Split(',')[0].TrimStart('/')))) 'Failed replacement preserves the original published files and database paths'
    [IO.File]::WriteAllBytes($staged,$savedImage);$done=Publish $failed 1 'Updated chapter' 'replace'
    Assert ($done.Chapters[0].State -eq 'Imported') 'Retry publishes only the failed replacement after the source becomes available'
    $bad=Zip 'traversal.zip' @{'../escape.png'=$image};$r=Upload $bad 202
    for($i=0;$i -lt 50;$i++){$badState=(Api 'status' $admin $null $r.Data.Id).Data;if($badState.State -eq 'Failed'){break};Start-Sleep -Milliseconds 200}
    Assert ($badState.State -eq 'Failed' -and !(Test-Path (Join-Path $testApp 'escape.png'))) 'Archive path traversal is rejected'
    $plain=Join-Path $testRoot 'plain.txt';[IO.File]::WriteAllText($plain,('Một đoạn dài chưa có tiêu đề. '*400),(New-Object Text.UTF8Encoding($false)))
    $job=WaitJob (Upload $plain).Data.Id
    Assert ($job.Chapters.Count -eq 1 -and $job.Chapters[0].Number -eq 0 -and $job.Warnings.Count -gt 0) 'Long text is not silently split into invented chapters'
    $r=Api 'commit' $admin @{revision=$job.Revision;chapters=@(@{Key=$job.Chapters[0].Key;Number=0;Title='Test';Selected=$true;Action='skip'})} $job.Id
    Assert ($r.Status -eq 409) 'Unresolved chapter numbers block publication'
    $completed=Publish $job 200 'Bản thảo hoàn chỉnh';Assert ($completed.Chapters[0].State -eq 'Imported') 'Admin can correct chapter metadata before publishing'
    $job=WaitJob (Upload $textFile).Data.Id
    $manifestPath=Join-Path $testApp ('App_Data/Imports/'+$job.Id+'/job.json');$manifest=Get-Content $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json;$manifest.State='Analyzing';$manifest|ConvertTo-Json -Depth 10|Set-Content $manifestPath -Encoding UTF8
    $job=WaitJob $job.Id;Assert ($job.State -eq 'Review') 'Persisted unfinished analysis resumes when revisited'
    [void](Query $testBuilder.ConnectionString "UPDATE NguoiDung SET TrangThai='Locked' WHERE IDNguoiDung=104")
    $r=Api 'status' $admin $null $job.Id;Assert ($r.Status -eq 403) 'Locked admin loses access even with an existing session'
    [void](Query $testBuilder.ConnectionString "UPDATE NguoiDung SET TrangThai='Active' WHERE IDNguoiDung=104")
    if($Visual){& node (Join-Path $workspacePath 'scripts/verify-bulk-import-ui.cjs') "http://localhost:$Port" (Join-Path $testRoot 'visual');Assert ($LASTEXITCODE -eq 0) 'Bulk import desktop and mobile interactions pass'}
    Write-Host ('All '+$results.Count+' bulk import checks passed.')
}finally{
    if($serverProcess -and !$serverProcess.HasExited){Stop-Process -Id $serverProcess.Id -ErrorAction SilentlyContinue}
    if($databaseCreated){[void](Query $masterBuilder.ConnectionString "ALTER DATABASE [$testDatabase] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$testDatabase]")}
    $results|ConvertTo-Json|Set-Content (Join-Path $PSScriptRoot 'bulk-import-results.json') -Encoding UTF8
    Write-Host ('Isolated test artifacts: '+$testRoot)
}
