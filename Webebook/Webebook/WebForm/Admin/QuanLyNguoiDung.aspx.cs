using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Text;
using System.Web;
using System.Web.Script.Services;
using System.Web.Services;
using System.Web.UI;
using System.Web.UI.WebControls;

namespace Webebook.WebForm.Admin
{
    public partial class QuanLyNguoiDung : System.Web.UI.Page
    {
        // Connection string from web.config
        string connectionString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;
        // Constant for the 'deleted' status
        private const string DeletedStatus = "Deleted";

        protected void Page_Load(object sender, EventArgs e)
        {
            EnsureScriptManagerIsEnabled();

            if (!IsPostBack)
            {
                // Set page title via Master Page method
                if (Master is Admin master)
                {
                    master.SetPageTitle("Quản Lý Người Dùng");
                }

                // Display messages from redirects
                if (!string.IsNullOrEmpty(Request.QueryString["message"]))
                {
                    HandleQueryStringMessage(Request.QueryString["message"]);
                }

                // Bind the GridView on initial page load
                BindGrid();
            }
        }

        // Helper to ensure PageMethods are enabled
        private void EnsureScriptManagerIsEnabled()
        {
            ScriptManager scriptManager = ScriptManager.GetCurrent(this.Page);
            if (scriptManager != null && !scriptManager.EnablePageMethods)
            {
                scriptManager.EnablePageMethods = true;
                System.Diagnostics.Debug.WriteLine("Info: PageMethods enabled on existing ScriptManager.");
            }
            // Consider throwing an error if scriptManager is null and PageMethods/UpdatePanels are used.
        }

        // Handle messages passed via QueryString
        private void HandleQueryStringMessage(string messageKey)
        {
            switch (messageKey)
            {
                case "addusersuccess":
                    DisplayMessage("Thêm người dùng mới thành công!", MessageType.Success);
                    break;
                // Add more cases if needed
                default:
                    DisplayMessage("Thao tác thành công.", MessageType.Success); // Generic success
                    break;
            }
        }

        // Enum for message types
        private enum MessageType { Success, Error, Warning, Info }

        // Displays a message in the main page alert area
        private void DisplayMessage(string messageText, MessageType type = MessageType.Info)
        {
            // Hide all panels first
            pnlMessageArea.Visible = true; // Make container visible
            successAlert.Visible = false;
            errorAlert.Visible = false;
            warningAlert.Visible = false;
            infoAlert.Visible = false;

            switch (type)
            {
                case MessageType.Success:
                    litSuccessMessage.Text = messageText;
                    successAlert.Visible = true;
                    break;
                case MessageType.Error:
                    litErrorMessage.Text = messageText;
                    errorAlert.Visible = true;
                    break;
                case MessageType.Warning:
                    litWarningMessage.Text = messageText;
                    warningAlert.Visible = true;
                    break;
                case MessageType.Info:
                default:
                    litInfoMessage.Text = messageText;
                    infoAlert.Visible = true;
                    break;
            }
        }

        // Displays a message inside the modal popup's alert area
        private void DisplayModalMessage(string messageText, MessageType type = MessageType.Error)
        {
            // Hide all modal panels first
            pnlModalMessageArea.Visible = true; // Make container visible
            modalSuccessAlert.Visible = false;
            modalErrorAlert.Visible = false;
            modalWarningAlert.Visible = false;
            // info panel if added

            switch (type)
            {
                case MessageType.Success:
                    litModalSuccessMessage.Text = messageText;
                    modalSuccessAlert.Visible = true;
                    break;
                case MessageType.Error:
                    litModalErrorMessage.Text = messageText;
                    modalErrorAlert.Visible = true;
                    break;
                case MessageType.Warning:
                    litModalWarningMessage.Text = messageText;
                    modalWarningAlert.Visible = true;
                    break;
                    // case MessageType.Info: ...
            }
            UpdatePanelModal.Update(); // Refresh the UpdatePanel containing the modal alerts
        }


