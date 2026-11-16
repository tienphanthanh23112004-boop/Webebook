# Bộ sưu tập thư viện mẫu

`schema.sql` là bản xuất **cấu trúc database** (11 bảng cùng khóa/ràng buộc/view/trigger), không có dòng dữ liệu, tài khoản, mật khẩu đăng nhập ứng dụng hoặc đơn hàng. Chạy script này trên môi trường mới/rỗng trước khi thêm nội dung mẫu. Cấu trúc đã bao gồm trigger tồn kho và thanh toán mới nhất.

`library-samples.json` chứa 16 truyện ngắn/tản văn tự soạn, thuộc 8 thể loại, mỗi tác phẩm có 2 chương hoàn chỉnh. Tên tác giả hiển thị là **Webebook Studio** và mô tả ghi rõ đây là bộ sưu tập mẫu. Giá 19.000–49.000 VNĐ là giá minh họa để sử dụng luồng giỏ hàng và thanh toán của dự án, không phải giá thị trường của tác phẩm có thật.

Bìa SVG được vẽ bằng mã trong `scripts/generate-library-covers.cjs`. Không tải bìa hoặc sao chép chương từ tác phẩm thương mại. Chúng có thể được thay thế bằng nội dung chính thức bạn có quyền sử dụng.

Đã thêm trực tiếp vào database `datawebebook` được cấu hình trong `Webebook/Webebook/Web.config`, không phải file MDF trong bản sao kiểm thử. Dữ liệu gốc gồm 6 sách/5 chương; sau khi thêm có 22 sách/37 chương. Không sửa tài khoản, đơn hàng hoặc nội dung sách cũ.

## Cách chạy lại

```powershell
node scripts/generate-library-covers.cjs
# Xem trước, không ghi dữ liệu:
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/seed-library.ps1
# Thêm vào database đang cấu hình:
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/seed-library.ps1 -Apply
```

Script dùng tham số SQL và một transaction để ghi toàn bộ bộ sưu tập. Kiểm tra đường dẫn bìa riêng của từng tác phẩm trước khi thêm, nên chạy lại sẽ bỏ qua tác phẩm đã có. Không xóa, cập nhật đè hoặc cấp quyền mua cho bất kỳ tài khoản nào. Các chương mới tiếp tục sử dụng kiểm tra quyền đọc từ đơn hàng `Completed` như sách cũ.

`library-seed-result.json` lưu ID các sách đã thêm. Bìa nằm trong `Webebook/Webebook/Images/Library` và đã được đưa vào project để đóng gói cùng ứng dụng.
