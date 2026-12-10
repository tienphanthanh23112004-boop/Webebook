<%@ Page Title="Nhập truyện hàng loạt" Language="C#" MasterPageFile="~/WebForm/Admin/Admin.Master" %>
<%@ Import Namespace="Webebook.Security" %>
<script runat="server">
    protected override void OnInit(EventArgs e) {
        int user; if (!int.TryParse(Convert.ToString(Session["UserID"]),out user) || !ReadingAccess.IsActiveAdmin(user)) throw new HttpException(403,"Bạn không có quyền quản trị.");
        ViewStateUserKey=Session.SessionID;
        if(Session["ImportCSRF"]==null) Session["ImportCSRF"]=Guid.NewGuid().ToString("N");
        ReadingAccess.NoStore(Response); base.OnInit(e);
    }
</script>
<asp:Content ID="Head" ContentPlaceHolderID="head" runat="server">
    <link href="<%: ResolveUrl("~/Content/Styles/bulk-import.css") %>" rel="stylesheet" />
</asp:Content>
<asp:Content ID="Main" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="bulk-import" id="bulkImport" data-api="<%: ResolveUrl("~/Handlers/BulkImport.ashx") %>" data-token="<%: Session["ImportCSRF"] %>">
        <a id="importBack" class="import-back" href="SuaNoiDungSach.aspx">← Quản lý chương</a>
        <div class="import-heading"><div><p class="import-kicker">QUẢN LÝ NỘI DUNG</p><h1>Nhập truyện hàng loạt</h1><p id="importBook">Đang tải thông tin sách…</p></div><span class="import-badge">Giữ nguyên bản tác giả</span></div>
        <p id="importMessage" role="status" hidden></p>
        <section class="import-card" aria-labelledby="uploadTitle">
            <h2 id="uploadTitle">1. Tải bộ truyện</h2>
            <p id="formatHelp">ZIP theo thư mục chương hoặc TXT, DOCX, EPUB. Tối đa 500 MB một gói.</p>
            <details class="import-guide"><summary>Cách chuẩn bị file</summary><p>Truyện tranh: mỗi thư mục một chương, tên như “001 - Cuộc gặp gỡ”; ảnh đặt tên 001.jpg, 002.jpg… Truyện chữ: ZIP từng file TXT/DOCX, hoặc một DOCX/TXT có tiêu đề “Chương 1”, “Chương 2”. EPUB được đọc theo thứ tự nội dung; hãy kiểm tra các phần phụ trong bản xem trước.</p><p>Hệ thống không sửa văn phong, không tự chia chương theo độ dài. Chương chưa có số sẽ được đánh dấu để bạn bổ sung.</p></details>
            <div class="import-upload"><label for="importFile">Chọn bộ truyện<input id="importFile" type="file" accept=".zip,.txt,.docx,.epub" /></label><button id="analyzeImport" type="button" class="import-primary">Tải lên và phân tích</button></div>
            <progress id="uploadProgress" max="100" value="0" hidden aria-label="Tiến độ tải file"></progress>
            <div class="import-history"><label for="importHistory">Lượt nhập gần đây</label><select id="importHistory"><option value="">Chọn lượt nhập để tiếp tục…</option></select><button id="refreshImports" type="button">Làm mới</button></div>
        </section>
        <section id="importReview" class="import-card" aria-labelledby="reviewTitle" hidden>
            <div class="import-review-heading"><h2 id="reviewTitle">2. Kiểm tra và xác nhận</h2><span id="jobState" class="import-badge"></span></div>
            <p id="jobProgress" aria-live="polite"></p><progress id="jobBar" value="0" max="100" aria-label="Tiến độ xử lý"></progress>
            <ul id="importWarnings" class="import-warnings"></ul>
            <p>Chương đang có trên website được bỏ qua mặc định. Chọn “Cập nhật” chỉ khi bạn muốn thay thế nội dung chương đó.</p>
            <div class="import-tools"><label><input id="selectAllChapters" type="checkbox" /> Chọn tất cả</label><label>Đánh số từ <input id="startImportNumber" type="number" min="1" value="1" /></label><button id="numberChapters" type="button">Đánh số các chương được chọn</button></div>
            <div class="import-table-wrap"><table><thead><tr><th>Chọn</th><th>Số chương</th><th>Tên chương</th><th>Nội dung</th><th>Khi đã tồn tại</th><th>Trạng thái</th></tr></thead><tbody id="chapterRows"></tbody></table></div>
            <div class="import-actions"><button id="saveImportDraft" type="button">Lưu danh sách</button><button id="retryImport" type="button" hidden>Phân tích lại</button><button id="publishImport" type="button" class="import-primary">Xác nhận nhập và xuất bản</button></div>
            <p class="import-footnote">Bạn có thể rời trang và mở lại lượt nhập để theo dõi. Chương thành công được giữ lại; chương lỗi có thể chọn xử lý lại. Nội dung chỉ được đưa vào sách sau khi bạn xác nhận.</p>
        </section>
        <dialog id="chapterPreview"><div class="import-preview-heading"><h2 id="previewTitle">Xem trước chương</h2><button id="closePreview" type="button" aria-label="Đóng xem trước">×</button></div><pre id="previewText"></pre><div id="previewImages"><div class="import-preview-nav"><button id="prevPreviewPage" type="button">← Trang trước</button><span id="previewPageCount"></span><button id="nextPreviewPage" type="button">Trang sau →</button></div><img id="previewImage" alt="Trang truyện xem trước" /></div></dialog>
    </div>
    <script src="<%: ResolveUrl("~/Scripts/bulk-import.js") %>" defer></script>
</asp:Content>
