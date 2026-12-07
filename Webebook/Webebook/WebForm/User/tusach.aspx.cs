using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;


namespace Webebook.WebForm.User
{
    public partial class tusach : System.Web.UI.Page
    {
        string connectionString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;
        int userId = 0;

        protected void Page_Load(object sender, EventArgs e)
        {
            // Kiểm tra đăng nhập
            if (Session["UserID"] == null || !int.TryParse(Session["UserID"].ToString(), out userId) || userId <= 0)
            {
                Response.Redirect(ResolveUrl("~/WebForm/VangLai/dangnhap.aspx") + "?returnUrl=" + Server.UrlEncode(Request.Url.PathAndQuery));
                return;
            }

            if (!IsPostBack)
            {
                LoadBookshelf();
                UpdateMasterCartCount();
            }
            lblMessage.Visible = false;
            int purchasedOrder;
            if (!IsPostBack && int.TryParse(Request.QueryString["purchasedOrder"], out purchasedOrder) && purchasedOrder > 0)
            {
                using (var con = new SqlConnection(connectionString))
                using (var cmd = new SqlCommand("SELECT COUNT(*) FROM DonHang WHERE IDDonHang=@OrderId AND IDNguoiDung=@UserId AND TrangThaiThanhToan='Completed'", con))
                {
                    cmd.Parameters.AddWithValue("@OrderId", purchasedOrder);
                    cmd.Parameters.AddWithValue("@UserId", userId);
                    con.Open();
                    if (Convert.ToInt32(cmd.ExecuteScalar()) == 1)
                    {
                        string detailUrl = ResolveUrl($"~/WebForm/User/chitietdonhang.aspx?IDDonHang={purchasedOrder}");
                        lblMessage.Text = $"Thanh toán thành công! Sách đã được mở khóa để <strong>đọc ngay trên web</strong> trong tủ sách, đồng thời đơn giao sách giấy <strong>#{purchasedOrder}</strong> đã được tạo. <a href='{detailUrl}' class='underline font-semibold ml-1'>Xem tiến độ giao sách</a>";
                        lblMessage.CssClass = "block mb-4 p-3 rounded-md border bg-green-50 border-green-300 text-green-800 text-sm";
                        lblMessage.Visible = true;
                    }
                }
            }
        }

