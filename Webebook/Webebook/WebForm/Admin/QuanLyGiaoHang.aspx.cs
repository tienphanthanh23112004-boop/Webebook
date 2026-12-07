using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Text;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webebook.Services;

namespace Webebook.WebForm.Admin
{
    public partial class QuanLyGiaoHang : Page
    {
        private readonly string connectionString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;

        private string FilterStatus
        {
            get { return ViewState["FilterDeliveryStatus"] as string ?? string.Empty; }
            set { ViewState["FilterDeliveryStatus"] = value; }
        }

        private string FilterKeyword
        {
            get { return ViewState["FilterDeliveryKeyword"] as string ?? string.Empty; }
            set { ViewState["FilterDeliveryKeyword"] = value; }
        }

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                if (Master is Admin master)
                {
                    master.SetPageTitle("Quản Lý Giao Sách");
                }
                LoadSummaryCounts();
                BindGrid();
            }
        }

        private void LoadSummaryCounts()
        {
            using (var con = new SqlConnection(connectionString))
            using (var cmd = new SqlCommand(@"SELECT
                SUM(CASE WHEN ISNULL(TrangThaiThanhToan, '') NOT IN ('Cancelled', 'Failed') AND ISNULL(TrangThaiGiaoHang, 'Pending') = 'Pending' THEN 1 ELSE 0 END) AS PendingCount,
                SUM(CASE WHEN ISNULL(TrangThaiThanhToan, '') NOT IN ('Cancelled', 'Failed') AND ISNULL(TrangThaiGiaoHang, 'Pending') = 'Packing' THEN 1 ELSE 0 END) AS PackingCount,
                SUM(CASE WHEN ISNULL(TrangThaiThanhToan, '') NOT IN ('Cancelled', 'Failed') AND ISNULL(TrangThaiGiaoHang, 'Pending') = 'Shipping' THEN 1 ELSE 0 END) AS ShippingCount,
                SUM(CASE WHEN ISNULL(TrangThaiThanhToan, '') NOT IN ('Cancelled', 'Failed') AND ISNULL(TrangThaiGiaoHang, 'Pending') = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredCount
                FROM DonHang", con))
            {
                con.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    if (reader.Read())
                    {
                        litCountPending.Text = reader["PendingCount"] == DBNull.Value ? "0" : Convert.ToInt32(reader["PendingCount"]).ToString("N0");
                        litCountPacking.Text = reader["PackingCount"] == DBNull.Value ? "0" : Convert.ToInt32(reader["PackingCount"]).ToString("N0");
                        litCountShipping.Text = reader["ShippingCount"] == DBNull.Value ? "0" : Convert.ToInt32(reader["ShippingCount"]).ToString("N0");
                        litCountDelivered.Text = reader["DeliveredCount"] == DBNull.Value ? "0" : Convert.ToInt32(reader["DeliveredCount"]).ToString("N0");
                    }
                }
            }
        }

        private void BindGrid()
        {
            var dt = new DataTable();
            using (var con = new SqlConnection(connectionString))
            {
                var sql = new StringBuilder(@"SELECT
                        dh.IDDonHang, dh.NgayDat, dh.SoTien, dh.TrangThaiThanhToan,
                        ISNULL(nd.Ten, nd.Username) AS TenTaiKhoan,
                        dh.TenNguoiNhan, dh.SoDienThoaiNhan, dh.DiaChiGiaoHang, dh.GhiChuGiaoHang,
                        CASE
                            WHEN ISNULL(dh.TrangThaiThanhToan, '') IN ('Cancelled', 'Failed') THEN 'Cancelled'
                            ELSE ISNULL(dh.TrangThaiGiaoHang, 'Pending')
                        END AS TrangThaiGiaoHang,
                        dh.DonViVanChuyen, dh.MaVanDon, dh.NgayCapNhatGiaoHang, dh.NgayGiaoThanhCong,
                        ISNULL(ct.SoSach, 0) AS SoSach
                    FROM DonHang dh
                    LEFT JOIN NguoiDung nd ON nd.IDNguoiDung = dh.IDNguoiDung
                    LEFT JOIN (SELECT IDDonHang, COUNT(*) AS SoSach FROM ChiTietDonHang GROUP BY IDDonHang) ct ON ct.IDDonHang = dh.IDDonHang
                    WHERE 1 = 1 ");

                var parameters = new List<SqlParameter>();
                if (!string.IsNullOrEmpty(FilterStatus))
                {
                    if (FilterStatus == OrderDeliveryHelper.StatusCancelled)
                    {
                        sql.Append(" AND (ISNULL(dh.TrangThaiGiaoHang, 'Pending') = 'Cancelled' OR ISNULL(dh.TrangThaiThanhToan, '') IN ('Cancelled', 'Failed')) ");
                    }
                    else
                    {
                        sql.Append(" AND ISNULL(dh.TrangThaiThanhToan, '') NOT IN ('Cancelled', 'Failed') AND ISNULL(dh.TrangThaiGiaoHang, 'Pending') = @DeliveryStatus ");
                        parameters.Add(new SqlParameter("@DeliveryStatus", SqlDbType.NVarChar, 50) { Value = FilterStatus });
                    }
                }
                if (!string.IsNullOrEmpty(FilterKeyword))
                {
                    sql.Append(@" AND (CAST(dh.IDDonHang AS NVARCHAR(20)) LIKE @Keyword
                                    OR ISNULL(dh.TenNguoiNhan, '') LIKE @Keyword
                                    OR ISNULL(dh.SoDienThoaiNhan, '') LIKE @Keyword
                                    OR ISNULL(dh.DiaChiGiaoHang, '') LIKE @Keyword
                                    OR ISNULL(dh.MaVanDon, '') LIKE @Keyword
                                    OR ISNULL(nd.Username, '') LIKE @Keyword) ");
                    parameters.Add(new SqlParameter("@Keyword", SqlDbType.NVarChar, 200) { Value = "%" + FilterKeyword + "%" });
                }

                sql.Append(" ORDER BY dh.NgayDat DESC ");
                using (var cmd = new SqlCommand(sql.ToString(), con))
                {
                    cmd.Parameters.AddRange(parameters.ToArray());
                    con.Open();
                    var da = new SqlDataAdapter(cmd);
                    da.Fill(dt);
                }
            }

            gvDelivery.DataSource = dt;
            gvDelivery.DataBind();
        }

        protected void Filter_Changed(object sender, EventArgs e)
        {
            FilterStatus = ddlFilterDeliveryStatus.SelectedValue;
            FilterKeyword = txtSearch.Text.Trim();
            gvDelivery.PageIndex = 0;
            gvDelivery.EditIndex = -1;
            BindGrid();
        }

        protected void btnSearch_Click(object sender, EventArgs e)
        {
            FilterStatus = ddlFilterDeliveryStatus.SelectedValue;
            FilterKeyword = txtSearch.Text.Trim();
            gvDelivery.PageIndex = 0;
            gvDelivery.EditIndex = -1;
            BindGrid();
        }

        protected void btnReset_Click(object sender, EventArgs e)
        {
            ddlFilterDeliveryStatus.SelectedIndex = 0;
            txtSearch.Text = string.Empty;
            FilterStatus = string.Empty;
            FilterKeyword = string.Empty;
            gvDelivery.PageIndex = 0;
            gvDelivery.EditIndex = -1;
            BindGrid();
        }

        protected void gvDelivery_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvDelivery.PageIndex = e.NewPageIndex;
            gvDelivery.EditIndex = -1;
            BindGrid();
        }

        protected void gvDelivery_RowDataBound(object sender, GridViewRowEventArgs e)
        {
            if (e.Row.RowType == DataControlRowType.DataRow && (e.Row.RowState & DataControlRowState.Edit) > 0)
            {
                var drv = e.Row.DataItem as DataRowView;
                if (drv == null) return;

                var ddlStatus = e.Row.FindControl("ddlEditDeliveryStatus") as DropDownList;
                if (ddlStatus != null)
                {
                    string status = OrderDeliveryHelper.NormalizeStatus(Convert.ToString(drv["TrangThaiGiaoHang"]));
                    if (ddlStatus.Items.FindByValue(status) != null) ddlStatus.SelectedValue = status;
                }

                var ddlCarrier = e.Row.FindControl("ddlEditCarrier") as DropDownList;
                if (ddlCarrier != null)
                {
                    ddlCarrier.Items.Clear();
                    ddlCarrier.Items.Add(new ListItem("-- Chưa chọn --", string.Empty));
                    foreach (string carrier in OrderDeliveryHelper.AvailableCarriers)
                    {
                        ddlCarrier.Items.Add(new ListItem(carrier, carrier));
                    }
                    string currentCarrier = drv["DonViVanChuyen"] == DBNull.Value ? string.Empty : Convert.ToString(drv["DonViVanChuyen"]);
                    if (!string.IsNullOrEmpty(currentCarrier) && ddlCarrier.Items.FindByValue(currentCarrier) == null)
                    {
                        ddlCarrier.Items.Add(new ListItem(currentCarrier, currentCarrier));
                    }
                    ddlCarrier.SelectedValue = currentCarrier;
                }
            }
        }

        protected void gvDelivery_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            pnlMessage.Visible = false;
            if (e.CommandName == "EditDelivery")
            {
                int rowIndex;
                if (int.TryParse(Convert.ToString(e.CommandArgument), out rowIndex) && rowIndex >= 0 && rowIndex < gvDelivery.Rows.Count)
                {
                    gvDelivery.EditIndex = rowIndex;
                    BindGrid();
                }
                return;
            }
            if (e.CommandName == "CancelDelivery")
            {
                gvDelivery.EditIndex = -1;
                BindGrid();
                return;
            }
            if (e.CommandName == "QuickAdvance")
            {
                int orderId;
                if (!int.TryParse(Convert.ToString(e.CommandArgument), out orderId) || orderId <= 0)
                {
                    ShowMessage("ID đơn hàng không hợp lệ.", true);
                    return;
                }
                AdvanceOrderDelivery(orderId);
                LoadSummaryCounts();
                BindGrid();
                return;
            }
            if (e.CommandName == "SaveDelivery")
            {
                int orderId;
                if (!int.TryParse(Convert.ToString(e.CommandArgument), out orderId) || orderId <= 0)
                {
                    ShowMessage("ID đơn hàng không hợp lệ.", true);
                    return;
                }
                GridViewRow row = null;
                if (e.CommandSource is Control ctl)
                {
                    Control parent = ctl.NamingContainer;
                    while (parent != null && !(parent is GridViewRow)) parent = parent.NamingContainer;
                    row = parent as GridViewRow;
                }
                if (row == null)
                {
                    ShowMessage("Không tìm thấy dòng cần cập nhật.", true);
                    return;
                }
                var ddlStatus = row.FindControl("ddlEditDeliveryStatus") as DropDownList;
                var ddlCarrier = row.FindControl("ddlEditCarrier") as DropDownList;
                var txtTracking = row.FindControl("txtEditTracking") as TextBox;

                string status = ddlStatus != null ? ddlStatus.SelectedValue : OrderDeliveryHelper.StatusPending;
                string carrier = ddlCarrier != null ? ddlCarrier.SelectedValue : string.Empty;
                string tracking = txtTracking != null ? txtTracking.Text.Trim() : string.Empty;

                SaveOrderDeliveryRow(orderId, status, carrier, tracking);
                gvDelivery.EditIndex = -1;
                LoadSummaryCounts();
                BindGrid();
            }
        }

        private void AdvanceOrderDelivery(int orderId)
        {
            using (var con = new SqlConnection(connectionString))
            {
                con.Open();
                string currentStatus = null;
                string paymentStatus = null;
                using (var getCmd = new SqlCommand("SELECT ISNULL(TrangThaiGiaoHang, 'Pending') AS TrangThaiGiaoHang, TrangThaiThanhToan FROM DonHang WHERE IDDonHang = @IDDonHang", con))
                {
                    getCmd.Parameters.AddWithValue("@IDDonHang", orderId);
                    using (var r = getCmd.ExecuteReader())
                    {
                        if (!r.Read())
                        {
                            ShowMessage($"Không tìm thấy đơn hàng #{orderId}.", true);
                            return;
                        }
                        currentStatus = OrderDeliveryHelper.NormalizeStatus(Convert.ToString(r["TrangThaiGiaoHang"]));
                        paymentStatus = Convert.ToString(r["TrangThaiThanhToan"]);
                    }
                }
                if (paymentStatus.Equals("Cancelled", StringComparison.OrdinalIgnoreCase) || paymentStatus.Equals("Failed", StringComparison.OrdinalIgnoreCase))
                {
                    ShowMessage($"Đơn #{orderId} đã hủy/thất bại thanh toán nên không thể chuyển tiếp giao sách.", true);
                    return;
                }
                string nextStatus;
                switch (currentStatus)
                {
                    case OrderDeliveryHelper.StatusPending:
                        nextStatus = OrderDeliveryHelper.StatusPacking;
                        break;
                    case OrderDeliveryHelper.StatusPacking:
                        nextStatus = OrderDeliveryHelper.StatusShipping;
                        break;
                    case OrderDeliveryHelper.StatusShipping:
                        nextStatus = OrderDeliveryHelper.StatusDelivered;
                        break;
                    default:
                        ShowMessage($"Đơn #{orderId} hiện ở trạng thái '{OrderDeliveryHelper.GetStatusText(currentStatus)}'.", true);
                        return;
                }

                using (var updateCmd = new SqlCommand(@"UPDATE DonHang
                    SET TrangThaiGiaoHang = @NextStatus,
                        NgayCapNhatGiaoHang = GETDATE(),
                        NgayGiaoThanhCong = CASE WHEN @NextStatus = 'Delivered' THEN ISNULL(NgayGiaoThanhCong, GETDATE()) ELSE NgayGiaoThanhCong END
                    WHERE IDDonHang = @IDDonHang", con))
                {
                    updateCmd.Parameters.AddWithValue("@NextStatus", nextStatus);
                    updateCmd.Parameters.AddWithValue("@IDDonHang", orderId);
                    updateCmd.ExecuteNonQuery();
                }
                ShowMessage($"Đã chuyển đơn #{orderId} sang trạng thái: {OrderDeliveryHelper.GetStatusText(nextStatus)}.", false);
            }
        }

        private void SaveOrderDeliveryRow(int orderId, string status, string carrier, string tracking)
        {
            if (!OrderDeliveryHelper.IsValidStatus(status))
            {
                ShowMessage("Trạng thái giao sách không hợp lệ.", true);
                return;
            }

            using (var con = new SqlConnection(connectionString))
            {
                con.Open();
                string currentStatus;
                string paymentStatus;
                using (var read = new SqlCommand(@"SELECT ISNULL(TrangThaiGiaoHang, 'Pending'), ISNULL(TrangThaiThanhToan, '')
                    FROM DonHang WHERE IDDonHang = @IDDonHang", con))
                {
                    read.Parameters.Add("@IDDonHang", SqlDbType.Int).Value = orderId;
                    using (var reader = read.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            ShowMessage($"Không tìm thấy đơn hàng #{orderId}.", true);
                            return;
                        }
                        currentStatus = OrderDeliveryHelper.NormalizeStatus(Convert.ToString(reader[0]));
                        paymentStatus = Convert.ToString(reader[1]);
                    }
                }

                bool paid = paymentStatus.Equals("Completed", StringComparison.OrdinalIgnoreCase) ||
                            paymentStatus.Equals("Paid", StringComparison.OrdinalIgnoreCase);
                if (status != OrderDeliveryHelper.StatusCancelled && !paid)
                {
                    ShowMessage($"Đơn #{orderId} chưa thanh toán nên chưa thể cập nhật giao sách.", true);
                    return;
                }

                bool validTransition = status == OrderDeliveryHelper.StatusCancelled ||
                    (status == OrderDeliveryHelper.StatusPending) ||
                    (status == OrderDeliveryHelper.StatusPacking &&
                        (currentStatus == OrderDeliveryHelper.StatusPending || currentStatus == OrderDeliveryHelper.StatusPacking)) ||
                    (status == OrderDeliveryHelper.StatusShipping &&
                        (currentStatus == OrderDeliveryHelper.StatusPacking || currentStatus == OrderDeliveryHelper.StatusShipping)) ||
                    (status == OrderDeliveryHelper.StatusDelivered &&
                        (currentStatus == OrderDeliveryHelper.StatusShipping || currentStatus == OrderDeliveryHelper.StatusDelivered));
                if (!validTransition)
                {
                    ShowMessage($"Không thể chuyển trạng thái từ '{OrderDeliveryHelper.GetStatusText(currentStatus)}' sang '{OrderDeliveryHelper.GetStatusText(status)}'.", true);
                    return;
                }

                using (var cmd = new SqlCommand(@"UPDATE DonHang
                    SET TrangThaiGiaoHang = @Status,
                        DonViVanChuyen = @Carrier,
                        MaVanDon = @Tracking,
                        NgayCapNhatGiaoHang = GETDATE(),
                        NgayGiaoThanhCong = CASE WHEN @Status = 'Delivered' THEN ISNULL(NgayGiaoThanhCong, GETDATE()) ELSE NULL END
                    WHERE IDDonHang = @IDDonHang", con))
                {
                    cmd.Parameters.Add("@Status", SqlDbType.NVarChar, 50).Value = status;
                    cmd.Parameters.Add("@Carrier", SqlDbType.NVarChar, 100).Value = string.IsNullOrWhiteSpace(carrier) ? (object)DBNull.Value : carrier.Trim();
                    cmd.Parameters.Add("@Tracking", SqlDbType.NVarChar, 100).Value = string.IsNullOrWhiteSpace(tracking) ? (object)DBNull.Value : tracking.Trim();
                    cmd.Parameters.Add("@IDDonHang", SqlDbType.Int).Value = orderId;
                    int updated = cmd.ExecuteNonQuery();
                    if (updated > 0)
                        ShowMessage($"Đã cập nhật giao sách cho đơn #{orderId} ({OrderDeliveryHelper.GetStatusText(status)}).", false);
                    else
                        ShowMessage($"Không tìm thấy đơn hàng #{orderId}.", true);
                }
            }
        }

        private void ShowMessage(string message, bool isError)
        {
            lblMessage.Text = HttpUtility.HtmlEncode(message);
            pnlMessage.CssClass = isError
                ? "mb-6 p-4 rounded-md border bg-red-50 border-red-300 text-red-800 text-sm"
                : "mb-6 p-4 rounded-md border bg-green-50 border-green-300 text-green-800 text-sm";
            pnlMessage.Visible = true;
        }

        protected string FormatOrFallback(object val, object fallback)
        {
            string s = val == null || val == DBNull.Value ? string.Empty : val.ToString().Trim();
            if (!string.IsNullOrEmpty(s)) return HttpUtility.HtmlEncode(s);
            string fb = fallback == null || fallback == DBNull.Value ? string.Empty : fallback.ToString().Trim();
            return HttpUtility.HtmlEncode(fb);
        }

        protected string FormatNote(object noteObj)
        {
            string note = noteObj == null || noteObj == DBNull.Value ? string.Empty : noteObj.ToString().Trim();
            return string.IsNullOrEmpty(note) ? string.Empty : "Ghi chú: " + HttpUtility.HtmlEncode(note);
        }

        protected string FormatUpdatedAt(object updatedObj, object deliveredObj)
        {
            if (deliveredObj != null && deliveredObj != DBNull.Value)
                return "Giao xong: " + Convert.ToDateTime(deliveredObj).ToString("dd/MM/yyyy HH:mm");
            if (updatedObj != null && updatedObj != DBNull.Value)
                return "Cập nhật: " + Convert.ToDateTime(updatedObj).ToString("dd/MM/yyyy HH:mm");
            return "Chưa cập nhật";
        }

        protected string RenderPaymentBadge(object paymentObj)
        {
            string status = paymentObj == null || paymentObj == DBNull.Value ? string.Empty : paymentObj.ToString();
            switch (status.ToLowerInvariant())
            {
                case "completed":
                case "paid":
                    return "<span class='inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold bg-green-100 text-green-800'>Đã thanh toán</span>";
                case "pending":
                    return "<span class='inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold bg-yellow-100 text-yellow-800'>Chờ thanh toán</span>";
                case "cancelled":
                case "failed":
                    return "<span class='inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold bg-red-100 text-red-800'>Đã hủy / Lỗi</span>";
                default:
                    return HttpUtility.HtmlEncode(status);
            }
        }

        protected string RenderDeliveryBadge(object deliveryObj, object paymentObj)
        {
            string pay = paymentObj == null || paymentObj == DBNull.Value ? string.Empty : paymentObj.ToString();
            string status = OrderDeliveryHelper.NormalizeStatus(deliveryObj == null || deliveryObj == DBNull.Value ? null : deliveryObj.ToString());
            if (pay.Equals("Cancelled", StringComparison.OrdinalIgnoreCase) || pay.Equals("Failed", StringComparison.OrdinalIgnoreCase))
                status = OrderDeliveryHelper.StatusCancelled;
            return $"<span class='{OrderDeliveryHelper.GetBadgeCssClass(status)}'><i class='{OrderDeliveryHelper.GetStatusIconClass(status)} mr-1'></i>{HttpUtility.HtmlEncode(OrderDeliveryHelper.GetStatusText(status))}</span>";
        }

        protected bool CanQuickAdvance(object deliveryObj, object paymentObj)
        {
            string pay = paymentObj == null || paymentObj == DBNull.Value ? string.Empty : paymentObj.ToString();
            if (!pay.Equals("Completed", StringComparison.OrdinalIgnoreCase) && !pay.Equals("Paid", StringComparison.OrdinalIgnoreCase))
                return false;
            string status = OrderDeliveryHelper.NormalizeStatus(deliveryObj == null || deliveryObj == DBNull.Value ? null : deliveryObj.ToString());
            return status == OrderDeliveryHelper.StatusPending || status == OrderDeliveryHelper.StatusPacking || status == OrderDeliveryHelper.StatusShipping;
        }

        protected string GetQuickAdvanceLabel(object deliveryObj)
        {
            string status = OrderDeliveryHelper.NormalizeStatus(deliveryObj == null || deliveryObj == DBNull.Value ? null : deliveryObj.ToString());
            switch (status)
            {
                case OrderDeliveryHelper.StatusPending:
                    return "<i class='fas fa-box-open mr-1'></i>Đóng gói";
                case OrderDeliveryHelper.StatusPacking:
                    return "<i class='fas fa-shipping-fast mr-1'></i>Giao sách";
                case OrderDeliveryHelper.StatusShipping:
                    return "<i class='fas fa-check mr-1'></i>Đã giao";
                default:
                    return string.Empty;
            }
        }
    }
}
