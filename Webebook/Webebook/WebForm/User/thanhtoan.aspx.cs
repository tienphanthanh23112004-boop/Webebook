using System;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.Globalization;
using System.Linq;
using System.Web;
using System.Web.UI;
using Webebook.Security;
using Webebook.Services;

namespace Webebook.WebForm.User
{
    public partial class thanhtoan : Page
    {
        protected List<CartItemViewModel> SelectedItems
        {
            get { return ViewState["SelectedItems"] as List<CartItemViewModel>; }
            set { ViewState["SelectedItems"] = value; }
        }
        public decimal GrandTotal
        {
            get { return ViewState["GrandTotal"] == null ? 0 : (decimal)ViewState["GrandTotal"]; }
            protected set { ViewState["GrandTotal"] = value; }
        }
        public bool IsBuyNowMode
        {
            get { return ViewState["IsBuyNowMode"] != null && (bool)ViewState["IsBuyNowMode"]; }
            protected set { ViewState["IsBuyNowMode"] = value; }
        }

        protected override void OnInit(EventArgs e)
        {
            ViewStateUserKey = Session.SessionID;
            ReadingAccess.NoStore(Response);
            if (Session["UserID"] == null)
                Response.Redirect("~/WebForm/VangLai/dangnhap.aspx?returnUrl=" + Server.UrlEncode(Request.RawUrl), true);
            base.OnInit(e);
        }

        protected void Page_Load(object sender, EventArgs e)
        {
            if (IsPostBack) return;
            string token = Guid.NewGuid().ToString("N");
            ViewState["CheckoutToken"] = token;
            Session["Checkout:" + token] = true;
            try
            {
                int bookId;
                IsBuyNowMode = int.TryParse(Request.QueryString["buyNowId"], out bookId) && bookId > 0;
                var cartIds = Session["SelectedCartItems"] as List<int>;
                if (!IsBuyNowMode && (cartIds == null || cartIds.Count == 0 || cartIds.Count > 50))
                    throw new InvalidOperationException("Vui lòng chọn sách trong giỏ hàng trước khi thanh toán.");
                SelectedItems = new List<CartItemViewModel>();
                using (var con = new SqlConnection(ReadingAccess.ConnectionString))
                using (var cmd = con.CreateCommand())
                {
                    if (IsBuyNowMode)
                    {
                        cmd.CommandText = "SELECT 0 IDGioHang,s.IDSach,s.TenSach,s.GiaSach,s.SoLuongTon,1 SoLuong FROM Sach s WHERE s.IDSach=@BookId";
                        cmd.Parameters.AddWithValue("@BookId", bookId);
                    }
                    else
                    {
                        string ids = string.Join(",", cartIds.Select((id, index) => "@Cart" + index));
                        cmd.CommandText = "SELECT gh.IDGioHang,s.IDSach,s.TenSach,s.GiaSach,s.SoLuongTon,gh.SoLuong FROM GioHang gh JOIN Sach s ON s.IDSach=gh.IDSach WHERE gh.IDNguoiDung=@UserId AND gh.IDGioHang IN (" + ids + ")";
                        cmd.Parameters.AddWithValue("@UserId", Convert.ToInt32(Session["UserID"]));
                        for (int index = 0; index < cartIds.Count; index++) cmd.Parameters.AddWithValue("@Cart" + index, cartIds[index]);
                    }
                    con.Open();
                    using (var reader = cmd.ExecuteReader())
                    {
                        while (reader.Read()) SelectedItems.Add(new CartItemViewModel
                        {
                            IDGioHang = Convert.ToInt32(reader["IDGioHang"]), IDSach = Convert.ToInt32(reader["IDSach"]),
                            TenSach = Convert.ToString(reader["TenSach"]), DonGia = Convert.ToDecimal(reader["GiaSach"]),
                            SoLuong = Convert.ToInt32(reader["SoLuong"]), SoLuongTon = Convert.ToInt32(reader["SoLuongTon"])
                        });
                    }
                }
                // Assign back after list mutation so WebForms persists the complete snapshot.
                SelectedItems = SelectedItems.ToList();
                GrandTotal = SelectedItems.Sum(i => i.ThanhTien);
                rptSelectedItems.DataSource = SelectedItems;
                rptSelectedItems.DataBind();
                if (SelectedItems.Count == 0 || (!IsBuyNowMode && SelectedItems.Count != cartIds.Count))
                    throw new InvalidOperationException("Sách đã thay đổi hoặc không còn trong giỏ hàng. Vui lòng chọn lại.");
                pnlOrderSummary.Visible = true;
                if (SelectedItems.Any(i => i.SoLuongTon < 1))
                    throw new InvalidOperationException("Có sách đã hết số lượng. Vui lòng quay lại giỏ hàng; chưa có giao dịch nào được thực hiện.");
                if (SelectedItems.Any(i => i.SoLuong != 1))
                    throw new InvalidOperationException("Mỗi sách chỉ mua một bản kèm quyền đọc cá nhân cho tài khoản.");
                if (!CheckoutService.DemoEnabled)
                    throw new InvalidOperationException("Thanh toán tự động hiện chưa khả dụng. Vui lòng thử lại sau.");
                PrefillDeliveryInfo(Convert.ToInt32(Session["UserID"]));
                pnlDeliveryInfo.Visible = true;
                pnlPaymentMethods.Visible = true;
                btnXacNhan.Enabled = true;
            }
            catch (InvalidOperationException ex) { ShowMessage(ex.Message, true); }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("Load checkout failed: {0}", ex);
                ShowMessage("Không thể tải thông tin thanh toán. Vui lòng thử lại sau.", true);
            }
        }