        // Tải dữ liệu Tủ sách
        private void LoadBookshelf()
        {
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                string query = @"
                    SELECT
                        ts.IDSach,
                        s.TenSach,
                        ISNULL(s.TacGia, 'N/A') AS TacGia,
                        s.DuongDanBiaSach,
                        ts.ViTriDoc,
                        ISNULL(ChapCount.TotalChapters, 0) AS TotalChapters
                    FROM TuSach ts
                    JOIN Sach s ON ts.IDSach = s.IDSach
                    LEFT JOIN (
                        SELECT IDSach, COUNT(DISTINCT SoChuong) AS TotalChapters
                        FROM NoiDungSach
                        GROUP BY IDSach
                    ) AS ChapCount ON ts.IDSach = ChapCount.IDSach
                    WHERE ts.IDNguoiDung = @UserId AND ts.IDSach IN (
                        SELECT ct.IDSach FROM DonHang dh JOIN ChiTietDonHang ct ON ct.IDDonHang=dh.IDDonHang
                        WHERE dh.IDNguoiDung=@UserId AND dh.TrangThaiThanhToan='Completed')
                    ORDER BY ts.NgayThem DESC";

                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@UserId", userId);
                    try
                    {
                        con.Open();
                        SqlDataAdapter da = new SqlDataAdapter(cmd);
                        DataTable dt = new DataTable();
                        da.Fill(dt);

                        if (dt.Rows.Count > 0)
                        {
                            rptTuSach.DataSource = dt;
                            rptTuSach.DataBind();
                            pnlBookshelfGrid.Visible = true;
                            pnlEmptyBookshelf.Visible = false;
                        }
                        else
                        {
                            rptTuSach.DataSource = null;
                            rptTuSach.DataBind();
                            pnlBookshelfGrid.Visible = false;
                            pnlEmptyBookshelf.Visible = true;
                        }
                    }
                    catch (Exception ex)
                    {
                        ShowMessage("Lỗi khi tải tủ sách: " + ex.Message, true);
                        pnlBookshelfGrid.Visible = false;
                        pnlEmptyBookshelf.Visible = true;
                        System.Diagnostics.Debug.WriteLine("LoadBookshelf Error: " + ex.ToString());
                    }
                }
            }
        }

        // Xử lý binding dữ liệu cho mỗi item trong Repeater
        protected void rptTuSach_ItemDataBound(object sender, RepeaterItemEventArgs e)
        {
            if (e.Item.ItemType == ListItemType.Item || e.Item.ItemType == ListItemType.AlternatingItem)
            {
                DataRowView drv = e.Item.DataItem as DataRowView;
                if (drv != null)
                {
                    Literal litProgress = (Literal)e.Item.FindControl("litProgress");
                    HyperLink hlReadButton = (HyperLink)e.Item.FindControl("hlReadButton");
                    Literal litReadButtonText = (Literal)e.Item.FindControl("litReadButtonText");

                    if (litProgress == null || hlReadButton == null || litReadButtonText == null)
                    {
                        System.Diagnostics.Debug.WriteLine("Error finding controls in ItemTemplate for Repeater rptTuSach.");
                        return;
                    }

                    try
                    {
                        string idSach = drv["IDSach"].ToString();
                        object viTriDocObj = drv["ViTriDoc"];
                        int totalChapters = Convert.ToInt32(drv["TotalChapters"]);
                        string viTriDocStr = (viTriDocObj == DBNull.Value || viTriDocObj == null || string.IsNullOrWhiteSpace(viTriDocObj.ToString()) || viTriDocObj.ToString() == "0")
                                             ? null
                                             : viTriDocObj.ToString();

                        string progressText = "";
                        string buttonText = "Bắt đầu đọc";
                        string readUrl = ResolveUrl($"~/WebForm/User/docsach.aspx?IDSach={idSach}");
                        bool isButtonEnabled = true;

                        if (totalChapters == 0)
                        {
                            progressText = "Chưa có nội dung";
                            buttonText = "Chưa có nội dung";
                            isButtonEnabled = false;
                        }
                        else if (string.IsNullOrEmpty(viTriDocStr))
                        {
                            progressText = $"Chưa đọc / {totalChapters} chương";
                        }
                        else
                        {
                            progressText = $"Đã đọc đến chương {viTriDocStr} / {totalChapters} chương";
                            buttonText = $"Đọc tiếp (Chương {viTriDocStr})";
                            readUrl = ResolveUrl($"~/WebForm/User/docsach.aspx?IDSach={idSach}&SoChuong={viTriDocStr}");
                        }

                        litProgress.Text = progressText;
                        litReadButtonText.Text = buttonText;

                        if (isButtonEnabled)
                        {
                            hlReadButton.NavigateUrl = readUrl;
                            hlReadButton.Enabled = true;
                            if (hlReadButton.CssClass.Contains(" disabled"))
                                hlReadButton.CssClass = hlReadButton.CssClass.Replace(" disabled", "");
                        }
                        else
                        {
                            hlReadButton.NavigateUrl = "#";
                            hlReadButton.Enabled = false;
                            if (!hlReadButton.CssClass.Contains(" disabled"))
                                hlReadButton.CssClass += " disabled";
                        }
                    }
                    catch (Exception ex)
                    {
                        System.Diagnostics.Debug.WriteLine($"Error in rptTuSach_ItemDataBound for IDSach {drv["IDSach"]}: {ex.Message}");
                        litProgress.Text = "Lỗi hiển thị";
                        hlReadButton.Enabled = false;
                        hlReadButton.CssClass = "read-button disabled";
                        litReadButtonText.Text = "Lỗi";
                    }
                }
            }
        }

        // Hàm hiển thị thông báo
        private void ShowMessage(string message, bool isError)
        {
            lblMessage.Text = Server.HtmlEncode(message);
            lblMessage.CssClass = isError
                ? "block mb-4 p-3 rounded-md border bg-red-50 border-red-300 text-red-700 text-sm"
                : "block mb-4 p-3 rounded-md border bg-green-50 border-green-300 text-green-700 text-sm";
            lblMessage.Visible = true;
        }

        // Hàm cập nhật số lượng giỏ hàng trên Master Page
        private void UpdateMasterCartCount()
        {
            // Sử dụng đúng tên lớp Master Page là 'UserMaster'
            try
            {
                // *** SỬA ĐỔI Ở ĐÂY ***
                Webebook.WebForm.User.UserMaster master = Master as Webebook.WebForm.User.UserMaster;
                if (master != null)
                {
                    master.UpdateCartCount();
                }
            }
            catch (Exception ex)
            {
                System.Diagnostics.Debug.WriteLine($"Error accessing Master Page: {ex.Message}");
            }
        }
    }
}
