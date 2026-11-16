// Webebook/WebForm/User/User.Master.cs
using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web;
using System.Web.Security;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace Webebook.WebForm.User
{
    public partial class UserMaster : System.Web.UI.MasterPage
    {
        private readonly string connectionString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;
        private int userId = 0;
        // Biến userAvatarUrl không cần thiết là class member nếu chỉ dùng trong LoadUserInfo và SetAvatarImage
        // private string userAvatarUrl = "";

        protected void Page_Load(object sender, EventArgs e)
        {
            // --- BEGIN: Thêm Cache Control Headers ---
            Response.Cache.SetCacheability(HttpCacheability.NoCache);
            Response.Cache.SetNoStore();
            Response.Cache.SetExpires(DateTime.UtcNow.AddYears(-1));
          // Response.Cache.SetMustRevalidate(true);
            Response.Cache.SetNoTransforms();
            // --- END: Thêm Cache Control Headers ---

            // Kiểm tra xác thực và vai trò (Ưu tiên Session)
            if (Session["UserID"] == null || !int.TryParse(Session["UserID"].ToString(), out userId) || userId <= 0)
            {
                // Nếu Session không hợp lệ, đăng xuất hoàn toàn
                LogoutCurrentUser(false); // false vì không cần redirect từ đây

                // Chuyển về trang đăng nhập
                string returnUrl = HttpUtility.UrlEncode(Request.Url.PathAndQuery);
                Response.Redirect($"~/WebForm/VangLai/dangnhap.aspx?returnUrl={returnUrl}", true);
            }
            // Nếu đã xác thực (userId > 0), tiếp tục
            else
            {
                if (!IsPostBack)
                {
                    LoadUserInfo();
                    UpdateCartCount();
                }
                // Luôn cập nhật ảnh avatar
                SetAvatarImage();
            }
        }

        private void LoadUserInfo()
        {
            // userId đã được gán ở Page_Load
            if (userId <= 0) return;

            string tenHienThi = "Tài khoản";
            string avatarUrl = ResolveUrl("~/Images/default_avatar.png"); // Dùng biến local

            using (SqlConnection con = new SqlConnection(connectionString))
            {
                string query = "SELECT ISNULL(Ten, Username) AS TenHienThi, AnhNen FROM NguoiDung WHERE IDNguoiDung = @UserId";
                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@UserId", userId);
                    try
                    {
                        con.Open();
                        using (SqlDataReader reader = cmd.ExecuteReader())
                        {
                            if (reader.Read())
                            {
                                tenHienThi = reader["TenHienThi"]?.ToString() ?? "Tài khoản";
                                if (reader["AnhNen"] != DBNull.Value)
                                {
                                    byte[] avatarBytes = (byte[])reader["AnhNen"];
                                    if (avatarBytes.Length > 0)
                                    {
                                        string base64String = Convert.ToBase64String(avatarBytes);
                                        avatarUrl = "data:image/jpeg;base64," + base64String;
                                    }
                                }
                            }
                        }
                        // Lưu vào Session
                        Session["UsernameDisplay"] = tenHienThi;
                        Session["AvatarUrl"] = avatarUrl;
                    }
                    catch (Exception ex)
                    {
                        System.Diagnostics.Debug.WriteLine($"Lỗi tải thông tin người dùng (ID: {userId}): {ex.Message}");
                        tenHienThi = "Lỗi Tải";
                        avatarUrl = ResolveUrl("~/Images/default_avatar.png");
                        Session["UsernameDisplay"] = tenHienThi;
                        Session["AvatarUrl"] = avatarUrl;
                    }
                }
            }

            // Cập nhật UI
            if (lblUserNameDisplay != null)
            {
                lblUserNameDisplay.Text = HttpUtility.HtmlEncode(tenHienThi);
            }
            if (hlProfile != null)
            {
                hlProfile.ToolTip = $"Xem hồ sơ của {HttpUtility.HtmlEncode(tenHienThi)}";
            }
        }

        private void SetAvatarImage()
        {
            if (imgUserAvatar != null)
            {
                // Lấy URL avatar từ Session (đã được LoadUserInfo cập nhật)
                string avatarToSet = Session["AvatarUrl"] as string ?? ResolveUrl("~/Images/default_avatar.png");
                imgUserAvatar.ImageUrl = avatarToSet;
            }
        }

        public void UpdateCartCount()
        {
            // userId đã được gán ở Page_Load
            if (userId <= 0) return;

            int totalItems = 0;
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                string query = "SELECT ISNULL(SUM(SoLuong), 0) FROM GioHang WHERE IDNguoiDung = @UserId";
                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@UserId", userId);
                    try
                    {
                        con.Open();
                        object result = cmd.ExecuteScalar();
                        totalItems = result != DBNull.Value ? Convert.ToInt32(result) : 0;
                    }
                    catch (Exception ex)
                    {
                        System.Diagnostics.Debug.WriteLine($"Lỗi lấy số lượng giỏ hàng: {ex.Message}");
                        totalItems = 0;
                    }
                }
            }

            // Cập nhật badge
            if (lblCartCountBadge != null)
            {
                lblCartCountBadge.Text = totalItems > 0 ? totalItems.ToString() : "";
                lblCartCountBadge.Visible = totalItems > 0;
            }
            if (lblCartCountDropdown != null)
            {
                lblCartCountDropdown.Text = totalItems > 0 ? totalItems.ToString() : "";
                lblCartCountDropdown.Visible = totalItems > 0;
            }
        }

        protected void btnSearchUser_Click(object sender, EventArgs e)
        {
            string searchTerm = txtSearchUser.Text.Trim();
            if (string.IsNullOrEmpty(searchTerm) && txtSearchUserMobile != null)
            {
                searchTerm = txtSearchUserMobile.Text.Trim();
            }
            if (!string.IsNullOrEmpty(searchTerm))
            {
                // Chuyển đến trang tìm kiếm user, không kết thúc response ngay (false)
                Response.Redirect($"~/WebForm/User/timkiem_user.aspx?q={HttpUtility.UrlEncode(searchTerm)}", false);
                // Yêu cầu ASP.NET hoàn thành request hiện tại
                Context.ApplicationInstance.CompleteRequest();
            }
        }

        protected void lnkLogout_Click(object sender, EventArgs e)
        {
            LogoutCurrentUser(true); // true để redirect sau khi logout
        }

        // Hàm helper để đăng xuất, có thể gọi từ nhiều nơi
        private void LogoutCurrentUser(bool redirectAfterLogout)
        {
            Session.Clear();
            Session.Abandon();
            FormsAuthentication.SignOut();
            // Xóa cookie xác thực cũ (quan trọng)
            if (Request.Cookies[FormsAuthentication.FormsCookieName] != null)
            {
                HttpCookie myCookie = new HttpCookie(FormsAuthentication.FormsCookieName)
                {
                    Expires = DateTime.Now.AddDays(-1d) // Đặt thời gian hết hạn trong quá khứ
                };
                Response.Cookies.Add(myCookie);
            }

            if (redirectAfterLogout)
            {
                // Chuyển về trang đăng nhập và kết thúc response
                Response.Redirect("~/WebForm/VangLai/dangnhap.aspx", true);
            }
        }

        public void UpdateHeaderUserInfo()
        {
            // Đọc thông tin mới nhất từ Session (đã được trang con cập nhật)
            string tenHienThi = Session["UsernameDisplay"] as string ?? "Tài khoản";
            string avatarUrl = Session["AvatarUrl"] as string ?? ResolveUrl("~/Images/default-avatar.png");

            // Cập nhật các control trên Master Page
            if (lblUserNameDisplay != null)
            {
                lblUserNameDisplay.Text = HttpUtility.HtmlEncode(tenHienThi);
            }
            if (imgUserAvatar != null)
            {
                imgUserAvatar.ImageUrl = avatarUrl;
                // Có thể cập nhật cả AlternateText nếu muốn
                imgUserAvatar.AlternateText = $"Avatar của {HttpUtility.HtmlEncode(tenHienThi)}";
            }
            if (hlProfile != null)
            {
                hlProfile.ToolTip = $"Xem hồ sơ của {HttpUtility.HtmlEncode(tenHienThi)}";
            }
        }
    }
}
