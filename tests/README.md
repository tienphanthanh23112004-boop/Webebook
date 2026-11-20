# Kiểm thử quyền đọc và đặt hàng

Luồng hiện tại là **thanh toán mô phỏng tự động**: nếu còn số lượng, tạo `Completed`, trừ đúng một suất, thêm tủ sách và cho đọc ngay. Không thu tiền thật. Các đơn `Pending` chỉ còn là dữ liệu/luồng cũ; chúng không được tự động cấp quyền đọc. Xem [luồng hiện tại và vị trí mã chống leak](../docs/LUONG-MUA-VA-BAO-VE-SACH.md).

Database kiểm thử được cài **trigger tồn kho thật từ migration mới**, bao gồm kiểm tra kho âm và chuyển trạng thái đơn. Bộ kiểm thử có hai tài khoản gửi POST đồng thời để tranh suất cuối, giỏ nhiều sách hết hàng giữa chừng, hủy/duyệt lại đơn và thao tác nhiều dòng trong trigger.

Chạy trên Windows với .NET Framework 4.7.2, SQL Server/LocalDB từ cấu hình dự án, IIS Express và Visual Studio MSBuild. Tài khoản SQL cần quyền tạo/xóa **database kiểm thử**. Không cần tài khoản người dùng thật.

```powershell
& 'C:/Program Files/Microsoft Visual Studio/18/Community/MSBuild/Current/Bin/MSBuild.exe' Webebook/Webebook.sln /t:Build /p:Configuration=Debug /verbosity:minimal
powershell -NoProfile -ExecutionPolicy Bypass -File tests/reading-security.ps1
# Kiểm tra thêm giao diện sửa chương và thanh toán bằng Edge ở 1440px và 390px:
powershell -NoProfile -ExecutionPolicy Bypass -File tests/reading-security.ps1 -Visual
```

Có thể đổi cổng bằng `-Port 5194`. Script sao chép cấu trúc bảng vào database `WebebookSecurity_<GUID>`, tạo dữ liệu giả, chạy một bản ứng dụng riêng trên IIS Express, đăng nhập qua form thật và gửi yêu cầu HTTP. Không sao chép dữ liệu người dùng, đơn hàng hoặc nội dung thật vào database kiểm thử; không ghi vào database gốc.

Các nhóm kiểm thử:

- Khách chưa đăng nhập, chưa mua, đơn Pending, tủ sách được thêm mà chưa thanh toán.
- Người đã mua đọc TXT và nội dung chữ trong DB; nhận ảnh được đóng watermark trong pixel, không có URL file gốc.
- Đổi ID chương, chia sẻ URL, chỉ số trang sai, đường dẫn vượt thư mục, HEAD/Range và phương thức không hỗ trợ.
- Quản trị viên xem ảnh trong danh sách và trình sửa chương; người dùng thường không được quản trị hoặc upload.
- Duyệt và hủy đơn qua form quản trị thật; duyệt lặp không thêm trùng tủ sách; có một đơn hợp lệ khác vẫn được đọc.
- Form mô phỏng tạo Completed với giá đúng và thêm tủ sách tức thì; gửi lại cùng form không tạo trùng; giá thay đổi phải tải lại để xác nhận; đã mua thì không tạo giao dịch lần nữa.
- Quyền được kiểm tra trước khi ViewState/postback khôi phục nội dung cũ; hủy đơn và khóa tài khoản có hiệu lực ở yêu cầu tiếp theo.
- Cache no-store, giới hạn tải và cô lập giới hạn theo tài khoản; lỗi database từ chối trả nội dung.
- PDF không được tải qua handler hoặc nhúng bằng iframe nguyên file. Bản hiện tại không có trình chuyển PDF thành trang ảnh.

Kết quả được ghi vào `reading-security-results.json`. Database kiểm thử được xóa và IIS Express được dừng trong `finally`, kể cả khi kiểm thử thất bại. Thư mục `.security-tests/<GUID>` chứa bản ứng dụng giả lập và log để chẩn đoán, không phải thư mục triển khai. Có thể xóa thư mục của từng lượt sau khi xem log; không dùng dữ liệu hoặc mật khẩu giả của bộ kiểm thử trong hệ thống thật.

## Giới hạn cần hiểu khi triển khai

- Quyền đọc lấy trực tiếp từ giao dịch `Completed`; hiện chưa có quyền tặng, thuê bao, hết hạn hay thu hồi riêng từng giấy phép. Không coi đơn Pending hoặc tủ sách là quyền đã mua.
- Hủy giao dịch được phản ánh qua trạng thái đơn (Cancelled/Failed), hoàn suất và thu hồi quyền tương ứng. Luồng mô phỏng mới tự hoàn tất, không cần quản trị duyệt. Chưa có cổng thu tiền thật hay webhook hoàn tiền; đơn cũ Pending vẫn cần đối soát hoặc hủy.
- Nội dung gốc vẫn ở `BookContent` để giữ tương thích với upload/sửa nội dung; IIS Request Filtering chặn toàn bộ đường dẫn HTTP vào thư mục này. Khi đổi máy chủ phải giữ quy tắc này. Không phục vụ thư mục bằng static server khác.
- Chỉ cho nhập nội dung chữ/TXT và ảnh JPG/JPEG/PNG/GIF để phù hợp trình đọc có watermark. Nội dung hiện có trong database được kiểm tra là TXT/JPG; không sửa hoặc xóa file gốc của người dùng.
- Watermark dùng mã người dùng/sách nội bộ, không đưa email hoặc số điện thoại vào ảnh. Watermark chữ có thể bị xóa khi sao chép; watermark ảnh vẫn có thể bị chỉnh sửa hoặc chụp lại.
- Giới hạn hiện tại: 60 lần mở chương/danh sách chương mỗi phút và 180 yêu cầu ảnh mỗi phút theo tài khoản, mỗi tiến trình IIS. Một chương nhiều ảnh có thể cần điều chỉnh ngưỡng sau khi đo thực tế. Khi chạy nhiều tiến trình/máy, cần bộ đếm dùng chung.
- Chưa áp dụng chính sách thiết bị/phiên đồng thời. Chưa có hệ thống cảnh báo phát tán hoặc nhật ký truy vết bền vững. Mục tiêu bản sửa là chặn truy cập trái quyền và giảm lấy nguyên nội dung; không bảo đảm chống phát tán 100%.