        // Binds data to the GridView, applying filters
        private void BindGrid()
        {
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                StringBuilder queryBuilder = new StringBuilder("SELECT IDNguoiDung, Username, Email, Ten, DienThoai, VaiTro, ISNULL(TrangThai, 'Active') AS TrangThai FROM NguoiDung");
                List<string> conditions = new List<string>();
                SqlCommand cmd = new SqlCommand();

                // Role Filter
                if (!string.IsNullOrEmpty(ddlFilterRole.SelectedValue))
                {
                    conditions.Add("VaiTro = @VaiTro");
                    cmd.Parameters.AddWithValue("@VaiTro", Convert.ToInt32(ddlFilterRole.SelectedValue));
                }

                // Status Filter
                string selectedStatus = ddlFilterStatus.SelectedValue;
                if (!string.IsNullOrEmpty(selectedStatus))
                {
                    if (selectedStatus.Equals("All", StringComparison.OrdinalIgnoreCase))
                    { /* No condition needed */ }
                    else if (selectedStatus.Equals("ActiveOrLocked", StringComparison.OrdinalIgnoreCase))
                    {
                        conditions.Add("ISNULL(TrangThai, 'Active') <> @DeletedStatus");
                        cmd.Parameters.AddWithValue("@DeletedStatus", DeletedStatus);
                    }
                    else // Specific status (Active, Locked, Deleted)
                    {
                        conditions.Add("ISNULL(TrangThai, 'Active') = @TrangThai");
                        cmd.Parameters.AddWithValue("@TrangThai", selectedStatus);
                    }
                }
                else // Default behavior (should match 'ActiveOrLocked')
                {
                    conditions.Add("ISNULL(TrangThai, 'Active') <> @DeletedStatusDefault"); // Use different param name to avoid conflict
                    cmd.Parameters.AddWithValue("@DeletedStatusDefault", DeletedStatus);
                }

                // Append WHERE clause
                if (conditions.Count > 0)
                {
                    queryBuilder.Append(" WHERE ").Append(string.Join(" AND ", conditions));
                }

                queryBuilder.Append(" ORDER BY VaiTro ASC, IDNguoiDung DESC");

                cmd.CommandText = queryBuilder.ToString();
                cmd.Connection = con;

                try
                {
                    con.Open();
                    SqlDataAdapter da = new SqlDataAdapter(cmd);
                    DataTable dt = new DataTable();
                    da.Fill(dt);
                    GridViewNguoiDung.DataSource = dt;
                    GridViewNguoiDung.DataBind();
                }
                catch (Exception ex)
                {
                    DisplayMessage("Lỗi tải danh sách người dùng: " + ex.Message, MessageType.Error);
                    GridViewNguoiDung.DataSource = null;
                    GridViewNguoiDung.DataBind();
                    System.Diagnostics.Debug.WriteLine($"BindGrid Error: {ex}");
                }
            }
        }

        // --- Event Handlers ---

        protected void btnFilter_Click(object sender, EventArgs e)
        {
            GridViewNguoiDung.PageIndex = 0;
            BindGrid();
            pnlMessageArea.Visible = false; // Hide previous messages
        }

        protected void btnClearFilter_Click(object sender, EventArgs e)
        {
            ddlFilterRole.SelectedIndex = 0;
            ddlFilterStatus.ClearSelection();
            ddlFilterStatus.Items.FindByValue("ActiveOrLocked").Selected = true;
            GridViewNguoiDung.PageIndex = 0;
            BindGrid();
            pnlMessageArea.Visible = false; // Hide previous messages
        }

