using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Diagnostics;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace Webebook.WebForm.Admin
{
    public partial class QuanLyNhapSach : System.Web.UI.Page
    {
        readonly string connectionString =
            ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                if (Master is Admin master)
                {
                    master.SetPageTitle("Quản Lý Nhập Sách");
                }
                LoadDanhSachSach();
                BindLichSuNhap();
                BindTonKho();
            }
        }

        #region Load data

        private void LoadDanhSachSach()
        {
            ddlSach.Items.Clear();
            ddlSach.Items.Add(new ListItem("-- Chọn sách --", string.Empty));
            using (var con = new SqlConnection(connectionString))
            {
                const string query = "SELECT IDSach, TenSach FROM Sach ORDER BY TenSach";
                using (var cmd = new SqlCommand(query, con))
                {
                    try
                    {
                        con.Open();
                        using (SqlDataReader reader = cmd.ExecuteReader())
                        {
                            while (reader.Read())
                            {
                                string display = string.Format("[{0}] {1}",
                                    reader["IDSach"], reader["TenSach"]);
                                ddlSach.Items.Add(new ListItem(display, reader["IDSach"].ToString()));
                            }
                        }
                    }
                    catch (Exception ex)
                    {
                        LogError("LoadDanhSachSach: " + ex);
                        ShowMessage("Lỗi tải danh sách sách.", true);
                    }
                }
            }
        }

        private void BindLichSuNhap()
        {
            const string query = @"
                SELECT TOP 200
                       ns.IDPhieuNhap,
                       ns.NgayNhap,
                       s.IDSach,
                       s.TenSach,
                       ct.SoLuong,
                       ct.DonGiaNhap,
                       (ct.SoLuong * ct.DonGiaNhap) AS TongTien,
                       ns.NhaCungCap,
                       s.SoLuongTon AS TonHienTai
                  FROM dbo.NhapSach ns
                  JOIN dbo.ChiTietNhapSach ct ON ct.IDPhieuNhap = ns.IDPhieuNhap
                  JOIN dbo.Sach s ON s.IDSach = ct.IDSach
                 ORDER BY ns.NgayNhap DESC, ns.IDPhieuNhap DESC;";

            DataTable dt = GetData(query);
            GridViewNhap.DataSource = dt;
            GridViewNhap.DataBind();
        }

        private void BindTonKho()
        {
            const string query = @"
                SELECT IDSach, TenSach, TacGia, TonHienTai, TongDaNhap, TongDaBan
                  FROM dbo.vw_TonKhoSach
                 ORDER BY TonHienTai ASC, TenSach ASC;";

            DataTable dt = GetData(query);
            GridViewTonKho.DataSource = dt;
            GridViewTonKho.DataBind();
        }

        #endregion

        #region Events

        protected void btnNhap_Click(object sender, EventArgs e)
        {
            Page.Validate("NhapSachGroup");
            if (!Page.IsValid) return;

            if (!int.TryParse(ddlSach.SelectedValue, out int idSach) || idSach <= 0)
            {
                ShowMessage("Vui lòng chọn sách hợp lệ.", true);
                return;
            }

            if (!int.TryParse(txtSoLuong.Text.Trim(), out int soLuong) || soLuong <= 0)
            {
                ShowMessage("Số lượng nhập phải là số nguyên dương.", true);
                return;
            }

            decimal donGia = 0;
            decimal.TryParse(txtDonGia.Text.Trim(), out donGia);
            if (donGia < 0) donGia = 0;

            int idNguoiDung = GetCurrentAdminId();
            if (idNguoiDung <= 0)
            {
                ShowMessage("Phiên đăng nhập không hợp lệ, vui lòng đăng nhập lại.", true);
                return;
            }

            string nhaCungCap = txtNhaCungCap.Text.Trim();
            string ghiChu = txtGhiChu.Text.Trim();

            using (var con = new SqlConnection(connectionString))
            {
                con.Open();
                using (SqlTransaction tx = con.BeginTransaction())
                {
                    try
                    {
                        int idPhieuNhap;
                        const string insertHeader = @"
                            INSERT INTO dbo.NhapSach (IDNguoiDung, NgayNhap, NhaCungCap, TongTien, GhiChu)
                            VALUES (@IDNguoiDung, GETDATE(), @NhaCungCap, @TongTien, @GhiChu);
                            SELECT CAST(SCOPE_IDENTITY() AS INT);";
                        using (var cmd = new SqlCommand(insertHeader, con, tx))
                        {
                            cmd.Parameters.AddWithValue("@IDNguoiDung", idNguoiDung);
                            cmd.Parameters.AddWithValue("@NhaCungCap",
                                string.IsNullOrEmpty(nhaCungCap) ? (object)DBNull.Value : nhaCungCap);
                            cmd.Parameters.AddWithValue("@TongTien", soLuong * donGia);
                            cmd.Parameters.AddWithValue("@GhiChu",
                                string.IsNullOrEmpty(ghiChu) ? (object)DBNull.Value : ghiChu);
                            idPhieuNhap = (int)cmd.ExecuteScalar();
                        }

                        // Trigger AFTER INSERT sẽ tự cập nhật Sach.SoLuongTon
                        const string insertDetail = @"
                            INSERT INTO dbo.ChiTietNhapSach (IDPhieuNhap, IDSach, SoLuong, DonGiaNhap)
                            VALUES (@IDPhieuNhap, @IDSach, @SoLuong, @DonGia);";
                        using (var cmd = new SqlCommand(insertDetail, con, tx))
                        {
                            cmd.Parameters.AddWithValue("@IDPhieuNhap", idPhieuNhap);
                            cmd.Parameters.AddWithValue("@IDSach", idSach);
                            cmd.Parameters.AddWithValue("@SoLuong", soLuong);
                            cmd.Parameters.AddWithValue("@DonGia", donGia);
                            cmd.ExecuteNonQuery();
                        }

                        tx.Commit();
                        ShowMessage(string.Format(
                            "Đã nhập {0:N0} cuốn cho sách [{1}]. Tồn kho đã được cộng tự động.",
                            soLuong, ddlSach.SelectedItem.Text), false);
                        ResetForm();
                        BindLichSuNhap();
                        BindTonKho();
                    }
                    catch (Exception ex)
                    {
                        try { tx.Rollback(); } catch { }
                        LogError("btnNhap_Click: " + ex);
                        ShowMessage("Lỗi khi lưu phiếu nhập: " + ex.Message, true);
                    }
                }
            }
        }

        protected void btnLamMoi_Click(object sender, EventArgs e)
        {
            ResetForm();
            ShowMessage("Đã làm mới biểu mẫu.", false);
        }

        protected void GridViewNhap_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            GridViewNhap.PageIndex = e.NewPageIndex;
            BindLichSuNhap();
        }

        protected void GridViewTonKho_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            GridViewTonKho.PageIndex = e.NewPageIndex;
            BindTonKho();
        }

        protected void GridViewTonKho_RowDataBound(object sender, GridViewRowEventArgs e)
        {
            if (e.Row.RowType != DataControlRowType.DataRow) return;
            var lbl = e.Row.FindControl("lblTonHienTai") as Label;
            if (lbl == null) return;
            int ton = 0;
            int.TryParse(lbl.Text, out ton);
            if (ton <= 0)
            {
                lbl.Text = "<span class='inline-flex items-center px-2 py-0.5 rounded text-xs font-bold bg-red-100 text-red-700 border border-red-200'>HẾT HÀNG</span>";
            }
            else if (ton < 10)
            {
                lbl.Text = "<span class='inline-flex items-center px-2 py-0.5 rounded text-xs font-semibold bg-amber-100 text-amber-700 border border-amber-200'>" + ton + " (sắp hết)</span>";
            }
            else
            {
                lbl.Text = "<span class='inline-flex items-center px-2 py-0.5 rounded text-xs font-semibold bg-emerald-100 text-emerald-700 border border-emerald-200'>" + ton + "</span>";
            }
        }

        #endregion

        #region Helpers

        private void ResetForm()
        {
            ddlSach.ClearSelection();
            txtSoLuong.Text = string.Empty;
            txtDonGia.Text = "0";
            txtNhaCungCap.Text = string.Empty;
            txtGhiChu.Text = string.Empty;
        }

        private int GetCurrentAdminId()
        {
            if (Session["UserID"] != null &&
                int.TryParse(Session["UserID"].ToString(), out int id))
            {
                return id;
            }
            return 0;
        }

        private DataTable GetData(string query, params SqlParameter[] parameters)
        {
            DataTable dt = new DataTable();
            try
            {
                using (var con = new SqlConnection(connectionString))
                using (var cmd = new SqlCommand(query, con))
                {
                    if (parameters != null) cmd.Parameters.AddRange(parameters);
                    con.Open();
                    new SqlDataAdapter(cmd).Fill(dt);
                }
            }
            catch (Exception ex)
            {
                LogError("GetData: " + ex);
                ShowMessage("Lỗi truy vấn dữ liệu.", true);
                return null;
            }
            return dt;
        }

        private void ShowMessage(string message, bool isError)
        {
            if (lblMessage == null) return;
            lblMessage.Text = HttpUtility.HtmlEncode(message);
            string baseCss = "block w-full p-4 mb-6 text-sm rounded-lg border ";
            lblMessage.CssClass = baseCss + (isError
                ? "bg-red-50 border-red-300 text-red-800"
                : "bg-green-50 border-green-300 text-green-800");
            lblMessage.Visible = true;
        }

        private void LogError(string err) { Debug.WriteLine(err); }

        #endregion
    }
}
