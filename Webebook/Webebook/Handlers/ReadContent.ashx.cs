using System;
using System.Data;
using System.Data.SqlClient;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Web;
using System.Web.SessionState;
using Webebook.Security;

namespace Webebook.Handlers
{
    public class ReadContent : IHttpHandler, IReadOnlySessionState
    {
        public bool IsReusable { get { return false; } }

        public void ProcessRequest(HttpContext context)
        {
            ReadingAccess.NoStore(context.Response);
            context.Response.SuppressFormsAuthenticationRedirect = true;
            context.Response.TrySkipIisCustomErrors = true;
            try
            {
                if (context.Request.HttpMethod != "GET" && context.Request.HttpMethod != "HEAD")
                    throw new HttpException(405, "Phương thức không được hỗ trợ.");
                int userId, chapterId, page;
                if (context.Session == null || !int.TryParse(Convert.ToString(context.Session["UserID"]), out userId) || userId <= 0)
                    throw new HttpException(401, "Vui lòng đăng nhập.");
                if (!int.TryParse(context.Request.QueryString["chapterId"], out chapterId) || chapterId <= 0 ||
                    !int.TryParse(context.Request.QueryString["page"], out page) || page < 0)
                    throw new HttpException(400, "Yêu cầu nội dung không hợp lệ.");
                int bookId;
                string paths, type;
                using (var con = new SqlConnection(ReadingAccess.ConnectionString))
                using (var cmd = new SqlCommand("SELECT IDSach, DuongDan, LoaiNoiDung FROM NoiDungSach WHERE IDNoiDung=@ChapterId", con))
                {
                    cmd.Parameters.Add("@ChapterId", SqlDbType.Int).Value = chapterId;
                    con.Open();
                    using (var reader = cmd.ExecuteReader())
                    {
                        if (!reader.Read()) throw new HttpException(404, "Không tìm thấy nội dung.");
                        bookId = Convert.ToInt32(reader["IDSach"]);
                        paths = Convert.ToString(reader["DuongDan"]);
                        type = Convert.ToString(reader["LoaiNoiDung"]);
                    }
                }
                bool admin = ReadingAccess.IsActiveAdmin(userId);
                if (!admin && !ReadingAccess.CanRead(userId, bookId))
                    throw new HttpException(403, "Bạn không có quyền đọc nội dung này.");
                if (!ReadingAccess.AllowRequest(userId, "image", 180))
                {
                    context.Response.Headers["Retry-After"] = "60";
                    throw new HttpException(429, "Bạn đang tải quá nhanh. Vui lòng thử lại sau một phút.");
                }
                if (!type.Equals("Image", StringComparison.OrdinalIgnoreCase))
                    throw new HttpException(415, "Nội dung này cần được chuyển thành trang đọc trước khi xuất bản.");
                string[] images = paths.Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries).Select(p => p.Trim()).ToArray();
                if (page >= images.Length) throw new HttpException(404, "Không tìm thấy trang.");
                string physical = ContentFiles.ResolvePath(context.Server, images[page]);
                string ext = Path.GetExtension(physical).ToLowerInvariant();
                if (!new[] { ".jpg", ".jpeg", ".png", ".gif", ".bmp" }.Contains(ext))
                    throw new HttpException(415, "Ảnh cần được chuyển sang PNG hoặc JPEG trước khi xuất bản.");
                if (!File.Exists(physical)) throw new HttpException(404, "Không tìm thấy trang.");
                context.Response.ContentType = "image/png";
                if (context.Request.HttpMethod == "HEAD") return;
                // Decode and re-encode; never send original bytes or embedded metadata.
                using (var source = Image.FromFile(physical))
                {
                    if ((long)source.Width * source.Height > 40000000)
                        throw new HttpException(415, "Ảnh vượt kích thước cho phép.");
                    double scale = Math.Min(1.0, 1800.0 / source.Width);
                    using (var output = new Bitmap(Math.Max(1, (int)(source.Width * scale)), Math.Max(1, (int)(source.Height * scale))))
                    using (var graphics = Graphics.FromImage(output))
                    using (var font = new Font("Arial", Math.Max(12, output.Width / 65f)))
                    using (var brush = new SolidBrush(Color.FromArgb(75, 55, 65, 75)))
                    {
                        graphics.Clear(Color.White);
                        graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        graphics.DrawImage(source, 0, 0, output.Width, output.Height);
                        string mark = ReadingAccess.Watermark(userId, bookId);
                        // Burn the trace code into the pixels, across several areas of the page.
                        for (int y = 20; y < output.Height; y += Math.Max(100, output.Height / 4))
                            graphics.DrawString(mark, font, brush, 12, y);
                        using (var bytes = new MemoryStream())
                        {
                            output.Save(bytes, ImageFormat.Png);
                            context.Response.BinaryWrite(bytes.ToArray());
                        }
                    }
                }
            }
            catch (HttpException ex) { Error(context, ex.GetHttpCode(), ex.Message); }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("ReadContent failed: {0}", ex);
                Error(context, 503, "Tạm thời không thể tải nội dung. Vui lòng thử lại.");
            }
        }

        private static void Error(HttpContext context, int status, string message)
        {
            context.Response.ClearContent();
            context.Response.StatusCode = status;
            context.Response.ContentType = "text/plain; charset=utf-8";
            if (context.Request.HttpMethod != "HEAD") context.Response.Write(message);
        }
    }
}