        protected void GridViewNguoiDung_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            GridViewNguoiDung.PageIndex = e.NewPageIndex;
            BindGrid();
            pnlMessageArea.Visible = false; // Hide previous messages
        }

        protected void GridViewNguoiDung_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            if (e.CommandArgument == null || !int.TryParse(e.CommandArgument.ToString(), out int userId)) return;

            int loggedInUserId = HttpContext.Current.Session["UserID"] != null ? Convert.ToInt32(HttpContext.Current.Session["UserID"]) : -999;

            if (!CanPerformActionOnUser(userId, loggedInUserId, out string permissionMessage))
            {
                DisplayMessage(permissionMessage, MessageType.Warning);
                return;
            }

            pnlMessageArea.Visible = false; // Hide previous messages before action

            switch (e.CommandName)
            {
                case "LockUser":
                case "UnlockUser":
                    string newStatus = e.CommandName == "LockUser" ? "Locked" : "Active";
                    UpdateUserStatus(userId, newStatus);
                    BindGrid(); // Refresh grid after status update
                    break;

                case "DeleteUser": // Soft Delete
                    SoftDeleteUser(userId);
                    BindGrid(); // Refresh grid after soft delete
                    break;

                    // "ShowEditModal" is handled client-side
            }
        }

        // --- Data Modification Methods ---

        private void UpdateUserStatus(int userId, string newStatus)
        {
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                string updateQuery = "UPDATE NguoiDung SET TrangThai = @TrangThai WHERE IDNguoiDung = @IDNguoiDung AND ISNULL(TrangThai, 'Active') <> @DeletedStatus";
                try
                {
                    con.Open();
                    using (SqlCommand cmd = new SqlCommand(updateQuery, con))
                    {
                        cmd.Parameters.AddWithValue("@TrangThai", newStatus);
                        cmd.Parameters.AddWithValue("@IDNguoiDung", userId);
                        cmd.Parameters.AddWithValue("@DeletedStatus", DeletedStatus);

                        int rowsAffected = cmd.ExecuteNonQuery();
                        if (rowsAffected > 0)
                        {
                            DisplayMessage($"Cập nhật trạng thái người dùng #{userId} thành '{newStatus}' thành công!", MessageType.Success);
                        }
                        else
                        {
                            DisplayMessage($"Không tìm thấy người dùng #{userId} hoặc người dùng đã bị xóa.", MessageType.Warning);
                        }
                    }
                }
                catch (Exception ex)
                {
                    DisplayMessage("Lỗi khi cập nhật trạng thái: " + ex.Message, MessageType.Error);
                    System.Diagnostics.Debug.WriteLine($"UpdateUserStatus Error: {ex}");
                }
            }
        }

        private void SoftDeleteUser(int userId)
        {
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                // Consider clearing sensitive fields if needed: SET Ten=NULL, Email=Email + '_deleted_' + CAST(IDNguoiDung as varchar), etc.
                string query = "UPDATE NguoiDung SET TrangThai = @NewStatus WHERE IDNguoiDung = @IDNguoiDung AND ISNULL(TrangThai, 'Active') <> @CurrentStatus";

                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@NewStatus", DeletedStatus);
                    cmd.Parameters.AddWithValue("@CurrentStatus", DeletedStatus); // Prevent re-deleting
                    cmd.Parameters.AddWithValue("@IDNguoiDung", userId);
                    try
                    {
                        con.Open();
                        int rowsAffected = cmd.ExecuteNonQuery();
                        if (rowsAffected > 0)
                        {
                            DisplayMessage($"Vô hiệu hóa (xóa mềm) người dùng #{userId} thành công!", MessageType.Success);
                        }
                        else
                        {
                            DisplayMessage($"Không tìm thấy người dùng #{userId} hoặc người dùng đã được vô hiệu hóa.", MessageType.Warning);
                        }
                    }
                    catch (Exception ex)
                    {
                        DisplayMessage("Lỗi khi vô hiệu hóa người dùng: " + ex.Message, MessageType.Error);
                        System.Diagnostics.Debug.WriteLine($"SoftDeleteUser Error: {ex}");
                    }
                }
            }
        }

        // --- Modal Save Changes ---
        protected void btnSaveChanges_Click(object sender, EventArgs e)
        {
            int userId;
            // Validate UserID from the hidden field inside the modal's UpdatePanel
            if (!int.TryParse(hfEditUserID.Value, out userId) || userId <= 0)
            {
                // Display error message within the modal
                DisplayModalMessage("UserID không hợp lệ để lưu.", MessageType.Error);
                return;
            }

            // Get the logged-in user's ID for permission checks
            int loggedInUserId = Session["UserID"] != null ? Convert.ToInt32(Session["UserID"]) : -999;

            // Re-check permissions before saving changes
            if (!CanPerformActionOnUser(userId, loggedInUserId, out string permissionMessage))
            {
                // Show permission error in modal
                DisplayModalMessage(permissionMessage, MessageType.Warning);
                return;
            }

            // Validate password confirmation if a new password was entered
            string matKhauMoi = txtEditMatKhauMoi.Text; // No Trim() for password
            string xacNhanMatKhau = txtEditXacNhanMatKhau.Text; // No Trim() for password
            if (!string.IsNullOrEmpty(matKhauMoi) && matKhauMoi != xacNhanMatKhau)
            {
                // Display error message within the modal
                DisplayModalMessage("Mật khẩu mới và xác nhận mật khẩu không khớp.", MessageType.Error);
                return;
            }

            // Proceed with updating the user data in the database
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                // Base query for updating user details (excluding password initially)
                StringBuilder queryBuilder = new StringBuilder("UPDATE NguoiDung SET Email = @Email, Ten = @Ten, DienThoai = @DienThoai, VaiTro = @VaiTro, TrangThai = @TrangThai ");
                SqlCommand cmd = new SqlCommand(); // Command object for the update

                try
                {
                    con.Open();

                    // --- Add parameters for standard fields ---
                    cmd.Parameters.AddWithValue("@Email", txtEditEmail.Text.Trim());
                    // Handle potential null values for optional fields
                    cmd.Parameters.AddWithValue("@Ten", string.IsNullOrWhiteSpace(txtEditTen.Text) ? (object)DBNull.Value : txtEditTen.Text.Trim());
                    cmd.Parameters.AddWithValue("@DienThoai", string.IsNullOrWhiteSpace(txtEditDienThoai.Text) ? (object)DBNull.Value : txtEditDienThoai.Text.Trim());
                    cmd.Parameters.AddWithValue("@VaiTro", Convert.ToInt32(ddlEditVaiTro.SelectedValue));
                    // Ensure 'Deleted' status cannot be set via this modal edit form (validation already handles dropdown options)
                    string newStatus = ddlEditTrangThai.SelectedValue;
                    cmd.Parameters.AddWithValue("@TrangThai", newStatus);
                    cmd.Parameters.AddWithValue("@IDNguoiDung", userId);


                    // --- Password Update Logic (WITHOUT HASHING - SECURITY RISK!) ---
                    // Add password field and parameter ONLY if a new password was entered
                    if (!string.IsNullOrEmpty(matKhauMoi))
                    {
                        // Append password field to the SQL UPDATE statement
                        queryBuilder.Append(", MatKhau = @MatKhau ");

                        // ** Add the plain text password directly as the parameter value **
                        // ** CẢNH BÁO: LƯU MẬT KHẨU DẠNG TEXT THUẦN - RỦI RO BẢO MẬT CAO! **
                        cmd.Parameters.AddWithValue("@MatKhau", matKhauMoi);
                    }
                    // --- End Password Update Logic ---


                    // --- Finalize query with WHERE clause, ensuring user is not already 'Deleted' ---
                    queryBuilder.Append("WHERE IDNguoiDung = @IDNguoiDung AND ISNULL(TrangThai, 'Active') <> @DeletedStatus");
                    cmd.Parameters.AddWithValue("@DeletedStatus", DeletedStatus); // Parameter for WHERE clause comparison

                    cmd.CommandText = queryBuilder.ToString(); // Set the final query text
                    cmd.Connection = con; // Assign connection

                    // Execute the update command
                    int rowsAffected = cmd.ExecuteNonQuery();

                    // Check if any rows were updated
                    if (rowsAffected > 0)
                    {
                        // Success: Close the modal using JavaScript and show success message on main page
                        ScriptManager.RegisterStartupScript(this, GetType(), "CloseModalScript", "closeEditModal();", true);
                        DisplayMessage($"Cập nhật thông tin người dùng #{userId} thành công!", MessageType.Success);
                        BindGrid(); // Refresh the main grid to show changes
                    }
                    else // No rows affected - user might not exist or was already 'Deleted'
                    {
                        // Display warning message within the modal
                        DisplayModalMessage("Không có thay đổi nào được lưu hoặc không tìm thấy người dùng (có thể đã bị xóa).", MessageType.Warning);
                    }
                }
                catch (SqlException sqlEx) // Handle specific SQL errors
                {
                    string errorMsg = "Lỗi CSDL khi cập nhật: ";
                    // Check for unique constraint violations (e.g., duplicate email)
                    if (sqlEx.Number == 2627 || sqlEx.Number == 2601) // Common unique constraint error numbers
                    {
                        if (sqlEx.Message.ToLower().Contains("email")) errorMsg += "Email này đã tồn tại.";
                        // else if (sqlEx.Message.ToLower().Contains("uq_username")) errorMsg += "Username này đã tồn tại."; // If username was editable and unique
                        else errorMsg += "Vi phạm ràng buộc dữ liệu duy nhất (unique constraint).";
                    }
                    else // Other SQL error
                    {
                        errorMsg += sqlEx.Message;
                    }
                    // Display SQL error message within the modal
                    DisplayModalMessage(errorMsg, MessageType.Error);
                    // Log the detailed exception for debugging
                    System.Diagnostics.Debug.WriteLine($"btnSaveChanges SQL Error: {sqlEx}");
                }
                catch (Exception ex) // Handle other general errors during the update process
                {
                    // Display generic error message within the modal
                    DisplayModalMessage("Lỗi không xác định khi cập nhật người dùng: " + ex.Message, MessageType.Error);
                    // Log the detailed exception for debugging
                    System.Diagnostics.Debug.WriteLine($"btnSaveChanges Error: {ex}");
                }
            } // using SqlConnection ensures the connection is closed even if errors occur
        }

        // --- WebMethod for AJAX ---

        [WebMethod]
        [ScriptMethod(ResponseFormat = ResponseFormat.Json)]
        public static object GetUserData(int userId)
        {
            // ** Security Check **
            if (HttpContext.Current.Session["UserID"] == null || HttpContext.Current.Session["VaiTro"] == null || Convert.ToInt32(HttpContext.Current.Session["VaiTro"]) != 0) // 0 = Admin
            {
                System.Diagnostics.Debug.WriteLine($"Unauthorized attempt to call GetUserData for UserID: {userId}");
                return new { error = "Truy cập không được phép." };
            }

            string connString = ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString;
            NguoiDungData user = null;

            using (SqlConnection con = new SqlConnection(connString))
            {
                string query = "SELECT Username, Email, Ten, DienThoai, VaiTro, ISNULL(TrangThai, 'Active') as TrangThai FROM NguoiDung WHERE IDNguoiDung = @IDNguoiDung";
                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@IDNguoiDung", userId);
                    try
                    {
                        con.Open();
                        using (SqlDataReader reader = cmd.ExecuteReader())
                        {
                            if (reader.Read())
                            {
                                string status = reader["TrangThai"]?.ToString();
                                // Prevent editing 'Deleted' users via modal
                                if (status == DeletedStatus)
                                {
                                    return new { error = "Người dùng này đã bị xóa và không thể chỉnh sửa." };
                                }

                                user = new NguoiDungData
                                {
                                    Username = reader["Username"]?.ToString(),
                                    Email = reader["Email"]?.ToString(),
                                    Ten = reader["Ten"] != DBNull.Value ? reader["Ten"].ToString() : null,
                                    DienThoai = reader["DienThoai"] != DBNull.Value ? reader["DienThoai"].ToString() : null,
                                    VaiTro = reader["VaiTro"] != DBNull.Value ? Convert.ToInt32(reader["VaiTro"]) : 1, // Default role
                                    TrangThai = status
                                };
                            }
                        }
                    }
                    catch (Exception ex)
                    {
                        System.Diagnostics.Debug.WriteLine($"Error fetching user data for ID {userId}: {ex.Message}");
                        return new { error = $"Lỗi máy chủ khi lấy dữ liệu: {ex.Message}" };
                    }
                }
            }

            if (user == null)
            {
                return new { error = $"Không tìm thấy người dùng với ID {userId}." };
            }
            return user; // Serialize to JSON
        }

        // Data Transfer Object for WebMethod
        public class NguoiDungData
        {
            public string Username { get; set; }
            public string Email { get; set; }
            public string Ten { get; set; }
            public string DienThoai { get; set; }
            public int VaiTro { get; set; }
            public string TrangThai { get; set; }
        }

        // --- Permission Checking and Helpers ---

        protected void GridViewNguoiDung_RowDataBound(object sender, GridViewRowEventArgs e)
        {
            if (e.Row.RowType == DataControlRowType.DataRow)
            {
                int rowUserId = Convert.ToInt32(GridViewNguoiDung.DataKeys[e.Row.RowIndex].Value);
                int loggedInUserId = Session["UserID"] != null ? Convert.ToInt32(Session["UserID"]) : -999;
                string status = DataBinder.Eval(e.Row.DataItem, "TrangThai")?.ToString();

                LinkButton lnkToggleLock = (LinkButton)e.Row.FindControl("lnkToggleLock");
                LinkButton lnkEditUser = (LinkButton)e.Row.FindControl("lnkEditUser");
                LinkButton lnkDeleteUser = (LinkButton)e.Row.FindControl("lnkDeleteUser");

                // Check core permissions AND if user is deleted
                bool canModify = CanModifyUserCheck(rowUserId, loggedInUserId) && status != DeletedStatus;

                if (lnkToggleLock != null) lnkToggleLock.Visible = canModify;
                if (lnkEditUser != null) lnkEditUser.Visible = canModify;
                if (lnkDeleteUser != null) lnkDeleteUser.Visible = canModify;

                // Adjust lock/unlock icon/tooltip dynamically (already done in ASPX, just ensure status is correct)
                // Adjust edit/delete visibility based on status == DeletedStatus
            }
        }

        // Callable from ASPX markup
        protected bool CanModifyUser(int targetUserId)
        {
            int loggedInUserId = Session["UserID"] != null ? Convert.ToInt32(Session["UserID"]) : -999;
            // Basic check (not self). The RowDataBound adds the 'Deleted' status check.
            return CanModifyUserCheck(targetUserId, loggedInUserId);
        }

        // Core permission check logic
        private bool CanModifyUserCheck(int targetUserId, int loggedInUserId)
        {
            if (targetUserId <= 0 || loggedInUserId <= 0) return false; // Invalid IDs
            if (targetUserId == loggedInUserId) return false; // Cannot modify self
            // Optional: Add root admin check (e.g., if (IsRootAdmin(targetUserId)) return false;)
            return true; // Allowed
        }

        // Central permission check before executing actions
        private bool CanPerformActionOnUser(int targetUserId, int currentUserId, out string message)
        {
            message = "";

            if (!CanModifyUserCheck(targetUserId, currentUserId))
            {
                message = "Không thể thực hiện thao tác này trên tài khoản của chính bạn (hoặc tài khoản không hợp lệ).";
                return false;
            }

            // Check if target user is already 'Deleted' in DB
            using (SqlConnection con = new SqlConnection(connectionString))
            {
                string query = "SELECT TrangThai FROM NguoiDung WHERE IDNguoiDung = @IDNguoiDung";
                using (SqlCommand cmd = new SqlCommand(query, con))
                {
                    cmd.Parameters.AddWithValue("@IDNguoiDung", targetUserId);
                    try
                    {
                        con.Open();
                        object result = cmd.ExecuteScalar();
                        if (result != null && result.ToString().Equals(DeletedStatus, StringComparison.OrdinalIgnoreCase))
                        {
                            message = "Không thể thực hiện thao tác trên người dùng đã bị xóa.";
                            return false;
                        }
                        if (result == null || result == DBNull.Value) // User not found
                        {
                            message = "Không tìm thấy người dùng.";
                            return false;
                        }
                    }
                    catch (Exception ex)
                    {
                        System.Diagnostics.Debug.WriteLine($"CanPerformActionOnUser Status Check Error: {ex}");
                        message = "Lỗi kiểm tra trạng thái người dùng: " + ex.Message;
                        return false; // Fail safe
                    }
                }
            }

            return true; // All checks passed
        }

        // Placeholder for root admin check
        // private bool IsRootAdmin(int userId) { return userId == 1; }

        // --- Password Hashing Utility ---
