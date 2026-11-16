# Mua sách và bảo vệ quyền đọc — bản đang chạy

## Mua khi còn số lượng

Chế độ hiện tại là **thanh toán mô phỏng**, được bật bằng `Checkout.PaymentMode=Demo` trong `Web.config`. Không gọi ngân hàng, không thu tiền thật và không yêu cầu nhập số thẻ.

```mermaid
flowchart TD
    A[Người dùng xác nhận mua] --> B[Khóa dữ liệu tài khoản và sách]
    B --> C{Còn số lượng, đúng giá và chưa sở hữu?}
    C -->|Không| D[Báo lỗi - không thay đổi đơn, kho hoặc tủ sách]
    C -->|Có| E[Hoàn tất thanh toán mô phỏng]
    E --> F[Đơn Completed + trừ kho đúng 1 lần]
    F --> G[Thêm tủ sách + xóa mục giỏ hàng đã mua]
    G --> H[Commit và mở tủ sách - đọc ngay]
```

Các thay đổi kho, đơn, chi tiết, tủ sách và giỏ hàng nằm trong **cùng transaction**. Nếu có lỗi, tất cả được hoàn tác. Hai tài khoản tranh suất cuối chỉ có một người được mua. Với giỏ nhiều sách, chỉ một sách hết hàng cũng làm cả giao dịch thất bại.

- [CheckoutService.cs](../Webebook/Webebook/Services/CheckoutService.cs): `CompleteDemoPurchase` khóa sách bằng `UPDLOCK,HOLDLOCK`, kiểm tra giá/tồn/quyền, hoàn tất đơn và thêm tủ sách.
- [thanhtoan.aspx.cs](../Webebook/Webebook/WebForm/User/thanhtoan.aspx.cs): kiểm tra nonce của phiên, gọi dịch vụ và chuyển thẳng tới `tusach.aspx?purchasedOrder=...`.
- [Migration_ThanhToan_TonKho.sql](../Webebook/Migration_ThanhToan_TonKho.sql): trigger trừ kho khi tạo chi tiết đơn, tổng hợp đúng nhiều dòng và ràng buộc chống kho âm. **C# không trừ kho lần thứ hai.**
- Đơn cũ `Pending` vẫn giữ suất như cơ chế cũ, chưa cấp quyền đọc. `Pending → Completed` không trừ thêm. `Completed/Pending → Cancelled/Failed` hoàn lại; chuyển trở lại trạng thái hoạt động phải kiểm tra và giữ lại suất.
- Không sửa lại số lượng hoặc đơn hàng lịch sử khi áp dụng migration. Sách đang hết hàng phải nhập thêm qua Quản lý nhập sách; không tự tạo số lượng để cho mua.

## Phần chống leak nằm ở đâu?

```mermaid
flowchart TD
    A[Người dùng mở chương] --> B[ReadingAccess.RequireBook]
    B --> C{Tài khoản Active và có đơn Completed của sách này?}
    C -->|Không| D[Chặn quyền đọc]
    C -->|Có| E[Trả văn bản hoặc danh sách trang qua handler]
    E --> F[ReadContent.ashx kiểm tra lại quyền từng yêu cầu ảnh]
    F --> G[Đóng watermark vào pixel - trả PNG với no-store]
    X[Truy cập trực tiếp /BookContent/...] --> Y[IIS chặn bằng hiddenSegments]
```