        protected void btnXacNhan_Click(object sender, EventArgs e)
        {
            string token = ViewState["CheckoutToken"] as string;
            if (string.IsNullOrEmpty(token) || Session["Checkout:" + token] == null)
            {
                ShowMessage("Yêu cầu đã được xử lý hoặc hết hạn. Vui lòng mở tủ sách hoặc tải lại trang.", true);
                return;
            }
            if (!new[] { "Bank", "Card", "EWallet" }.Contains(rblPaymentMethod.SelectedValue)) { ShowMessage("Vui lòng chọn phương thức thanh toán.", true); return; }
            int orderId;
            try
            {
                var snapshot = SelectedItems;
                if (snapshot == null) throw new InvalidOperationException("Phiên thanh toán đã hết hạn. Vui lòng chọn lại sách.");
                var delivery = new DeliveryInfo
                {
                    RecipientName = txtTenNguoiNhan.Text,
                    Phone = txtSoDienThoaiNhan.Text,
                    Address = txtDiaChiGiaoHang.Text,
                    Note = txtGhiChuGiaoHang.Text,
                    SaveAsDefault = chkSaveDefaultAddress.Checked
                };
                var cartIds = IsBuyNowMode ? null : snapshot.Select(i => i.IDGioHang).ToList();
                orderId = CheckoutService.CompleteDemoPurchase(Convert.ToInt32(Session["UserID"]),
                    snapshot.Select(i => new PurchaseItem { BookId=i.IDSach, Quantity=i.SoLuong, ExpectedPrice=i.DonGia }).ToList(), GrandTotal, cartIds, rblPaymentMethod.SelectedValue, ViewState["OfferCode"] as string, delivery);
            }
            catch (InvalidOperationException ex) { ShowMessage(ex.Message, true, keepConfirmEnabled: true); return; }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("Checkout failed: {0}", ex);
                ShowMessage("Chưa xác nhận được kết quả giao dịch. Vui lòng kiểm tra tủ sách hoặc lịch sử mua hàng trước khi thử lại.", true);
                return;
            }
            // The purchase has already committed. A UI refresh failure must not be reported as a failed purchase.
            Session.Remove("Checkout:" + token);
            if (!IsBuyNowMode) Session.Remove("SelectedCartItems");
            try { if (Master is UserMaster master) master.UpdateCartCount(); }
            catch (Exception ex) { System.Diagnostics.Trace.TraceError("Refresh cart badge after purchase failed: {0}", ex); }
            Response.Redirect("~/WebForm/User/tusach.aspx?purchasedOrder=" + orderId, false);
            Context.ApplicationInstance.CompleteRequest();
        }

        protected void ApplyOffer(object sender, EventArgs e)
        {
            try {
                if (SelectedItems == null || SelectedItems.Count == 0) throw new InvalidOperationException("Phiên thanh toán đã hết hạn.");
                string code = Request.Form["offerCode"] ?? "";
                decimal gross = SelectedItems.Sum(i => i.ThanhTien);
                decimal discount = LibraryOffers.Discount(gross, code);
                GrandTotal = gross - discount;
                ViewState["OfferCode"] = code.Trim();
                ViewState["OfferDiscount"] = discount;
                rptSelectedItems.DataSource = SelectedItems; rptSelectedItems.DataBind();
                ShowMessage(discount > 0 ? "Đã áp dụng ưu đãi." : "Đã gỡ ưu đãi.", false);
                btnXacNhan.Enabled = CheckoutService.DemoEnabled && SelectedItems.All(i => i.SoLuongTon > 0);
            } catch (InvalidOperationException ex) { ShowMessage(ex.Message, true); }
        }
        private void PrefillDeliveryInfo(int userId)
        {
            using (var con = new SqlConnection(ReadingAccess.ConnectionString))
            using (var cmd = new SqlCommand("SELECT Ten, Username, DienThoai, DiaChi FROM NguoiDung WHERE IDNguoiDung = @UserId", con))
            {
                cmd.Parameters.AddWithValue("@UserId", userId);
                con.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    if (reader.Read())
                    {
                        string name = Convert.ToString(reader["Ten"]);
                        if (string.IsNullOrWhiteSpace(name)) name = Convert.ToString(reader["Username"]);
                        txtTenNguoiNhan.Text = name ?? string.Empty;
                        txtSoDienThoaiNhan.Text = reader["DienThoai"] == DBNull.Value ? string.Empty : Convert.ToString(reader["DienThoai"]);
                        txtDiaChiGiaoHang.Text = reader["DiaChi"] == DBNull.Value ? string.Empty : Convert.ToString(reader["DiaChi"]);
                    }
                }
            }
        }

        private void ShowMessage(string message, bool error, bool keepConfirmEnabled = false)
        {
            lblMessage.Text = HttpUtility.HtmlEncode(message);
            lblMessage.CssClass = "block mb-6 p-4 rounded-lg border text-sm " + (error ? "bg-red-50 border-red-200 text-red-800" : "bg-green-50 border-green-200 text-green-800");
            lblMessage.Visible = true;
            if (error && !keepConfirmEnabled) btnXacNhan.Enabled = false;
        }
        protected string FormatCurrency(object value)
        {
            return Convert.ToDecimal(value).ToString("N0", CultureInfo.GetCultureInfo("vi-VN")) + " VNĐ";
        }
    }
    [Serializable]
    public class CartItemViewModel
    {
        public int IDGioHang { get; set; }
        public int IDSach { get; set; }
        public string TenSach { get; set; }
        public int SoLuong { get; set; }
        public int SoLuongTon { get; set; }
        public decimal DonGia { get; set; }
        public decimal ThanhTien { get { return DonGia * SoLuong; } }
    }
}