/*
        private string HashPassword(string password)
        {
            if (string.IsNullOrEmpty(password)) return null;
            try
            {
                // Using BCrypt.Net-Next
                // Default work factor is generally good (currently 10 or 11)
                return BCrypt.HashPassword(password);
            }
            catch (Exception ex)
            {
                System.Diagnostics.Debug.WriteLine($"Error hashing password with BCrypt: {ex.Message}");
                // Log this error properly in a real application
                return null; // Indicate failure
            }
        }
*/
        // --- Navigation ---

        protected void btnThemNguoiDungMoi_Click(object sender, EventArgs e)
        {
            Response.Redirect("ThemNguoiDung.aspx"); // Assuming this page exists
        }

        // --- Helper for Status CSS Class (used in GridView Binding) ---

        protected string GetStatusCssClass(object statusObj)
        {
            string status = statusObj?.ToString() ?? "Active"; // Default to Active

            switch (status.ToLower())
            {
                case "active":
                    // Tailwind classes for green badge
                    return "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-green-100 text-green-800";
                case "locked":
                    // Tailwind classes for red badge
                    return "px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-red-100 text-red-800";
                case "deleted":
                    // Reference the custom CSS class defined in <style> block
                    return "status-deleted";
                default:
                    return ""; // Default or handle unknown status
            }
        }
    }
}