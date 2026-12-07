<%@ Control Language="C#" %>
<%@ Import Namespace="System.Data.SqlClient" %>
<%@ Import Namespace="Webebook.Security" %>
<script runat="server">
    private int BookId, Chapter;
    protected void Page_Load(object sender, EventArgs e) {
        int.TryParse(Request.QueryString["IDSach"], out BookId);
        int.TryParse(Request.QueryString["SoChuong"], out Chapter);
        Visible = Session["UserID"] != null && BookId > 0 && Chapter > 0 && ReadingAccess.CanRead(Convert.ToInt32(Session["UserID"]), BookId);
        if (!Visible || IsPostBack) return;
        using (var con = new SqlConnection(ReadingAccess.ConnectionString))
        using (var cmd = new SqlCommand("SELECT NoiDung FROM GhiChuDocSach WHERE IDNguoiDung=@User AND IDSach=@Book AND SoChuong=@Chapter", con)) {
            cmd.Parameters.AddWithValue("@User", Convert.ToInt32(Session["UserID"])); cmd.Parameters.AddWithValue("@Book", BookId); cmd.Parameters.AddWithValue("@Chapter", Chapter);
            con.Open(); NoteText.Text = Convert.ToString(cmd.ExecuteScalar());
        }
    }
    protected void SaveNote(object sender, EventArgs e) {
        if (!Visible || Session["UserID"] == null || !ReadingAccess.CanRead(Convert.ToInt32(Session["UserID"]), BookId)) throw new HttpException(403, "Không có quyền đọc sách.");
        if (NoteText.Text.Length > 5000) { NoteStatus.Text = "Ghi chú tối đa 5.000 ký tự."; return; }
        using (var con = new SqlConnection(ReadingAccess.ConnectionString))
        using (var cmd = new SqlCommand(@"SET XACT_ABORT ON; BEGIN TRAN;
            DELETE FROM GhiChuDocSach WITH (UPDLOCK,HOLDLOCK) WHERE IDNguoiDung=@User AND IDSach=@Book AND SoChuong=@Chapter;
            IF LEN(@Text)>0 INSERT INTO GhiChuDocSach(IDNguoiDung,IDSach,SoChuong,NoiDung,NgayCapNhat) VALUES(@User,@Book,@Chapter,@Text,GETDATE());
            COMMIT;", con)) {
            cmd.Parameters.AddWithValue("@User", Convert.ToInt32(Session["UserID"])); cmd.Parameters.AddWithValue("@Book", BookId); cmd.Parameters.AddWithValue("@Chapter", Chapter); cmd.Parameters.AddWithValue("@Text", NoteText.Text.Trim());
            con.Open(); cmd.ExecuteNonQuery(); NoteStatus.Text = "Đã lưu ghi chú riêng của bạn.";
        }
    }
</script>
<section class="bg-white border rounded-lg p-5 my-6" aria-label="Ghi chú cá nhân">
    <h2 class="text-lg font-bold mb-2">Ghi chú cá nhân cho chương này</h2>
    <p class="text-sm text-gray-500 mb-3">Chỉ bạn xem được ghi chú. Xóa nội dung rồi lưu để gỡ ghi chú.</p>
    <asp:TextBox ID="NoteText" runat="server" TextMode="MultiLine" Rows="4" MaxLength="5000" CssClass="w-full border rounded p-3 text-gray-900 bg-white" aria-label="Nội dung ghi chú" />
    <asp:Button runat="server" Text="Lưu ghi chú" OnClick="SaveNote" CausesValidation="false" CssClass="mt-3 px-4 py-2 bg-blue-700 text-white rounded cursor-pointer" />
    <asp:Label ID="NoteStatus" runat="server" CssClass="block text-sm mt-2" role="status" />
</section>
