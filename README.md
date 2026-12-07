# Webebook

Website thư viện và đọc sách trực tuyến xây dựng bằng **ASP.NET Web Forms, C#, .NET Framework 4.7.2 và SQL Server**. Giao diện sử dụng Tailwind CSS, JavaScript và stylesheet tùy chỉnh.

## Chức năng

- Tra cứu sách theo tên, tác giả và thể loại; xem bìa, mô tả, giá và số lượng còn lại.
- Đăng ký, đăng nhập, quản lý thông tin cá nhân, giỏ hàng và tủ sách.
- Thanh toán **mô phỏng**: kiểm tra tồn kho, thông tin giao sách và giá ở máy chủ; hoàn tất đơn sẽ trừ đúng một suất, **cấp quyền đọc trực tuyến ngay trên web** và **tạo đơn giao sách giấy tận nơi**. Không thu tiền thật.
- Đọc truyện chữ/ảnh, lưu tiến độ, bình luận và đánh giá.
- Quản trị sách, chương, nhập kho, đơn hàng, người dùng và báo cáo.
- Kiểm tra quyền đọc trên mỗi yêu cầu; chặn file gốc; ảnh có watermark; giới hạn tải theo tài khoản.

## Cấu trúc

```text
Webebook/Webebook.sln              Solution Visual Studio
Webebook/Webebook/                 Ứng dụng Web Forms
  WebForm/                        Trang khách, thành viên và quản trị
  Security/                       Quyền đọc và kiểm tra đường dẫn
  Services/                       Transaction mua sách
  Handlers/                       Upload có phân quyền, trả ảnh có watermark
  Images/Library/                  Bìa SVG của bộ sưu tập mẫu
scripts/                          Sinh bìa, thêm sách mẫu và áp dụng migration
data/                             Nội dung truyện mẫu và cấu trúc database
docs/                             Tài liệu luồng mua và bảo vệ nội dung
tests/                            Kiểm thử HTTP với database độc lập
```

## Chạy dự án

1. Chuẩn bị Windows, Visual Studio với workload **ASP.NET and web development**, .NET Framework 4.7.2 Developer Pack, SQL Server và IIS Express.
2. Mở `Webebook/Webebook.sln`, restore NuGet packages. Thư mục `packages`, `bin`, `obj` và `node_modules` được sinh/khôi phục ở máy cài đặt.
3. Sao chép `Webebook/Webebook/Web.config.example` thành `Webebook/Webebook/Web.config`. Điền kết nối SQL Server của máy bạn; nếu sử dụng email, cấu hình SMTP riêng. **Không commit mật khẩu thật.** File cấu hình thật đã được `.gitignore` loại trừ.
4. Với môi trường mới, chạy [data/schema.sql](data/schema.sql) bằng SQL Server Management Studio hoặc SQL editor. Script tạo database `datawebebook` và 12 bảng cùng các ràng buộc/trigger/view hiện tại, **không chứa dữ liệu người dùng**. Chỉ chạy trên database mới hoặc rỗng. Các file MDF/LDF, tài khoản, đơn hàng và file upload từ máy phát triển không được đưa vào repository.
5. Với database có sẵn từ phiên bản cũ, áp dụng migration tồn kho, migration thanh toán và migration giao sách theo thứ tự:

   ```powershell
   # Chạy Webebook/Migration_QuanLyTonKho.sql trên SQL Server trước nếu chưa có schema tồn kho.
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/apply-checkout-migration.ps1
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/apply-delivery-migration.ps1
   ```

6. Tạo bìa và thêm 16 truyện mẫu tự soạn nếu muốn:

   ```powershell
   node scripts/generate-library-covers.cjs
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/seed-library.ps1 -Apply
   ```

7. Build solution và chạy bằng Visual Studio/IIS Express. Thư mục website là `Webebook/Webebook`.

Database mới chưa có tài khoản. Hãy đăng ký tài khoản qua website. Khi cần thiết lập quản trị lần đầu, người quản lý database có thể đặt `VaiTro=0` cho đúng tài khoản vừa đăng ký; không có mật khẩu quản trị mặc định trong Git. Sách mẫu ban đầu có tồn kho bằng 0: dùng **Quản lý nhập sách** để nhập số lượng trước khi thử mua.

Kho nội dung `BookContent` và thư mục upload được tạo ở môi trường chạy. Các bìa mẫu trong `Images/Library` được lưu trong Git; bìa và nội dung người dùng tải lên cần được cung cấp riêng nếu chuyển máy.

## CI/CD

GitHub Actions tự động restore NuGet và build solution cấu hình `Release` trên `windows-latest` khi có Pull Request vào `develop`/`main` hoặc push trực tiếp vào hai nhánh này. Khi push vào `main`, workflow còn publish bằng `FolderProfile` và tải gói website lên artifact `webebook-publish`; output của profile nằm tại `Webebook/Webebook/bin/app.publish/`.

Workflow không chạy `tests/reading-security.ps1` vì bộ kiểm thử tích hợp cần SQL Server và IIS Express, chưa được thiết lập trong runner CI. Vì vậy trạng thái build xanh chỉ xác nhận restore và build/publish thành công, không xác nhận các kiểm thử bảo mật tích hợp đã chạy.

Workflow tạo `Web.config` tạm từ `Web.config.example` để build. Không lưu hoặc commit `Web.config` thật, mật khẩu hay chuỗi kết nối thật vào repository.

## Kiểm thử

Sau khi cấu hình và build:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests/reading-security.ps1
```

Bộ kiểm thử tạo database riêng, dùng tài khoản giả, đăng nhập qua form thật và kiểm tra cả hai người cùng mua suất cuối. Database kiểm thử được xóa khi kết thúc. Xem [hướng dẫn kiểm thử](tests/README.md).

## Tài liệu

- [Luồng mua và vị trí mã bảo vệ quyền đọc](docs/LUONG-MUA-VA-BAO-VE-SACH.md)
- [Phương án nghiệp vụ và giới hạn chống phát tán](PHUONG-AN-NGHIEP-VU.md)
- [Bộ sưu tập sách mẫu](data/README.md)

Watermark và kiểm tra quyền giúp hạn chế truy cập trái quyền/phát tán; không thể ngăn tuyệt đối người đã đọc chụp màn hình hoặc dùng camera quay lại. Thanh toán hiện là demo, chưa tích hợp thu tiền thật.
