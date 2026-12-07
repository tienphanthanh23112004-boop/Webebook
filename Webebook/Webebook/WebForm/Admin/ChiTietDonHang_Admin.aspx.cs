using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web.UI;
using System.Web.UI.WebControls; // Needed for Panel
using Webebook.Services;

namespace Webebook.WebForm.Admin
{
    public partial class ChiTietDonHang_Admin : System.Web.UI.Page
    {
        // Store connection string as a readonly field
        private readonly string connectionString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                if (Master is Admin master)
                {
                    master.SetPageTitle("Chi Tiết Đơn Hàng");
                }
                BindCarrierOptions();
                LoadOrderDetails();
            }
        }

        private void LoadOrderDetails()
        {
            string idDonHang = Request.QueryString["IDDonHang"];
            if (string.IsNullOrEmpty(idDonHang))
            {
                ShowMessage("Không tìm thấy ID đơn hàng được chỉ định.", isError: true);
                // Optionally hide the details sections if ID is missing
                // detailsPanel.Visible = false; // Assuming you wrap details in panels
                return;
            }

            using (SqlConnection con = new SqlConnection(connectionString))
            {
                try
                {
                    con.Open();

                    // --- Load General Order Information ---
                    string query = @"SELECT
                                        dh.IDDonHang,
                                        ISNULL(nd.Ten, nd.Username) AS TenNguoiDung,
                                        dh.NgayDat,
                                        dh.SoTien,
                                        dh.PhuongThucThanhToan,
                                        dh.TrangThaiThanhToan,
                                        dh.TenNguoiNhan,
                                        dh.SoDienThoaiNhan,
                                        dh.DiaChiGiaoHang,
                                        dh.GhiChuGiaoHang,
                                        dh.TrangThaiGiaoHang,
                                        dh.DonViVanChuyen,
                                        dh.MaVanDon,
                                        dh.NgayCapNhatGiaoHang,
                                        dh.NgayGiaoThanhCong
                                    FROM DonHang dh
                                    LEFT JOIN NguoiDung nd ON dh.IDNguoiDung = nd.IDNguoiDung
                                    WHERE dh.IDDonHang = @IDDonHang";

                    bool orderFound = false;
                    using (SqlCommand cmd = new SqlCommand(query, con))
                    {
                        cmd.Parameters.AddWithValue("@IDDonHang", idDonHang);
                        using (SqlDataReader reader = cmd.ExecuteReader())
                        {
                            if (reader.Read())
                            {
                                orderFound = true;
                                lblIDDonHang.Text = reader["IDDonHang"].ToString();
                                lblNguoiDat.Text = Server.HtmlEncode(reader["TenNguoiDung"].ToString()); // Encode user input
                                lblNgayDat.Text = Convert.ToDateTime(reader["NgayDat"]).ToString("dd/MM/yyyy HH:mm");
                                lblTongTien.Text = Convert.ToDecimal(reader["SoTien"]).ToString("N0") + " VNĐ";
                                lblPhuongThuc.Text = Server.HtmlEncode(reader["PhuongThucThanhToan"].ToString());

                                string trangThai = reader["TrangThaiThanhToan"].ToString();
                                lblTrangThai.Text = Server.HtmlEncode(trangThai);
                                SetStatusLabelStyle(trangThai); // Set the CSS class based on status

                                string trangThaiGiao = OrderDeliveryHelper.NormalizeStatus(reader["TrangThaiGiaoHang"] == DBNull.Value ? null : reader["TrangThaiGiaoHang"].ToString());
                                if (trangThai.Equals("Cancelled", StringComparison.OrdinalIgnoreCase) || trangThai.Equals("Failed", StringComparison.OrdinalIgnoreCase))
                                {
                                    trangThaiGiao = OrderDeliveryHelper.StatusCancelled;
                                }
                                ltrTrangThaiGiaoHangBadge.Text = $"<span class='{OrderDeliveryHelper.GetBadgeCssClass(trangThaiGiao)}'><i class='{OrderDeliveryHelper.GetStatusIconClass(trangThaiGiao)} mr-1'></i>{Server.HtmlEncode(OrderDeliveryHelper.GetStatusText(trangThaiGiao))}</span>";
                                if (ddlTrangThaiGiaoHang.Items.FindByValue(trangThaiGiao) != null)
                                    ddlTrangThaiGiaoHang.SelectedValue = trangThaiGiao;

                                string carrier = reader["DonViVanChuyen"] == DBNull.Value ? string.Empty : reader["DonViVanChuyen"].ToString();
                                if (!string.IsNullOrEmpty(carrier) && ddlDonViVanChuyen.Items.FindByValue(carrier) == null)
                                    ddlDonViVanChuyen.Items.Add(new ListItem(carrier, carrier));
                                ddlDonViVanChuyen.SelectedValue = string.IsNullOrEmpty(carrier) ? string.Empty : carrier;

                                txtMaVanDon.Text = reader["MaVanDon"] == DBNull.Value ? string.Empty : reader["MaVanDon"].ToString();
                                txtTenNguoiNhan.Text = reader["TenNguoiNhan"] == DBNull.Value ? string.Empty : reader["TenNguoiNhan"].ToString();
                                txtSoDienThoaiNhan.Text = reader["SoDienThoaiNhan"] == DBNull.Value ? string.Empty : reader["SoDienThoaiNhan"].ToString();
                                txtDiaChiGiaoHang.Text = reader["DiaChiGiaoHang"] == DBNull.Value ? string.Empty : reader["DiaChiGiaoHang"].ToString();
                                txtGhiChuGiaoHang.Text = reader["GhiChuGiaoHang"] == DBNull.Value ? string.Empty : reader["GhiChuGiaoHang"].ToString();

                                string timeline = reader["NgayCapNhatGiaoHang"] == DBNull.Value ? "Chưa cập nhật" : "Cập nhật: " + Convert.ToDateTime(reader["NgayCapNhatGiaoHang"]).ToString("dd/MM/yyyy HH:mm");
                                if (reader["NgayGiaoThanhCong"] != DBNull.Value)
                                    timeline += " · Giao xong: " + Convert.ToDateTime(reader["NgayGiaoThanhCong"]).ToString("dd/MM/yyyy HH:mm");
                                lblMocThoiGianGiao.Text = timeline;
                            }
                        }
                    }

                    if (!orderFound)
                    {
                        ShowMessage($"Không tìm thấy đơn hàng với ID: {idDonHang}.", isError: true);
                        return; // Stop further processing if order not found
                    }


                    // --- Load Order Item Details ---
                    // Optional: Calculate total price per item in SQL for simplicity
                    string detailQuery = @"SELECT
                                            ctdh.IDSach,
                                            s.TenSach,
                                            ctdh.SoLuong,
                                            ctdh.Gia
                                            --, (ctdh.SoLuong * ctdh.Gia) AS ThanhTien -- Optional: Calculate in SQL
                                           FROM ChiTietDonHang ctdh
                                           JOIN Sach s ON ctdh.IDSach = s.IDSach
                                           WHERE ctdh.IDDonHang = @IDDonHang";
                    using (SqlCommand detailCmd = new SqlCommand(detailQuery, con))
                    {
                        detailCmd.Parameters.AddWithValue("@IDDonHang", idDonHang);
                        SqlDataAdapter da = new SqlDataAdapter(detailCmd);
                        DataTable dt = new DataTable();
                        da.Fill(dt);

                        // Optional: Calculate ThanhTien in C# if not done in SQL
                        // if (!dt.Columns.Contains("ThanhTien")) {
                        //    dt.Columns.Add("ThanhTien", typeof(decimal));
                        //    foreach (DataRow row in dt.Rows) {
                        //        row["ThanhTien"] = Convert.ToInt32(row["SoLuong"]) * Convert.ToDecimal(row["Gia"]);
                        //    }
                        // }


                        gvChiTiet.DataSource = dt;
                        gvChiTiet.DataBind();
                    }
                }
                catch (SqlException sqlEx) // More specific exception
                {
                    // Log the full exception details (sqlEx.ToString()) using a logging library
                    ShowMessage("Lỗi cơ sở dữ liệu khi tải chi tiết đơn hàng. Vui lòng thử lại sau.", isError: true);
                }
                catch (Exception ex) // Catch other potential exceptions
                {
                    // Log the full exception details (ex.ToString()) using a logging library
                    ShowMessage("Đã xảy ra lỗi không mong muốn. Vui lòng thử lại sau.", isError: true);
                }
            } // SqlConnection is automatically disposed here
        }

        private void BindCarrierOptions()
        {
            ddlDonViVanChuyen.Items.Clear();
            ddlDonViVanChuyen.Items.Add(new ListItem("-- Chưa chọn đơn vị --", string.Empty));
            foreach (string carrier in OrderDeliveryHelper.AvailableCarriers)
            {
                ddlDonViVanChuyen.Items.Add(new ListItem(carrier, carrier));
            }
        }

        protected void btnSaveDelivery_Click(object sender, EventArgs e)
        {
            int idDonHang;
            if (!int.TryParse(Request.QueryString["IDDonHang"], out idDonHang) || idDonHang <= 0)
            {
                ShowMessage("Không tìm thấy ID đơn hàng hợp lệ.", isError: true);
                return;
            }

            string newStatus = ddlTrangThaiGiaoHang.SelectedValue;
            if (!OrderDeliveryHelper.IsValidStatus(newStatus))
            {
                ShowMessage("Trạng thái giao sách không hợp lệ.", isError: true);
                return;
            }

            string carrier = (ddlDonViVanChuyen.SelectedValue ?? string.Empty).Trim();
            string trackingCode = (txtMaVanDon.Text ?? string.Empty).Trim();
            string recipient = (txtTenNguoiNhan.Text ?? string.Empty).Trim();
            string phone = (txtSoDienThoaiNhan.Text ?? string.Empty).Trim();
            string address = (txtDiaChiGiaoHang.Text ?? string.Empty).Trim();
            string note = (txtGhiChuGiaoHang.Text ?? string.Empty).Trim();

            try
            {
                if (newStatus == OrderDeliveryHelper.StatusPacking ||
                    newStatus == OrderDeliveryHelper.StatusShipping ||
                    newStatus == OrderDeliveryHelper.StatusDelivered ||
                    !string.IsNullOrEmpty(recipient) || !string.IsNullOrEmpty(phone) || !string.IsNullOrEmpty(address))
                {
                    DeliveryInfo validated = OrderDeliveryHelper.ValidateAndNormalize(new DeliveryInfo
                    {
                        RecipientName = recipient,
                        Phone = phone,
                        Address = address,
                        Note = note
                    });
                    recipient = validated.RecipientName;
                    phone = validated.Phone;
                    address = validated.Address;
                    note = validated.Note ?? string.Empty;
                }

                using (SqlConnection con = new SqlConnection(connectionString))
                using (SqlCommand cmd = new SqlCommand(@"UPDATE DonHang
                    SET TrangThaiGiaoHang = @TrangThaiGiaoHang,
                        DonViVanChuyen = @DonViVanChuyen,
                        MaVanDon = @MaVanDon,
                        TenNguoiNhan = @TenNguoiNhan,
                        SoDienThoaiNhan = @SoDienThoaiNhan,
                        DiaChiGiaoHang = @DiaChiGiaoHang,
                        GhiChuGiaoHang = @GhiChuGiaoHang,
                        NgayCapNhatGiaoHang = GETDATE(),
                        NgayGiaoThanhCong = CASE
                            WHEN @TrangThaiGiaoHang = 'Delivered' THEN ISNULL(NgayGiaoThanhCong, GETDATE())
                            ELSE NULL
                        END
                    WHERE IDDonHang = @IDDonHang", con))
                {
                    cmd.Parameters.AddWithValue("@TrangThaiGiaoHang", newStatus);
                    cmd.Parameters.AddWithValue("@DonViVanChuyen", string.IsNullOrEmpty(carrier) ? (object)DBNull.Value : carrier);
                    cmd.Parameters.AddWithValue("@MaVanDon", string.IsNullOrEmpty(trackingCode) ? (object)DBNull.Value : trackingCode);
                    cmd.Parameters.AddWithValue("@TenNguoiNhan", string.IsNullOrEmpty(recipient) ? (object)DBNull.Value : recipient);
                    cmd.Parameters.AddWithValue("@SoDienThoaiNhan", string.IsNullOrEmpty(phone) ? (object)DBNull.Value : phone);
                    cmd.Parameters.AddWithValue("@DiaChiGiaoHang", string.IsNullOrEmpty(address) ? (object)DBNull.Value : address);
                    cmd.Parameters.AddWithValue("@GhiChuGiaoHang", string.IsNullOrEmpty(note) ? (object)DBNull.Value : note);
                    cmd.Parameters.AddWithValue("@IDDonHang", idDonHang);
                    con.Open();
                    int rows = cmd.ExecuteNonQuery();
                    if (rows > 0)
                    {
                        LoadOrderDetails();
                        ShowMessage($"Đã cập nhật thông tin giao sách cho đơn #{idDonHang} ({OrderDeliveryHelper.GetStatusText(newStatus)}).", isError: false);
                    }
                    else
                    {
                        ShowMessage($"Không tìm thấy đơn hàng #{idDonHang}.", isError: true);
                    }
                }
            }
            catch (InvalidOperationException ex)
            {
                ShowMessage(ex.Message, isError: true);
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError($"Save delivery error (Order {idDonHang}): {ex}");
                ShowMessage("Lỗi khi cập nhật thông tin giao sách.", isError: true);
            }
        }

        /// <summary>
        /// Sets the visual style of the status label based on the status text.
        /// </summary>
        /// <param name="status">The order payment status string.</param>
        private void SetStatusLabelStyle(string status)
        {
            string baseCss = "text-base px-3 py-1 rounded-full font-semibold inline-block align-middle"; // Base style from ASPX
            string statusCss = "";

            // Normalize status for comparison (optional, but good practice)
            string normalizedStatus = status.Trim().ToLowerInvariant();

            // Determine CSS based on status value
            switch (normalizedStatus)
            {
                case "đã thanh toán": // Example: Vietnamese status
                case "completed":
                case "paid":
                case "thành công": // Example
                    statusCss = "bg-green-100 text-green-800";
                    break;

                case "chờ thanh toán": // Example: Vietnamese status
                case "pending":
                case "unpaid":
                case "đang xử lý": // Example
                    statusCss = "bg-yellow-100 text-yellow-800";
                    break;

                case "đã hủy": // Example: Vietnamese status
                case "cancelled":
                case "failed":
                case "thất bại": // Example
                    statusCss = "bg-red-100 text-red-800";
                    break;

                default: // Unknown or other statuses
                    statusCss = "bg-gray-100 text-gray-800";
                    break;
            }

            lblTrangThai.CssClass = $"{baseCss} {statusCss}";
        }

        /// <summary>
        /// Displays a message to the user in the designated panel.
        /// </summary>
        /// <param name="message">The text to display.</param>
        /// <param name="isError">True for error messages (red style), false for success/info (green/blue style).</param>
        private void ShowMessage(string message, bool isError)
        {
            pnlMessage.Visible = true;
            lblMessageText.Text = Server.HtmlEncode(message); // Encode message

            if (isError)
            {
                pnlMessage.CssClass = "mb-6 p-4 border border-red-300 bg-red-100 text-red-700 rounded-md flex items-center";
                lblMessageIcon.CssClass = "fas fa-exclamation-circle icon-prefix"; // Error icon
            }
            else
            {
                // Example for success message - you might need another color like blue for info
                pnlMessage.CssClass = "mb-6 p-4 border border-green-300 bg-green-100 text-green-700 rounded-md flex items-center";
                lblMessageIcon.CssClass = "fas fa-check-circle icon-prefix"; // Success icon
            }
        }
    }
}