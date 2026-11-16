z# Phương án quyền đọc và hạn chế phát tán truyện

## Kết luận

Giữ mô hình mua và đọc trên web, nhưng sản phẩm bán là **quyền đọc cá nhân gắn với tài khoản**. Với sách bán trọn bộ, quyền đọc bao gồm các chương nào và các cập nhật tương lai phải được công bố trước khi mua. Nếu có thuê bao, phải công bố thời hạn riêng. Không chuyển khách đã mua sang thuê bao hoặc giảm quyền đã cam kết.

Nội dung đã hiển thị cho người đọc có thể bị chụp màn hình, chụp bằng điện thoại, OCR hoặc sao chép. Không thể cam kết chống leak 100%. Mục tiêu là ngăn người chưa mua truy cập, giảm việc lấy hàng loạt, răn đe và hỗ trợ điều tra khi có phát tán.

## Những điểm tìm thấy trong mã hiện tại

1. `Webebook/Webebook/WebForm/User/docsach.aspx.cs`: `Page_Load` kiểm tra phiên đăng nhập và ID sách; sau đó `LoadChapterContent` lấy chương mà chưa đối chiếu quyền mua. Cần kiểm thử trên dữ liệu chạy thật, nhưng mã hiện tại thiếu bước chặn người đăng nhập chưa mua sách.
2. `UpdateReadingProgress` dùng `MERGE TuSach` và tự tạo bản ghi khi chưa có. Do đó, sự hiện diện trong `TuSach` không phải bằng chứng thanh toán đáng tin cậy.
3. `LoadImageContent`, `EmbedPdfContent`, `DisplayDownloadLink` xuất URL `/BookContent/...`; PDF được nhúng nguyên file và có nhánh cho tải xuống. `IsPathSafe` chỉ giới hạn đường dẫn, không xác thực quyền đọc. Cần thử truy cập URL thật ở phiên ẩn danh để xác nhận cấu hình máy chủ có chặn hay không.
4. `WebForm/Admin/QuanLyDonHang.aspx.cs`: chuyển đơn sang `Completed` sẽ thêm sách vào `TuSach`. Nhánh cập nhật đã xem chưa có cơ chế thu hồi quyền tương ứng khi đơn bị hoàn tiền hoặc đổi trạng thái.

**Tài liệu này là đề xuất, chưa phải bản vá bảo mật. Các thay đổi trong lượt làm việc này tập trung vào giao diện.**

## Luồng nghiệp vụ đề xuất

1. Khách xem thông tin và một số chương đọc thử được đánh dấu công khai, tách khỏi chương trả phí.
2. Trước thanh toán, hiển thị rõ giá, phạm vi chương được đọc, chính sách cập nhật, thiết bị/phiên đọc được phép và chính sách hoàn tiền.
3. Tạo đơn `Pending`; chưa cấp quyền đọc. Sách điện tử cá nhân có số lượng 1; quà tặng cần luồng riêng, không tăng số lượng để cấp nhiều quyền cho cùng tài khoản.
4. Xác nhận thanh toán từ phía máy chủ: nếu dùng cổng thanh toán, kiểm tra chữ ký callback, mã đơn, số tiền, tiền tệ và kết quả giao dịch; không tin trang chuyển hướng của trình duyệt. Nếu chuyển khoản thủ công, quản trị viên đối soát chứng từ và lưu lịch sử người duyệt.
5. Trong cùng giao dịch dữ liệu, chuyển đơn thành `Completed` và cấp quyền `Active`. Xử lý lặp an toàn: callback hoặc thao tác duyệt lặp lại không cấp trùng.
6. Mỗi lần yêu cầu chương/trang/ảnh, máy chủ kiểm tra tài khoản, quyền còn hiệu lực và tài nguyên thuộc đúng sách được mua, rồi mới trả nội dung.
7. Lưu tiến độ đọc riêng. Việc đánh dấu, mở chương hay thêm sách yêu thích không tạo quyền mua.
8. Hoàn tiền/chargeback cập nhật quyền có nguồn từ giao dịch đó theo chính sách đã công bố. Nếu khách có một nguồn quyền hợp lệ khác thì vẫn được đọc. Mọi thao tác thu hồi cần nhật ký và kênh hỗ trợ.

## Dữ liệu nên tách