| Mục đích | File/phương thức bạn có thể mở để xem |
| --- | --- |
| Chỉ người mua đọc được, không lấy `TuSach` làm bằng chứng | [Security/ReadingAccess.cs](../Webebook/Webebook/Security/ReadingAccess.cs), `CanRead`: kiểm tra người dùng Active và JOIN `DonHang`/`ChiTietDonHang` với trạng thái `Completed` |
| Chặn trước khi khôi phục nội dung từ ViewState/postback | [User/docsach.aspx.cs](../Webebook/Webebook/WebForm/User/docsach.aspx.cs), `OnInit`; [User/chitietsach_chap.aspx.cs](../Webebook/Webebook/WebForm/User/chitietsach_chap.aspx.cs), `OnInit` |
| Không đưa URL file gốc xuống trang đọc ảnh | [User/docsach.aspx.cs](../Webebook/Webebook/WebForm/User/docsach.aspx.cs), `LoadImageContent`: chỉ tạo URL handler chứa ID chương và số trang |
| Kiểm tra lại quyền khi đổi ID/chia sẻ URL ảnh | [Handlers/ReadContent.ashx.cs](../Webebook/Webebook/Handlers/ReadContent.ashx.cs), `ProcessRequest`: tra sách từ ID chương rồi kiểm tra quyền; quản trị viên Active được xem trước |
| Watermark không chỉ là CSS có thể gỡ | Cùng handler: giải mã ảnh, dùng `Graphics.DrawString` đóng mã người dùng/sách vào pixel, rồi xuất PNG mới |
| Ngăn tải nguyên file từ URL đoán được | [Web.config](../Webebook/Webebook/Web.config): `requestFiltering/hiddenSegments`, chặn toàn bộ `BookContent` qua HTTP |
| Ngăn đường dẫn vượt ra ngoài kho nội dung | [Security/ContentFiles.cs](../Webebook/Webebook/Security/ContentFiles.cs), `ResolvePath`: chuẩn hóa, kiểm tra ranh giới thư mục và từ chối symlink/junction |
| Không để cache dùng chung giữ nội dung đã mua | `ReadingAccess.NoStore`: `private, no-store`; được gọi ở trang đọc và handler |
| Giảm việc tải hàng loạt | `ReadingAccess.AllowRequest`: giới hạn theo tài khoản; handler trả `429` và `Retry-After` khi vượt ngưỡng |
| Hủy giao dịch thì ngừng đọc | Mỗi yêu cầu mới đối chiếu trạng thái đơn trực tiếp; hủy đơn sẽ mất quyền từ đơn đó. Nếu còn một đơn hợp lệ khác, quyền vẫn được giữ |

## Tự kiểm chứng nhanh bằng giao diện và Network

1. Đăng nhập tài khoản A chưa mua, mở `docsach.aspx?IDSach=<ID sách>&SoChuong=1`: không lấy được nội dung trả phí.
2. Mua sách còn số lượng bằng **thanh toán mô phỏng**: chuyển thẳng về tủ sách. Mở sách sẽ đọc được ngay.
3. Với truyện ảnh, mở DevTools → Network → Img: URL có dạng `ReadContent.ashx?chapterId=...&page=0`; phản hồi là PNG, có `Cache-Control: private, no-store`.
4. Sao chép URL đó sang tài khoản B chưa mua: bị từ chối. Chỉ đổi ID chương cũng không lấy được sách khác.
5. Thử URL gốc `/BookContent/...`: IIS trả 404, kể cả tài khoản đã mua. Ảnh bìa ở `/Images` hoặc `/Uploads/Covers` vẫn công khai vì chỉ là thông tin sản phẩm.
6. Hủy đơn của A trong quản trị rồi tải lại chương/ảnh: quyền từ đơn đó bị chặn và số lượng được hoàn lại đúng một lần.

Đây là [ảnh PNG có watermark thực tế từ kiểm thử](../tests/protected-page-example.png), dùng người dùng giả U101 và sách giả B202. Mã được đóng trực tiếp trong ảnh, không chứa email hay số điện thoại.

## Giới hạn phải hiểu đúng

- Không thể ngăn người đã đọc chụp màn hình, dùng camera hoặc gõ lại. Watermark hỗ trợ răn đe/truy vết; không phải DRM tuyệt đối.
- Truyện chữ có dấu trong HTML nên vẫn có thể sao chép/xóa dấu. Bản này không quảng bá khả năng ngăn sao chép chữ.
- Không phân phối PDF/Word gốc: cần chuyển thành văn bản hoặc ảnh được hỗ trợ trước khi đăng. JPG/JPEG/PNG/GIF được phục vụ qua handler có watermark.
- Giới hạn tải hiện lưu theo từng tiến trình IIS. Khi chạy nhiều máy cần bộ đếm dùng chung; chưa áp dụng giới hạn số thiết bị hay hệ thống chống bot phân tán.
- Đổi sang thu tiền thật cần cổng thanh toán và xác minh callback máy chủ. Không dùng kết quả mô phỏng như chứng từ thanh toán thật.

## Áp dụng và chạy lại kiểm thử

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/apply-checkout-migration.ps1
& 'C:/Program Files/Microsoft Visual Studio/18/Community/MSBuild/Current/Bin/MSBuild.exe' Webebook/Webebook.sln /t:Build /p:Configuration=Debug
powershell -NoProfile -ExecutionPolicy Bypass -File tests/reading-security.ps1
```

Đã áp dụng migration mới vào database đang dùng. Khi dựng database khác, chạy migration tồn kho ban đầu trước, rồi migration thanh toán mới. Nếu chạy lại migration tồn kho cũ, phải áp dụng lại migration mới sau đó để giữ các trigger đã sửa.
