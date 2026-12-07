param([int]$Port = 5193, [switch]$Visual)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web, System.Drawing, System.Net.Http
$workspacePath = Split-Path $PSScriptRoot -Parent
$appPath = Join-Path $workspacePath 'Webebook\Webebook'
$runId = [Guid]::NewGuid().ToString('N')
$testDatabase = 'WebebookSecurity_' + $runId
$testRoot = Join-Path $workspacePath ('.security-tests\' + $runId)
$testApp = Join-Path $testRoot 'site'
$results = New-Object 'System.Collections.Generic.List[object]'
$serverProcess = $null
$databaseCreated = $false
$config = [xml](Get-Content (Join-Path $appPath 'Web.config'))
$originalConnection = ($config.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString
$masterBuilder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder($originalConnection)
[void]$masterBuilder.Remove('AttachDBFilename')
$masterBuilder['Initial Catalog'] = 'master'
$testBuilder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder($masterBuilder.ConnectionString)
$testBuilder['Initial Catalog'] = $testDatabase

function Query([string]$connectionString, [string]$sql) {
    $connection = New-Object System.Data.SqlClient.SqlConnection($connectionString)
    try {
        $connection.Open()
        $command = $connection.CreateCommand()
        $command.CommandTimeout = 45
        $command.CommandText = $sql
        $adapter = New-Object System.Data.SqlClient.SqlDataAdapter($command)
        $data = New-Object System.Data.DataSet
        [void]$adapter.Fill($data)
        return ,$data
    } finally { $connection.Dispose() }
}
function Assert([bool]$condition, [string]$name) {
    $results.Add([pscustomobject]@{Test=$name; Passed=$condition})
    if (!$condition) { throw "FAILED: $name" }
    Write-Host "PASS: $name"
}
function Request([string]$path, $cookies, [string]$method='GET', [string]$body='', [bool]$range=$false) {
    $request = [System.Net.HttpWebRequest]::Create(('http://localhost:' + $Port + $path))
    $request.Proxy = $null
    $request.AllowAutoRedirect = $false
    $request.CookieContainer = $cookies
    $request.Method = $method
    $request.Timeout = 30000
    if ($range) { $request.AddRange(0,10) }
    if ($method -eq 'POST') {
        $bytes = [Text.Encoding]::UTF8.GetBytes($body)
        $request.ContentType = 'application/x-www-form-urlencoded'
        $request.ContentLength = $bytes.Length
        $stream = $request.GetRequestStream()
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Dispose()
    }
    $response = $null
    try { $response = $request.GetResponse() }
    catch [System.Net.WebException] {
        if ($null -eq $_.Exception.Response) { throw }
        $response = $_.Exception.Response
    }
    try {
        $memory = New-Object IO.MemoryStream
        $stream = $response.GetResponseStream()
        $stream.CopyTo($memory)
        $data = $memory.ToArray()
        $memory.Dispose()
        $stream.Dispose()
        return [pscustomobject]@{Status=[int]$response.StatusCode; Headers=$response.Headers; Bytes=$data; Text=[Text.Encoding]::UTF8.GetString($data); Type=$response.ContentType}
    } finally { $response.Dispose() }
}
function FormValues([string]$html) {
    $form = @{}
    foreach ($inputTag in [regex]::Matches($html,'<input\b[^>]*>')) {
        $nameMatch = [regex]::Match($inputTag.Value,'\bname="([^"]*)"')
        if (!$nameMatch.Success) { continue }
        if ($inputTag.Value -notmatch 'type="hidden"') { continue }
        $valueMatch = [regex]::Match($inputTag.Value,'\bvalue="([^"]*)"')
        $form[[Web.HttpUtility]::HtmlDecode($nameMatch.Groups[1].Value)] = [Web.HttpUtility]::HtmlDecode($valueMatch.Groups[1].Value)
    }
    return $form
}
function EncodeForm($form) {
    return (($form.GetEnumerator() | ForEach-Object { [Web.HttpUtility]::UrlEncode($_.Key) + '=' + [Web.HttpUtility]::UrlEncode([string]$_.Value) }) -join '&')
}
function Login([string]$username) {
    $cookies = New-Object Net.CookieContainer
    $login = Request '/WebForm/VangLai/dangnhap.aspx' $cookies
    if ($login.Status -ne 200) { throw 'Login page did not compile/render.' }
    $form = FormValues $login.Text
    foreach ($field in @('txtLoginUsername','txtLoginPassword','btnLogin')) {
        $name = [regex]::Match($login.Text, ('name="([^"]*' + $field + ')"')).Groups[1].Value
        if (!$name) { throw "Login control missing: $field" }
        $form[$name] = switch ($field) { 'txtLoginUsername' {$username} 'txtLoginPassword' {'TestOnly_5w!2026'} default {'Login'} }
    }
    $result = Request '/WebForm/VangLai/dangnhap.aspx' $cookies 'POST' (EncodeForm $form)
    if ($result.Status -ne 302) { throw "Test login failed for fixture account $username (HTTP $($result.Status))." }
    return $cookies
}
function CheckoutForm($page, [string]$recipient='Fixture Recipient', [string]$phone='0901234567', [string]$address='123 Nguyen Trai, Quan 1, TP.HCM', [string]$note='Giao gio hanh chinh') {
    $form=FormValues $page.Text
    $nameField=[regex]::Match($page.Text,'name="([^"]*txtTenNguoiNhan)"').Groups[1].Value
    $phoneField=[regex]::Match($page.Text,'name="([^"]*txtSoDienThoaiNhan)"').Groups[1].Value
    $addrField=[regex]::Match($page.Text,'name="([^"]*txtDiaChiGiaoHang)"').Groups[1].Value
    $noteField=[regex]::Match($page.Text,'name="([^"]*txtGhiChuGiaoHang)"').Groups[1].Value
    $paymentName=[regex]::Match($page.Text,'name="([^"]*rblPaymentMethod)"').Groups[1].Value
    $buttonName=[regex]::Match($page.Text,'name="([^"]*btnXacNhan)"').Groups[1].Value
    if (!$paymentName -or !$buttonName -or !$nameField -or !$phoneField -or !$addrField) { throw 'Checkout controls did not render.' }
    $form[$nameField]=$recipient
    $form[$phoneField]=$phone
    $form[$addrField]=$address
    if ($noteField) { $form[$noteField]=$note }
    $form[$paymentName]='Bank'; $form[$buttonName]='Confirm'
    return EncodeForm $form
}
function SetOrderStatus($adminCookies, [int]$orderId, [string]$status) {
    $url='/WebForm/Admin/QuanLyDonHang.aspx'
    $page=Request $url $adminCookies
    $row=([regex]::Matches($page.Text,'<tr\b[\s\S]*?</tr>') | Where-Object { $_.Value -match ('>\s*'+$orderId+'\s*</td>') } | Select-Object -First 1).Value
    $row=[Web.HttpUtility]::HtmlDecode($row)
    $target=[regex]::Match($row,"__doPostBack\('([^']*lnkEditStatus)'").Groups[1].Value
    if (!$target) { throw "Order edit control missing for fixture order $orderId" }
    $form=FormValues $page.Text; $form['__EVENTTARGET']=$target; $form['__EVENTARGUMENT']=''
    $edit=Request $url $adminCookies 'POST' (EncodeForm $form)
    $dropdown=[regex]::Match($edit.Text,'name="([^"]*ddlTrangThai)"').Groups[1].Value
    $target=[regex]::Match([Web.HttpUtility]::HtmlDecode($edit.Text),"__doPostBack\('([^']*lnkUpdateStatus)'").Groups[1].Value
    if (!$dropdown -or !$target) { throw 'Order update controls did not render.' }
    $form=FormValues $edit.Text; $form[$dropdown]=$status; $form['__EVENTTARGET']=$target; $form['__EVENTARGUMENT']=''
    return Request $url $adminCookies 'POST' (EncodeForm $form)
}
function SelectCart($cookies) {
    $page=Request '/WebForm/User/giohang_user.aspx' $cookies
    $form=FormValues $page.Text
    foreach($field in [regex]::Matches($page.Text,'name="([^"]*chkSelect)"')) { $form[$field.Groups[1].Value]='on' }
    $button=[regex]::Match($page.Text,'name="([^"]*btnThanhToan)"').Groups[1].Value
    if(!$button) { throw 'Cart checkout button missing.' }
    $form[$button]='Checkout'
    return Request '/WebForm/User/giohang_user.aspx' $cookies 'POST' (EncodeForm $form)
}

try {
    New-Item -ItemType Directory -Path $testApp -Force | Out-Null
    # Copy code/assets only; never copy or mutate the user's MDF, content, or accounts.
    foreach ($directory in @('bin','WebForm','Content','Images','Scripts','Handlers','Controls')) {
        Copy-Item -LiteralPath (Join-Path $appPath $directory) -Destination $testApp -Recurse
    }
    Copy-Item -LiteralPath (Join-Path $appPath 'Global.asax') -Destination $testApp
    New-Item -ItemType Directory -Path (Join-Path $testApp 'BookContent') -Force | Out-Null
    $sourceMetadata = Query $originalConnection 'SELECT DB_NAME() AS DbName; SELECT name FROM sys.tables WHERE is_ms_shipped=0'
    $sourceDb = ([string]$sourceMetadata.Tables[0].Rows[0].DbName).Replace(']',']]')
    [void](Query $masterBuilder.ConnectionString ("CREATE DATABASE [$testDatabase]"))
    $databaseCreated = $true
    foreach ($table in $sourceMetadata.Tables[1].Rows) {
        $name = ([string]$table.name).Replace(']',']]')
        [void](Query $testBuilder.ConnectionString ("SELECT TOP (0) * INTO dbo.[$name] FROM [$sourceDb].dbo.[$name]"))
    }
    ($config.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString = $testBuilder.ConnectionString
    # No mail or external service credentials in the isolated test application.
    $mail = $config.SelectSingleNode('/configuration/system.net')
    if ($mail) { [void]$mail.ParentNode.RemoveChild($mail) }
    $config.Save((Join-Path $testApp 'Web.config'))
    [void](Query $testBuilder.ConnectionString @'
SET IDENTITY_INSERT NguoiDung ON;
INSERT INTO NguoiDung (IDNguoiDung,Username,Email,MatKhau,Ten,VaiTro,TrangThai) VALUES
(101,'fixture_buyer','buyer@example.test','TestOnly_5w!2026','Fixture Buyer',1,'Active'),
(102,'fixture_pending','pending@example.test','TestOnly_5w!2026','Fixture Pending',1,'Active'),
(103,'fixture_stranger','stranger@example.test','TestOnly_5w!2026','Fixture Stranger',1,'Active'),
(104,'fixture_admin','admin@example.test','TestOnly_5w!2026','Fixture Admin',0,'Active');
SET IDENTITY_INSERT NguoiDung OFF;
SET IDENTITY_INSERT Sach ON;
INSERT INTO Sach (IDSach,TenSach,TacGia,GiaSach,LoaiSach,SoLuongTon) VALUES
(201,'Fixture Text','Fixture',10000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),0),
(202,'Fixture Image','Fixture',20000,N'Truy'+NCHAR(7879)+N'n Tranh',0),
(203,'Fixture Other','Fixture',30000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),0),
(204,'Fixture PDF','Fixture',40000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),0);
SET IDENTITY_INSERT Sach OFF;
SET IDENTITY_INSERT DonHang ON;
INSERT INTO DonHang (IDDonHang,IDNguoiDung,NgayDat,SoTien,TrangThaiThanhToan,PhuongThucThanhToan) VALUES
(301,101,GETDATE(),10000,'Completed','Bank'),(302,101,GETDATE(),20000,'Completed','Bank'),
(303,102,GETDATE(),10000,'Pending','Bank'),(304,101,GETDATE(),40000,'Completed','Bank');
SET IDENTITY_INSERT DonHang OFF;
INSERT INTO ChiTietDonHang (IDDonHang,IDSach,SoLuong,Gia) VALUES (301,201,1,10000),(302,202,1,20000),(303,201,1,10000),(304,204,1,40000);
SET IDENTITY_INSERT NoiDungSach ON;
INSERT INTO NoiDungSach (IDNoiDung,IDSach,SoChuong,TenChuong,LoaiNoiDung,DuongDan,NoiDungText,NgayTao) VALUES
(401,201,1,'Text','File','/BookContent/fixture.txt',NULL,GETDATE()),
(402,202,1,'Image','Image','/BookContent/fixture.png',NULL,GETDATE()),
(403,203,1,'Other','Text',NULL,'OTHER_BOOK_SECRET',GETDATE()),
(404,204,1,'PDF','PDF','/BookContent/fixture.pdf',NULL,GETDATE()),
(405,202,2,'Unsafe','Image','/BookContent/../Web.config',NULL,GETDATE()),
(406,201,2,'Inline','Text',NULL,'INLINE_CHAPTER_SECRET',GETDATE()),
(407,201,3,'UnsafeText','File','/BookContent/../Web.config',NULL,GETDATE());
SET IDENTITY_INSERT NoiDungSach OFF;
-- A forged shelf entry must neither grant reading rights nor prevent a new purchase.
INSERT INTO TuSach (IDNguoiDung,IDSach,NgayThem,ViTriDoc) VALUES (103,201,GETDATE(),'1'),(101,201,GETDATE(),'1'),(101,202,GETDATE(),'1');
UPDATE Sach SET SoLuongTon=10;
'@)
    # Exercise the actual inventory triggers, not a trigger-free schema clone.
    $stockMigration=Get-Content (Join-Path $workspacePath 'Webebook\Migration_ThanhToan_TonKho.sql') -Raw -Encoding UTF8
    foreach($batch in [regex]::Split($stockMigration,'(?m)^\s*GO\s*\r?$')) {
        if(![string]::IsNullOrWhiteSpace($batch)) { [void](Query $testBuilder.ConnectionString $batch) }
    }
    [void](Query $testBuilder.ConnectionString @'
SET IDENTITY_INSERT Sach ON;
INSERT INTO Sach (IDSach,TenSach,TacGia,GiaSach,LoaiSach,SoLuongTon) VALUES
(205,'Fixture Last Copy','Fixture',5000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),1),
(206,'Fixture Cart A','Fixture',6000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),2),
(207,'Fixture Cart B','Fixture',7000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),2),
(208,'Fixture Empty','Fixture',8000,N'Truy'+NCHAR(7879)+N'n Ch'+NCHAR(7919),0);
SET IDENTITY_INSERT Sach OFF;
'@)
    [IO.File]::WriteAllText((Join-Path $testApp 'BookContent\fixture.txt'),'PAID_CHAPTER_SECRET_7A91')
    [IO.File]::WriteAllText((Join-Path $testApp 'BookContent\fixture.pdf'),'%PDF-1.4 ORIGINAL_PDF_MUST_NOT_LEAK')
    $bitmap = New-Object Drawing.Bitmap(600,400)
    $graphics = [Drawing.Graphics]::FromImage($bitmap)
    $graphics.Clear([Drawing.Color]::White)
    $graphics.FillRectangle([Drawing.Brushes]::CornflowerBlue,20,20,120,120)
    $bitmap.Save((Join-Path $testApp 'BookContent\fixture.png'),[Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose(); $bitmap.Dispose()
    $serverProcess = Start-Process -FilePath 'C:\Program Files\IIS Express\iisexpress.exe' -ArgumentList ('/path:"' + $testApp + '"'),('/port:'+$Port),'/systray:false' -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $testRoot 'iis.log') -RedirectStandardError (Join-Path $testRoot 'iis-error.log')
    $anonymous = New-Object Net.CookieContainer
    $style = $null
    for ($attempt=0; $attempt -lt 15; $attempt++) {
        try { $style=Request '/Content/Styles/commerce.css' $anonymous; break } catch { Start-Sleep -Milliseconds 500 }
    }
    Assert ($null -ne $style -and $style.Status -eq 200 -and $style.Type.StartsWith('text/css')) 'Anonymous CSS is CSS, not a login redirect'
    $reply = Request '/Handlers/ReadContent.ashx?chapterId=402&page=0' $anonymous
    Assert ($reply.Status -eq 401) 'Anonymous content request returns 401'
    $reply = Request '/BookContent/fixture.txt' $anonymous
    Assert ($reply.Status -eq 404 -and !$reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Anonymous original URL is blocked by IIS'
    $buyer=Login 'fixture_buyer'; $pending=Login 'fixture_pending'; $stranger=Login 'fixture_stranger'; $admin=Login 'fixture_admin'
    $reply=Request '/Handlers/UploadHandler.ashx' $stranger 'POST' ''
    Assert ($reply.Status -eq 403) 'A customer cannot upload chapter content through the upload handler'
    $reply=Request '/Handlers/UploadHandler.ashx' $admin 'POST' ''
    Assert ($reply.Status -eq 400) 'Admin upload still reaches file validation'
    $reply=Request '/WebForm/Admin/QuanLyDonHang.aspx' $stranger
    Assert ($reply.Status -eq 403) 'Customers cannot reach order administration'
    $textUrl='/WebForm/User/docsach.aspx?IDSach=201&SoChuong=1'
    $imageUrl='/Handlers/ReadContent.ashx?chapterId=402&page=0'
    $reply=Request $textUrl $stranger
    Assert ($reply.Status -eq 403 -and !$reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Forged TuSach entry does not grant read access'
    $reply=Request $textUrl $pending
    Assert ($reply.Status -eq 403 -and !$reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Pending payment does not grant read access'
    $textPage=Request $textUrl $buyer
    Assert ($textPage.Status -eq 200 -and $textPage.Text.Contains('PAID_CHAPTER_SECRET_7A91')) 'Completed purchase can read TXT content'
    Assert ($textPage.Headers['Cache-Control'] -match 'no-store') 'Paid text response has no-store cache policy'
    Assert ($textPage.Text.Contains('U101-B201')) 'Text has account/book trace watermark'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=201&SoChuong=2' $buyer
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('INLINE_CHAPTER_SECRET')) 'Completed purchase can read database text'
    $notePage=Request '/WebForm/User/docsach.aspx?IDSach=201&SoChuong=2' $buyer
    $form=FormValues $notePage.Text
    $noteName=[regex]::Match($notePage.Text,'name="([^"]*NoteText)"').Groups[1].Value
    $noteButton=[regex]::Match($notePage.Text,'<input[^>]*type="submit"[^>]*name="([^"]*PrivateReadingNotes[^" ]*)"').Groups[1].Value
    Assert ($noteName -and $noteButton) 'Private reading notes form renders'
    $form[$noteName]='PRIVATE_NOTE_FIXTURE';$form[$noteButton]='Save'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=201&SoChuong=2' $buyer 'POST' (EncodeForm $form)
    $note=(Query $testBuilder.ConnectionString 'SELECT NoiDung FROM GhiChuDocSach WHERE IDNguoiDung=101 AND IDSach=201 AND SoChuong=2').Tables[0]
    Assert ($reply.Status -eq 200 -and $note.Rows.Count -eq 1 -and $note.Rows[0].NoiDung -eq 'PRIVATE_NOTE_FIXTURE') 'Reading notes persist for their owner'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=201&SoChuong=2' $pending
    Assert (!$reply.Text.Contains('PRIVATE_NOTE_FIXTURE')) 'Another account cannot see private reading notes'
    foreach($route in @('/WebForm/VangLai/trangchu.aspx','/WebForm/VangLai/chitietsach.aspx?IDSach=201','/WebForm/VangLai/danhsachsach.aspx','/Handlers/BookPreview.ashx?id=201')) {
        $reply=Request $route $anonymous
        Assert ($reply.Status -eq 200) ('Public library feature renders: '+$route)
    }
    $reply=Request '/Handlers/BookPreview.ashx?id=202' $anonymous
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('data:image/png;base64,') -and !$reply.Text.Contains('/BookContent/')) 'Comic sample is a bounded re-encoded preview, without the original path'
    $reply=Request '/WebForm/User/thanhvien.aspx?id=101' $buyer
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('ReviewCount') -eq $false) 'Member profile with counters compiles'
    foreach($mode in @('newest','bestseller')){
        $page=Request '/WebForm/User/danhsachsach_user.aspx' $buyer
        $form=FormValues $page.Text;$form['bookSort']=$mode
        $button=[regex]::Match($page.Text,'name="([^"]*btnApplyFilter)"').Groups[1].Value
        $form[$button]='Filter'
        $reply=Request '/WebForm/User/danhsachsach_user.aspx' $buyer 'POST' (EncodeForm $form)
        Assert ($reply.Status -eq 200 -and !$reply.Text.Contains('Invalid column') -and $reply.Text.Contains(('value="'+$mode+'" selected'))) ('Catalog sorting persists: '+$mode)
    }
    $reply=Request '/WebForm/User/chitietsach_chap.aspx?IDSach=201' $stranger
    Assert ($reply.Status -eq 403) 'Unpurchased chapter list is denied'
    $reply=Request '/WebForm/User/chitietsach_chap.aspx?IDSach=201' $buyer
    Assert ($reply.Status -eq 200) 'Purchased chapter list compiles and renders'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=202&SoChuong=1' $buyer
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('ReadContent.ashx') -and !$reply.Text.Contains('/BookContent/fixture.png')) 'Image reader uses authenticated endpoint, not original URL'
    $image=Request $imageUrl $buyer
    [IO.File]::WriteAllBytes((Join-Path $PSScriptRoot 'protected-page-example.png'),$image.Bytes)
    Assert ($image.Status -eq 200 -and $image.Type -eq 'image/png' -and $image.Bytes[0] -eq 137) 'Purchased image is returned as PNG'
    $original=[IO.File]::ReadAllBytes((Join-Path $testApp 'BookContent\fixture.png'))
    Assert ([Convert]::ToBase64String($image.Bytes) -ne [Convert]::ToBase64String($original)) 'Image is watermarked/re-encoded, original bytes are not sent'
    $imageStream=[IO.MemoryStream]::new($image.Bytes)
    $rendered=[Drawing.Bitmap]::new($imageStream)
    $markedPixel=$false
    :scanMark for($y=20; $y -lt 60; $y+=2) {
        for($x=150; $x -lt 550; $x+=2) {
            # The fixture is pure white here, outside the blue rectangle.
            if($rendered.GetPixel($x,$y).R -lt 250) { $markedPixel=$true; break scanMark }
        }
    }
    $rendered.Dispose(); $imageStream.Dispose()
    Assert $markedPixel 'Watermark visibly changes pixels outside the original illustration'
    Assert ($image.Headers['Cache-Control'] -match 'no-store') 'Image response has no-store cache policy'
    $reply=Request $imageUrl $stranger
    Assert ($reply.Status -eq 403) 'Sharing an image URL does not share purchase rights'
    $reply=Request '/Handlers/ReadContent.ashx?chapterId=403&page=0' $buyer
    Assert ($reply.Status -eq 403 -and !$reply.Text.Contains('OTHER_BOOK_SECRET')) 'Changing chapter ID cannot access another book'
    $reply=Request '/Handlers/ReadContent.ashx?chapterId=402&page=-1' $buyer
    Assert ($reply.Status -eq 400) 'Negative page index is rejected'
    $reply=Request '/Handlers/ReadContent.ashx?chapterId=402&page=99' $buyer
    Assert ($reply.Status -eq 404) 'Out-of-range image index is rejected'
    $reply=Request '/Handlers/ReadContent.ashx?chapterId=405&page=0' $buyer
    Assert ($reply.Status -eq 404 -and !$reply.Text.Contains('connectionString')) 'Stored image path traversal cannot read Web.config'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=201&SoChuong=3' $buyer
    Assert ($reply.Status -eq 200 -and !$reply.Text.Contains('connectionString')) 'Stored TXT path traversal cannot read Web.config'
    foreach($path in @('/BookContent/fixture.png','/bookcontent/fixture.txt','/BookContent/fixture.pdf')) {
        $reply=Request $path $buyer
        Assert ($reply.Status -eq 404) ('Original URL blocked even after purchase: '+$path)
    }
    $reply=Request '/BookContent/fixture.png' $buyer 'HEAD' '' $true
    Assert ($reply.Status -eq 404) 'HEAD/Range cannot bypass original-file protection'
    $reply=Request $imageUrl $stranger 'HEAD'
    Assert ($reply.Status -eq 403 -and $reply.Bytes.Length -eq 0) 'HEAD checks image purchase rights'
    $reply=Request $imageUrl $buyer 'POST' ''
    Assert ($reply.Status -eq 405) 'Unsupported endpoint methods are rejected'
    $reply=Request $imageUrl $admin
    Assert ($reply.Status -eq 200 -and $reply.Type -eq 'image/png') 'Active administrator can preview protected images'
    $reply=Request '/WebForm/Admin/SuaNoiDungSach.aspx?id=202' $admin
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('ReadContent.ashx')) 'Admin chapter list previews use the protected image endpoint'
    $reply=Request '/WebForm/Admin/SuaNoiDungChuong.aspx?id=402' $admin
    [IO.File]::WriteAllText((Join-Path $testRoot 'admin-editor-response.html'),$reply.Text)
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('ReadContent.ashx')) 'Admin chapter editor previews use the protected image endpoint'
    # A former text chapter must become Image when the administrator adds comic pages.
    [void](Query $testBuilder.ConnectionString "SET IDENTITY_INSERT NoiDungSach ON; INSERT INTO NoiDungSach (IDNoiDung,IDSach,SoChuong,TenChuong,LoaiNoiDung,NgayTao) VALUES (408,202,3,'Converted','Text',GETDATE()); SET IDENTITY_INSERT NoiDungSach OFF;")
    $uploadDirectory = Join-Path $testApp 'Uploads\Temp'
    [void][IO.Directory]::CreateDirectory($uploadDirectory)
    Copy-Item -LiteralPath (Join-Path $testApp 'BookContent\fixture.png') -Destination (Join-Path $uploadDirectory 'conversion.png')
    $editor = Request '/WebForm/Admin/SuaNoiDungChuong.aspx?id=408' $admin
    $form = FormValues $editor.Text
    foreach ($field in @('hfComicImageOrder','btnSaveNoiDung')) {
        $name = [regex]::Match($editor.Text, ('name="([^"]*' + $field + ')"')).Groups[1].Value
        if (!$name) { throw "Comic editor control missing: $field" }
        $form[$name] = if ($field -eq 'hfComicImageOrder') { 'conversion.png' } else { 'Save' }
    }
    $saved = Request '/WebForm/Admin/SuaNoiDungChuong.aspx?id=408' $admin 'POST' (EncodeForm $form)
    $converted = Query $testBuilder.ConnectionString 'SELECT LoaiNoiDung FROM NoiDungSach WHERE IDNoiDung=408'
    Assert ($converted.Tables[0].Rows[0].LoaiNoiDung -eq 'Image') 'Saving comic pages updates the former text chapter content type'
    $reply = Request '/Handlers/ReadContent.ashx?chapterId=408&page=0' $buyer
    Assert ($reply.Status -eq 200 -and $reply.Type -eq 'image/png') 'Uploaded page on a converted text chapter renders for its buyer'
    if ($Visual) {
        & node (Join-Path $workspacePath 'scripts/verify-reader-ui.cjs') "http://localhost:$Port" (Join-Path $testRoot 'visual')
        Assert ($LASTEXITCODE -eq 0) 'Desktop and mobile comic editor and payment controls render visibly'
    }
    $reply=Request '/WebForm/Admin/SuaNoiDungSach.aspx?id=201' $admin
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('Inline') -and !$reply.Text.Contains('DataColumn')) 'Admin text chapters render without the missing NoiDungText column error'
    $reply=Request '/Handlers/ReadContent.ashx?chapterId=404&page=0' $buyer
    Assert ($reply.Status -eq 415 -and !$reply.Text.Contains('ORIGINAL_PDF')) 'PDF original is never streamed by the handler'
    $reply=Request '/WebForm/User/docsach.aspx?IDSach=204&SoChuong=1' $buyer
    Assert ($reply.Status -eq 200 -and !$reply.Text.Contains('fixture.pdf') -and !$reply.Text.Contains('<iframe')) 'PDF reader has no fallback download or original iframe'
    $reply=SetOrderStatus $admin 303 'Completed'
    $reply=Request $textUrl $pending
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Approving a real order through the admin form grants reading rights'
    $reply=SetOrderStatus $admin 303 'Completed'
    $shelf=Query $testBuilder.ConnectionString 'SELECT COUNT(*) AS Total FROM TuSach WHERE IDNguoiDung=102 AND IDSach=201'
    Assert ($shelf.Tables[0].Rows[0].Total -eq 1) 'Approving the same order again does not duplicate the bookshelf entry'
    $reply=SetOrderStatus $admin 303 'Cancelled'
    $reply=Request $textUrl $pending
    Assert ($reply.Status -eq 403) 'Cancelling a real order through the admin form revokes reading rights'
    # Exercise the real checkout form, not just the authorization SQL.
    $checkoutUrl='/WebForm/User/thanhtoan.aspx?buyNowId=201'
    $stockBefore=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    $checkout=Request $checkoutUrl $stranger
    Assert ($checkout.Status -eq 200) 'Checkout page compiles and renders'
    # Missing shipping address must fail validation without creating an order.
    $missingAddressBody=CheckoutForm $checkout 'Fixture Recipient' '0901234567' '' ''
    $reply=Request $checkoutUrl $stranger 'POST' $missingAddressBody
    $noOrderCount=(Query $testBuilder.ConnectionString 'SELECT COUNT(*) AS Total FROM DonHang WHERE IDNguoiDung=103').Tables[0].Rows[0].Total
    Assert ($reply.Status -eq 200 -and $noOrderCount -eq 0) 'Checkout requires a valid delivery address before completing purchase'
    $checkoutBody=CheckoutForm $checkout
    $reply=Request $checkoutUrl $stranger 'POST' $checkoutBody
    Assert ($reply.Status -eq 302 -and $reply.Headers['Location'].Contains('tusach.aspx?purchasedOrder=')) 'Demo payment redirects directly to the bookshelf'
    $order=Query $testBuilder.ConnectionString "SELECT COUNT(*) AS Total,MIN(TrangThaiThanhToan) AS Status,MIN(SoTien) AS Amount,MIN(TrangThaiGiaoHang) AS DeliveryStatus,MIN(DiaChiGiaoHang) AS DeliveryAddress FROM DonHang WHERE IDNguoiDung=103"
    Assert ($order.Tables[0].Rows[0].Total -eq 1 -and $order.Tables[0].Rows[0].Status -eq 'Completed' -and $order.Tables[0].Rows[0].Amount -eq 10000 -and $order.Tables[0].Rows[0].DeliveryStatus -eq 'Pending' -and $order.Tables[0].Rows[0].DeliveryAddress -eq '123 Nguyen Trai, Quan 1, TP.HCM') 'Demo checkout creates exactly one Completed order with Pending physical delivery and server price'
    $stockAfter=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    Assert ($stockAfter -eq ($stockBefore-1)) 'A successful purchase subtracts stock exactly once'
    $shelf=(Query $testBuilder.ConnectionString 'SELECT COUNT(*) Total FROM TuSach WHERE IDNguoiDung=103 AND IDSach=201').Tables[0].Rows[0].Total
    Assert ($shelf -eq 1) 'A successful purchase adds exactly one bookshelf entry'
    $reply=Request $textUrl $stranger
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Successful demo payment unlocks reading immediately without admin approval'
    $reply=Request $checkoutUrl $stranger 'POST' $checkoutBody
    $order=Query $testBuilder.ConnectionString 'SELECT COUNT(*) AS Total FROM DonHang WHERE IDNguoiDung=103'
    Assert ($order.Tables[0].Rows[0].Total -eq 1) 'Replaying the same checkout submission does not create another order'
    $checkoutUrl='/WebForm/User/thanhtoan.aspx?buyNowId=203'
    $checkout=Request $checkoutUrl $stranger
    $checkoutBody=CheckoutForm $checkout
    [void](Query $testBuilder.ConnectionString 'UPDATE Sach SET GiaSach=35000 WHERE IDSach=203')
    $reply=Request $checkoutUrl $stranger 'POST' $checkoutBody
    $order=Query $testBuilder.ConnectionString 'SELECT COUNT(*) AS Total FROM ChiTietDonHang WHERE IDSach=203'
    Assert ($reply.Status -eq 200 -and $order.Tables[0].Rows[0].Total -eq 0) 'Stale checkout price is rejected instead of silently charging another amount'
    [void](Query $testBuilder.ConnectionString 'UPDATE Sach SET GiaSach=30000 WHERE IDSach=203')
    $checkout=Request '/WebForm/User/thanhtoan.aspx?buyNowId=201' $buyer
    $reply=Request '/WebForm/User/thanhtoan.aspx?buyNowId=201' $buyer 'POST' (CheckoutForm $checkout)
    $order=Query $testBuilder.ConnectionString 'SELECT COUNT(*) AS Total FROM DonHang WHERE IDNguoiDung=101'
    Assert ($reply.Status -eq 200 -and $order.Tables[0].Rows[0].Total -eq 3) 'Completed ownership prevents buying the same book again'
    $demoOrder=(Query $testBuilder.ConnectionString 'SELECT MAX(IDDonHang) Id FROM DonHang WHERE IDNguoiDung=103').Tables[0].Rows[0].Id
    $reply=Request ('/WebForm/User/tusach.aspx?purchasedOrder='+$demoOrder) $stranger
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('Fixture Text')) 'Bookshelf shows the purchased book immediately after checkout'
    # Delivery management pages render and enforce authorization.
    $reply=Request '/WebForm/Admin/QuanLyGiaoHang.aspx' $stranger
    Assert ($reply.Status -eq 403) 'Customers cannot access delivery administration'
    $reply=Request '/WebForm/Admin/QuanLyGiaoHang.aspx' $admin
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('123 Nguyen Trai, Quan 1, TP.HCM')) 'Admin delivery queue renders physical shipping details'
    $adminOrderPage=Request ('/WebForm/Admin/ChiTietDonHang_Admin.aspx?IDDonHang='+$demoOrder) $admin
    Assert ($adminOrderPage.Status -eq 200 -and $adminOrderPage.Text.Contains('txtMaVanDon')) 'Admin order detail renders delivery management form'
    $dForm=FormValues $adminOrderPage.Text
    $dStatusName=[regex]::Match($adminOrderPage.Text,'name="([^"]*ddlTrangThaiGiaoHang)"').Groups[1].Value
    $dCarrierName=[regex]::Match($adminOrderPage.Text,'name="([^"]*ddlDonViVanChuyen)"').Groups[1].Value
    $dTrackingName=[regex]::Match($adminOrderPage.Text,'name="([^"]*txtMaVanDon)"').Groups[1].Value
    $dRecipientName=[regex]::Match($adminOrderPage.Text,'name="([^"]*txtTenNguoiNhan)"').Groups[1].Value
    $dPhoneName=[regex]::Match($adminOrderPage.Text,'name="([^"]*txtSoDienThoaiNhan)"').Groups[1].Value
    $dAddrName=[regex]::Match($adminOrderPage.Text,'name="([^"]*txtDiaChiGiaoHang)"').Groups[1].Value
    $dSaveName=[regex]::Match($adminOrderPage.Text,'name="([^"]*btnSaveDelivery)"').Groups[1].Value
    $dForm[$dStatusName]='Shipping'; $dForm[$dCarrierName]='Viettel Post'; $dForm[$dTrackingName]='VTP998877'; $dForm[$dRecipientName]='Fixture Recipient'; $dForm[$dPhoneName]='0901234567'; $dForm[$dAddrName]='123 Nguyen Trai, Quan 1, TP.HCM'; $dForm[$dSaveName]='Save'
    $reply=Request ('/WebForm/Admin/ChiTietDonHang_Admin.aspx?IDDonHang='+$demoOrder) $admin 'POST' (EncodeForm $dForm)
    $delivRow=(Query $testBuilder.ConnectionString ('SELECT TrangThaiGiaoHang,DonViVanChuyen,MaVanDon FROM DonHang WHERE IDDonHang='+$demoOrder)).Tables[0].Rows[0]
    Assert ($reply.Status -eq 200 -and $delivRow.TrangThaiGiaoHang -eq 'Shipping' -and $delivRow.DonViVanChuyen -eq 'Viettel Post' -and $delivRow.MaVanDon -eq 'VTP998877') 'Admin can update book delivery status and tracking number'
    $buyerDetail=Request ('/WebForm/User/chitietdonhang.aspx?IDDonHang='+$demoOrder) $stranger
    Assert ($buyerDetail.Status -eq 200 -and $buyerDetail.Text.Contains('VTP998877') -and $buyerDetail.Text.Contains('Viettel Post')) 'Order owner can view live delivery tracking on order detail page'
    $otherDetail=Request ('/WebForm/User/chitietdonhang.aspx?IDDonHang='+$demoOrder) $buyer
    Assert ($otherDetail.Status -eq 200 -and !$otherDetail.Text.Contains('VTP998877')) 'Another user cannot view another customer delivery details'
    $beforeCancel=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    $reply=SetOrderStatus $admin $demoOrder 'Cancelled'
    $afterCancel=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    Assert ($afterCancel -eq ($beforeCancel+1)) 'Cancelling a demo purchase restores its stock exactly once'
    $reply=SetOrderStatus $admin $demoOrder 'Cancelled'
    $afterRepeat=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    Assert ($afterRepeat -eq $afterCancel) 'Repeating cancellation does not restore stock twice'
    $reply=Request $textUrl $stranger
    Assert ($reply.Status -eq 403) 'Cancelled demo payment immediately removes reading rights'
    $reply=SetOrderStatus $admin $demoOrder 'Completed'
    $afterReopen=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=201').Tables[0].Rows[0].SoLuongTon
    Assert ($afterReopen -eq $beforeCancel) 'Reactivating a cancelled order consumes stock again'

    # Real cart form, all-or-nothing checkout, and preservation of the cart on failure.
    [void](Query $testBuilder.ConnectionString 'INSERT INTO GioHang (IDNguoiDung,IDSach,SoLuong) VALUES (102,206,1),(102,207,1)')
    $reply=SelectCart $pending
    Assert ($reply.Status -eq 302) 'Selecting cart items reaches checkout'
    $cartPage=Request '/WebForm/User/thanhtoan.aspx' $pending
    $cartBody=CheckoutForm $cartPage
    [void](Query $testBuilder.ConnectionString 'UPDATE Sach SET SoLuongTon=0 WHERE IDSach=207')
    $beforeOrders=(Query $testBuilder.ConnectionString 'SELECT COUNT(*) Total FROM DonHang WHERE IDNguoiDung=102').Tables[0].Rows[0].Total
    $reply=Request '/WebForm/User/thanhtoan.aspx' $pending 'POST' $cartBody
    $state=(Query $testBuilder.ConnectionString 'SELECT (SELECT COUNT(*) FROM DonHang WHERE IDNguoiDung=102) Orders,(SELECT SoLuongTon FROM Sach WHERE IDSach=206) StockA,(SELECT COUNT(*) FROM GioHang WHERE IDNguoiDung=102) Cart,(SELECT COUNT(*) FROM TuSach WHERE IDNguoiDung=102 AND IDSach IN (206,207)) Shelf').Tables[0].Rows[0]
    Assert ($reply.Status -eq 200 -and $state.Orders -eq $beforeOrders -and $state.StockA -eq 2 -and $state.Shelf -eq 0 -and $state.Cart -eq 2) 'A sold-out item prevents the entire basket: no order, stock deduction, shelf grant, or cart deletion'
    [void](Query $testBuilder.ConnectionString 'UPDATE Sach SET SoLuongTon=2 WHERE IDSach=207')
    $cartPage=Request '/WebForm/User/thanhtoan.aspx' $pending
    $reply=Request '/WebForm/User/thanhtoan.aspx' $pending 'POST' (CheckoutForm $cartPage)
    $state=(Query $testBuilder.ConnectionString 'SELECT (SELECT SoLuongTon FROM Sach WHERE IDSach=206) StockA,(SELECT SoLuongTon FROM Sach WHERE IDSach=207) StockB,(SELECT COUNT(*) FROM GioHang WHERE IDNguoiDung=102) Cart,(SELECT COUNT(*) FROM TuSach WHERE IDNguoiDung=102 AND IDSach IN (206,207)) Shelf').Tables[0].Rows[0]
    Assert ($reply.Status -eq 302 -and $state.StockA -eq 1 -and $state.StockB -eq 1 -and $state.Cart -eq 0 -and $state.Shelf -eq 2) 'Successful basket payment grants every book and clears only the selected cart items'
    $empty=Request '/WebForm/User/thanhtoan.aspx?buyNowId=208' $stranger
    Assert ($empty.Status -eq 200 -and !$empty.Text.Contains('rblPaymentMethod')) 'An out-of-stock book cannot start a demo payment'

    # Coupon application is validated on the server and keeps detail revenue consistent.
    [void](Query $testBuilder.ConnectionString "SET IDENTITY_INSERT Sach ON; INSERT INTO Sach (IDSach,TenSach,GiaSach,SoLuongTon) VALUES (209,'Coupon Fixture',10000,2); SET IDENTITY_INSERT Sach OFF;")
    $couponUrl='/WebForm/User/thanhtoan.aspx?buyNowId=209'
    $page=Request $couponUrl $pending
    $form=FormValues $page.Text
    $apply=[regex]::Match($page.Text,'<input[^>]*name="([^"]+)"[^>]*value="Áp dụng"').Groups[1].Value
    Assert ([bool]$apply) 'Checkout exposes the coupon application control'
    $form['offerCode']='EB10';$form[$apply]='Apply'
    $discounted=Request $couponUrl $pending 'POST' (EncodeForm $form)
    $reply=Request $couponUrl $pending 'POST' (CheckoutForm $discounted)
    $coupon=(Query $testBuilder.ConnectionString 'SELECT TOP(1) h.SoTien,d.Gia FROM DonHang h JOIN ChiTietDonHang d ON d.IDDonHang=h.IDDonHang WHERE h.IDNguoiDung=102 AND d.IDSach=209 ORDER BY h.IDDonHang DESC').Tables[0]
    Assert ($reply.Status -eq 302 -and $coupon.Rows.Count -eq 1 -and $coupon.Rows[0].SoTien -eq 9000 -and $coupon.Rows[0].Gia -eq 9000) 'Coupon reduces the actual order and detail amounts by ten percent'
    $page=Request $couponUrl $stranger
    $form=FormValues $page.Text;$form['offerCode']='INVALID';$form[$apply]='Apply'
    $reply=Request $couponUrl $stranger 'POST' (EncodeForm $form)
    $invalidOrders=(Query $testBuilder.ConnectionString 'SELECT COUNT(*) Total FROM DonHang h JOIN ChiTietDonHang d ON d.IDDonHang=h.IDDonHang WHERE h.IDNguoiDung=103 AND d.IDSach=209').Tables[0].Rows[0].Total
    Assert ($reply.Status -eq 200 -and !$reply.Text.Contains('Server Error') -and [Web.HttpUtility]::HtmlDecode($reply.Text).Contains('không hợp lệ') -and $invalidOrders -eq 0) 'Invalid coupon is rejected without creating a discounted order'

    # Two different customer sessions submit the last remaining copy concurrently.
    $raceUrl='/WebForm/User/thanhtoan.aspx?buyNowId=205'
    $racePageA=Request $raceUrl $pending; $racePageB=Request $raceUrl $stranger
    $handlerA=[Net.Http.HttpClientHandler]::new(); $handlerA.CookieContainer=$pending; $handlerA.AllowAutoRedirect=$false; $handlerA.UseProxy=$false
    $handlerB=[Net.Http.HttpClientHandler]::new(); $handlerB.CookieContainer=$stranger; $handlerB.AllowAutoRedirect=$false; $handlerB.UseProxy=$false
    $clientA=[Net.Http.HttpClient]::new($handlerA); $clientB=[Net.Http.HttpClient]::new($handlerB)
    try {
        $contentA=[Net.Http.StringContent]::new((CheckoutForm $racePageA),[Text.Encoding]::UTF8,'application/x-www-form-urlencoded')
        $contentB=[Net.Http.StringContent]::new((CheckoutForm $racePageB),[Text.Encoding]::UTF8,'application/x-www-form-urlencoded')
        $taskA=$clientA.PostAsync(('http://localhost:'+$Port+$raceUrl),$contentA)
        $taskB=$clientB.PostAsync(('http://localhost:'+$Port+$raceUrl),$contentB)
        [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($taskA,$taskB))
        $raceStatuses=@([int]$taskA.Result.StatusCode,[int]$taskB.Result.StatusCode)
        Assert (($raceStatuses | Where-Object {$_ -eq 302}).Count -eq 1 -and ($raceStatuses | Where-Object {$_ -eq 200}).Count -eq 1) 'Two concurrent buyers of the last copy produce exactly one success'
    } finally { $clientA.Dispose(); $clientB.Dispose(); $handlerA.Dispose(); $handlerB.Dispose() }
    $raceState=(Query $testBuilder.ConnectionString "SELECT (SELECT SoLuongTon FROM Sach WHERE IDSach=205) Stock,(SELECT COUNT(*) FROM ChiTietDonHang WHERE IDSach=205) Sales,(SELECT COUNT(*) FROM TuSach WHERE IDSach=205) Shelf").Tables[0].Rows[0]
    Assert ($raceState.Stock -eq 0 -and $raceState.Sales -eq 1 -and $raceState.Shelf -eq 1) 'Last-copy race never oversells or grants two reading rights'
    $negativeRejected=$false
    try { [void](Query $testBuilder.ConnectionString 'UPDATE Sach SET SoLuongTon=-1 WHERE IDSach=205') } catch { $negativeRejected=$true }
    Assert $negativeRejected 'Database constraint rejects negative stock independently of the web UI'

    # Multi-row trigger operations aggregate quantities rather than losing one of the rows.
    [void](Query $testBuilder.ConnectionString "UPDATE Sach SET SoLuongTon=3 WHERE IDSach=208; INSERT INTO DonHang (IDNguoiDung,NgayDat,SoTien,TrangThaiThanhToan,PhuongThucThanhToan) VALUES (104,GETDATE(),16000,'Pending','Bank'); DECLARE @Id INT=SCOPE_IDENTITY(); INSERT INTO ChiTietDonHang (IDDonHang,IDSach,SoLuong,Gia) VALUES (@Id,208,1,8000),(@Id,208,1,8000)")
    $multiStock=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=208').Tables[0].Rows[0].SoLuongTon
    Assert ($multiStock -eq 1) 'Multi-row order details subtract the total quantity correctly'
    [void](Query $testBuilder.ConnectionString "UPDATE DonHang SET TrangThaiThanhToan='Cancelled' WHERE IDNguoiDung=104; DELETE FROM ChiTietDonHang WHERE IDSach=208")
    $multiStock=(Query $testBuilder.ConnectionString 'SELECT SoLuongTon FROM Sach WHERE IDSach=208').Tables[0].Rows[0].SoLuongTon
    Assert ($multiStock -eq 3) 'Deleting details after cancelling an order does not restore stock twice'
    [void](Query $testBuilder.ConnectionString "UPDATE DonHang SET TrangThaiThanhToan='Cancelled' WHERE IDDonHang=301")
    $form=FormValues $textPage.Text
    $reply=Request $textUrl $buyer 'POST' (EncodeForm $form)
    Assert ($reply.Status -eq 403 -and !$reply.Text.Contains('PAID_CHAPTER_SECRET')) 'Revoked purchase is denied before old postback/ViewState restores content'
    [void](Query $testBuilder.ConnectionString "INSERT INTO DonHang (IDNguoiDung,NgayDat,SoTien,TrangThaiThanhToan,PhuongThucThanhToan) VALUES (101,GETDATE(),10000,'Completed','Bank'); INSERT INTO ChiTietDonHang (IDDonHang,IDSach,SoLuong,Gia) VALUES (SCOPE_IDENTITY(),201,1,10000)")
    $reply=Request $textUrl $buyer
    Assert ($reply.Status -eq 200 -and $reply.Text.Contains('PAID_CHAPTER_SECRET')) 'A second valid purchase preserves access when another order is cancelled'
    [void](Query $testBuilder.ConnectionString "UPDATE DonHang SET TrangThaiThanhToan='Failed' WHERE IDNguoiDung=101 AND IDDonHang IN (SELECT IDDonHang FROM ChiTietDonHang WHERE IDSach=201)")
    $reply=Request $textUrl $buyer
    Assert ($reply.Status -eq 403) 'No remaining Completed purchase means no text access'
    [void](Query $testBuilder.ConnectionString "UPDATE DonHang SET TrangThaiThanhToan='Cancelled' WHERE IDDonHang=302")
    $reply=Request $imageUrl $buyer
    Assert ($reply.Status -eq 403) 'Image rights are rechecked after order cancellation'
    $reply=Request '/WebForm/User/tusach.aspx' $buyer
    Assert ($reply.Status -eq 200 -and !$reply.Text.Contains('Fixture Image')) 'Cancelled purchases disappear from the active bookshelf'
    [void](Query $testBuilder.ConnectionString "UPDATE DonHang SET TrangThaiThanhToan='Completed' WHERE IDDonHang=302; UPDATE NguoiDung SET TrangThai='Locked' WHERE IDNguoiDung=101")
    $reply=Request $imageUrl $buyer
    Assert ($reply.Status -eq 403) 'Locked account loses image access even with an existing session'
    [void](Query $testBuilder.ConnectionString "UPDATE NguoiDung SET TrangThai='Active' WHERE IDNguoiDung=101")
    for($i=0; $i -lt 181; $i++) { $reply=Request $imageUrl $buyer 'HEAD'; if($reply.Status -eq 429) {break} }
    Assert ($reply.Status -eq 429 -and $reply.Headers['Retry-After'] -eq '60') 'Excessive image requests are throttled with Retry-After'
    $reply=Request $imageUrl $admin 'HEAD'
    Assert ($reply.Status -eq 200) 'Rate limits are isolated by account, not shared IP'
    [void](Query $testBuilder.ConnectionString "UPDATE NguoiDung SET TrangThai='Locked' WHERE IDNguoiDung=104")
    $reply=Request '/WebForm/Admin/QuanLyDonHang.aspx' $admin
    Assert ($reply.Status -eq 403) 'Locked administrator cannot mutate orders using an existing session'
    $reply=Request $imageUrl $admin 'HEAD'
    Assert ($reply.Status -eq 403) 'Locked administrator cannot bypass protected image access'
    # Unavailable database must not expose cached content/metadata or grant access.
    [void](Query $masterBuilder.ConnectionString "ALTER DATABASE [$testDatabase] SET OFFLINE WITH ROLLBACK IMMEDIATE")
    $reply=Request $imageUrl $buyer
    Assert ($reply.Status -eq 503 -and !$reply.Text.Contains('connectionString')) 'Database failure denies content without leaking connection details'
    [void](Query $masterBuilder.ConnectionString "ALTER DATABASE [$testDatabase] SET ONLINE")
    Write-Host ('All ' + $results.Count + ' security checks passed.')
} finally {
    if ($serverProcess -and !$serverProcess.HasExited) { Stop-Process -Id $serverProcess.Id -ErrorAction SilentlyContinue }
    if ($databaseCreated) {
        [void](Query $masterBuilder.ConnectionString "ALTER DATABASE [$testDatabase] SET ONLINE; ALTER DATABASE [$testDatabase] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$testDatabase]")
    }
    New-Item -ItemType Directory -Path $PSScriptRoot -Force | Out-Null
    $results | ConvertTo-Json | Set-Content (Join-Path $PSScriptRoot 'reading-security-results.json') -Encoding UTF8
    # Test site remains for failure diagnosis; remove only its run-specific directory after review.
    Write-Host ('Isolated test artifacts: ' + $testRoot)
}