| Thành phần | Trách nhiệm |
| --- | --- |
| `DonHang`, `ChiTietDonHang` | Đơn và khoản tiền khách đã thanh toán |
| `QuyenDoc` | Người dùng, sách, nguồn đơn/dòng đơn, loại quyền, phạm vi nội dung, trạng thái, ngày cấp, ngày hết hạn nếu có, lý do thu hồi |
| `TienDoDoc` | Người dùng, sách, chương/trang cuối và thời điểm đọc |
| `TuSach` | Danh sách hiển thị cho khách; không tự tạo quyền truy cập |
| `PhienDoc` | Phiên đọc có thể thu hồi, thời điểm hoạt động, thiết bị và hạn sử dụng |
| `NhatKyTruyCapNoiDung` | Tài nguyên, thời điểm, phiên, kết quả cấp quyền và tín hiệu bất thường |

Đặt ràng buộc duy nhất phù hợp để không cấp trùng từ cùng dòng đơn; lưu mã giao dịch thanh toán duy nhất để chống xử lý callback lặp. Không dùng mã đơn do trình duyệt gửi lên mà thiếu đối chiếu chủ sở hữu.

## Bảo vệ nội dung theo mức ưu tiên

### P0 — Cần xử lý trước khi vận hành bán nội dung

- Đặt kiểm tra quyền ở lớp dùng chung, chạy trước mọi lần trả chương hoặc tài nguyên, bao gồm postback và endpoint độc lập. Lỗi cơ sở dữ liệu hoặc lỗi xác minh phải từ chối truy cập.
- Đưa bản gốc vào `App_Data` hoặc kho riêng ngoài vùng được phục vụ công khai. Phải cập nhật cả upload, trình sửa nội dung, hiển thị và dữ liệu đường dẫn cũ; giữ ảnh bìa công khai tách biệt.
- Thay URL trực tiếp bằng handler được xác thực, ví dụ `ReadContent.ashx?chapterId=...&page=...`. Handler tự tra đường dẫn đã quản lý; không nhận đường dẫn file tùy ý từ khách.
- Kiểm tra quyền với cả yêu cầu `GET`, `HEAD`, tải từng phần PDF và mọi đường dẫn thay thế. ID khó đoán hay URL có chữ ký không thay được bước xác thực.
- Với gói chỉ đọc trên web, ngừng phân phối file PDF/EPUB gốc và nhánh tải xuống. Chuyển đổi PDF phía máy chủ thành trang phù hợp để đọc, phục vụ qua handler. Nếu vẫn nhúng PDF gốc thì người có quyền có thể giữ nguyên file.
- Đặt `Cache-Control: private, no-store` cho phản hồi được bảo vệ; không để CDN, service worker hoặc cache dùng chung lưu nội dung riêng của khách. Header không thu hồi được nội dung người đọc đã chủ động lưu.
- Chuyển dữ liệu quyền cũ từ giao dịch `Completed` đã đối soát. Không chuyển toàn bộ `TuSach` thành quyền trả phí vì bảng này đang có thể được tạo từ hoạt động đọc. Kiểm kê riêng quyền tặng/thủ công hợp lệ và sao lưu trước khi chuyển đổi.

### P1 — Giảm phát tán từ tài khoản đã mua

- Watermark cá nhân hóa bằng mã truy vết nội bộ và mã phiên. Với truyện ảnh, đóng dấu trên ảnh được tạo ở máy chủ trước khi trả; CSS phủ lên ảnh có thể bị gỡ. Không để lộ email, số điện thoại hoặc thông tin thanh toán trên bản đọc.
- Với truyện chữ, dấu hiển thị chủ yếu có tác dụng răn đe; người đọc có thể bỏ dấu khi sao chép. Không quảng bá watermark như cơ chế ngăn sao chép.
- Chỉ tải chương/trang đang đọc và một lượng nhỏ trang kế tiếp. Giới hạn yêu cầu dựa trên tài khoản/phiên, kết hợp IP; không chỉ dựa vào IP vì nhiều khách có thể dùng chung mạng.
- Gợi ý ban đầu: tối đa 3 thiết bị đã đăng ký, 1 phiên đọc đồng thời, có trang xem và đăng xuất thiết bị. Đây là chính sách cần chốt và thông báo trước khi áp dụng; cho phép chuyển thiết bị thuận tiện.
- Phát hiện tải liên tục tốc độ cao, nhiều chương trong thời gian ngắn hoặc nhiều phiên bất thường. Dùng ngưỡng được đo từ dữ liệu đọc thật; bắt đầu bằng giới hạn tạm thời hoặc yêu cầu xác minh, không tự khóa vĩnh viễn chỉ dựa vào IP hay một dấu watermark.

