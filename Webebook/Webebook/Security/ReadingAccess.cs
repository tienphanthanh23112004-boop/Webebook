using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Web;
using System.Web.Caching;

namespace Webebook.Security
{
    public static class ReadingAccess
    {
        // TuSach stores presentation/progress only. Never use it as proof of purchase.
        public const string OwnedBooksSql = @"SELECT DISTINCT ct.IDSach
            FROM DonHang dh INNER JOIN ChiTietDonHang ct ON ct.IDDonHang = dh.IDDonHang
            WHERE dh.IDNguoiDung = @UserId AND dh.TrangThaiThanhToan = 'Completed'";

        public static string ConnectionString
        {
            get { return ConfigurationManager.ConnectionStrings["datawebebookConnectionString"].ConnectionString; }
        }

        public static bool CanRead(int userId, int bookId)
        {
            if (userId <= 0 || bookId <= 0) return false;
            using (var con = new SqlConnection(ConnectionString))
            using (var cmd = new SqlCommand(@"SELECT CASE WHEN EXISTS (
                SELECT 1 FROM NguoiDung u
                INNER JOIN DonHang dh ON dh.IDNguoiDung = u.IDNguoiDung
                INNER JOIN ChiTietDonHang ct ON ct.IDDonHang = dh.IDDonHang
                WHERE u.IDNguoiDung = @UserId AND ISNULL(u.TrangThai, 'Active') = 'Active'
                AND dh.TrangThaiThanhToan = 'Completed' AND ct.IDSach = @BookId
            ) THEN 1 ELSE 0 END", con))
            {
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                cmd.Parameters.Add("@BookId", SqlDbType.Int).Value = bookId;
                con.Open();
                return Convert.ToInt32(cmd.ExecuteScalar()) == 1;
            }
        }

        public static bool IsActiveAdmin(int userId)
        {
            if (userId <= 0) return false;
            using (var con = new SqlConnection(ConnectionString))
            using (var cmd = new SqlCommand(@"SELECT COUNT(*) FROM NguoiDung
                WHERE IDNguoiDung=@UserId AND VaiTro=0 AND ISNULL(TrangThai,'Active')='Active'", con))
            {
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                con.Open();
                return Convert.ToInt32(cmd.ExecuteScalar()) == 1;
            }
        }

        public static void NoStore(HttpResponse response)
        {
            response.Cache.SetCacheability(HttpCacheability.Private);
            response.Cache.SetNoStore();
            response.Cache.SetMaxAge(TimeSpan.Zero);
            response.Headers["X-Content-Type-Options"] = "nosniff";
            response.Headers["Referrer-Policy"] = "same-origin";
        }

        // Called during Init, before ViewState and postback events can restore content.
        public static void RequireBook(HttpContext context)
        {
            NoStore(context.Response);
            int userId, bookId;
            if (context.Session == null || !int.TryParse(Convert.ToString(context.Session["UserID"]), out userId) || userId <= 0)
                throw new HttpException(401, "Vui lòng đăng nhập để đọc sách.");
            if (!int.TryParse(context.Request.QueryString["IDSach"], out bookId) || bookId <= 0)
                throw new HttpException(400, "Mã sách không hợp lệ.");
            try
            {
                if (!CanRead(userId, bookId))
                    throw new HttpException(403, "Bạn chưa có quyền đọc sách này hoặc giao dịch đã bị hủy.");
            }
            catch (SqlException ex)
            {
                System.Diagnostics.Trace.TraceError("Reading authorization unavailable: {0}", ex);
                throw new HttpException(503, "Tạm thời không thể xác minh quyền đọc. Vui lòng thử lại.");
            }
            if (!AllowRequest(userId, "chapter", 60))
            {
                context.Response.Headers["Retry-After"] = "60";
                throw new HttpException(429, "Bạn đang tải quá nhiều chương. Vui lòng chờ một phút.");
            }
        }

        private sealed class RequestWindow
        {
            public int Count;
        }
        private static readonly object WindowLock = new object();

        public static bool AllowRequest(int userId, string category, int limit)
        {
            string key = "reading-rate:" + category + ":" + userId;
            lock (WindowLock)
            {
                var window = HttpRuntime.Cache[key] as RequestWindow;
                if (window == null)
                {
                    window = new RequestWindow();
                    HttpRuntime.Cache.Insert(key, window, null, DateTime.UtcNow.AddMinutes(1), Cache.NoSlidingExpiration);
                }
                return ++window.Count <= limit;
            }
        }

        public static string Watermark(int userId, int bookId)
        {
            return "WEBEBOOK / U" + userId + "-B" + bookId + " / Quyền đọc cá nhân";
        }
    }
}