### P2 — Quy trình vận hành

- Công bố điều kiện sử dụng cá nhân, quy trình khiếu nại, chính sách thiết bị và hoàn tiền phù hợp mô hình bán.
- Khi phát hiện bản phát tán: ghi nhận chứng cứ và mã truy vết, đối chiếu nhật ký, kiểm tra khả năng tài khoản bị chiếm rồi mới quyết định hạn chế quyền. Watermark hỗ trợ điều tra, không tự chứng minh ai là người phát tán.
- Có kênh báo vi phạm cho chủ sở hữu nội dung, quy trình yêu cầu gỡ nội dung phù hợp và nhân sự xử lý. Chỉ lưu nhật ký cần thiết, có thời hạn lưu và giới hạn người được xem.
- Cung cấp trải nghiệm đọc thuận tiện, lưu tiến độ, cập nhật chương và hỗ trợ tốt để tăng giá trị sử dụng bản hợp lệ.

## Những cách không đủ để bảo vệ

- Chặn chuột phải, F12, bôi đen hoặc `Ctrl+C`: có thể vượt qua, gây khó cho khách và không thay được kiểm tra quyền ở máy chủ.
- Base64, canvas, làm rối JavaScript hoặc mã hóa có khóa nằm trong trình duyệt: dữ liệu cần được giải mã để đọc và vẫn có thể bị thu thập.
- URL hết hạn/chữ ký chỉ hữu ích cho phân phối tạm thời. URL bị chia sẻ vẫn dùng được trong thời gian hiệu lực nếu không ràng buộc và kiểm tra phiên/quyền.
- DRM không bảo đảm chặn ảnh chụp hoặc camera. Chuẩn Encrypted Media Extensions của trình duyệt dành cho media, không tự bảo vệ nội dung truyện chữ/ảnh trong HTML. Một hệ thống DRM sách chuyên dụng là hạng mục riêng cần đánh giá chi phí và khả năng tiếp cận.

## Tiêu chí nghiệm thu bảo mật khi triển khai

1. Người chưa đăng nhập, người chưa mua và người có đơn `Pending` không lấy được nội dung trả phí qua URL trang đọc hoặc handler.
2. Người A mua sách X không đọc được sách Y khi đổi ID sách/chương/trang; URL từ phiên A không cấp quyền cho B.
3. URL bản gốc cũ, đường dẫn đoán được, yêu cầu từng phần và đường dẫn thay thế không trả nội dung công khai.
4. Đơn `Completed` cấp quyền đúng một lần; callback sai chữ ký/số tiền hoặc lặp lại không cấp thêm quyền.
5. Lưu tiến độ không tạo quyền; quyền cũ chuyển từ giao dịch đã đối soát, không lấy từ bản ghi tủ sách tự tạo.
6. Quyền hết hạn/thu hồi chặn yêu cầu mới, kể cả với phiên đã mở. Bản đang hiển thị hoặc đã lưu không thể được thu hồi hoàn toàn.
7. Đọc chậm, trình đọc màn hình và khách dùng chung mạng vẫn sử dụng được; giới hạn tải có hướng dẫn khôi phục rõ ràng.
8. Nội dung riêng không xuất hiện trong cache dùng chung; watermark truy vết được mà không công khai dữ liệu cá nhân.

## Tài liệu kỹ thuật tham chiếu

- OWASP, Authorization Cheat Sheet: kiểm tra quyền trên mọi yêu cầu và từ chối mặc định: https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html
- W3C, Encrypted Media Extensions: phạm vi API bảo vệ media của trình duyệt: https://www.w3.org/TR/encrypted-media/

## Giao diện đã cập nhật

- Header xanh đậm, thanh tìm kiếm rộng, điểm nhấn vàng, thanh điều hướng phụ cho khách và thành viên.
- Trang chủ có banner minh họa bằng CSS và các kệ sách trên nền trắng; dùng dữ liệu sách thật từ các Repeater hiện tại.
- Bìa sách dùng `object-fit: contain` để tránh cắt mất nội dung; thẻ luôn hiển thị ngay cả khi hiệu ứng JavaScript không hoạt động.
- Bố cục tìm kiếm xuống hàng trên điện thoại, điều hướng phụ cuộn ngang, hỗ trợ focus bàn phím và giảm chuyển động.
- Các thay đổi giao diện không triển khai các kiểm soát quyền đọc đề xuất ở trên.
