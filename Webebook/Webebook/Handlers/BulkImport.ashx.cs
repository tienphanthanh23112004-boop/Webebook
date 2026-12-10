using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Text;
using System.Web;
using System.Web.SessionState;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using Webebook.Security;
using Webebook.Services;

namespace Webebook.Handlers
{
    public sealed class BulkImport : IHttpHandler, IRequiresSessionState
    {
        public bool IsReusable { get { return false; } }
        public void ProcessRequest(HttpContext context)
        {
            context.Response.ContentType = "application/json; charset=utf-8";
            context.Response.SuppressFormsAuthenticationRedirect = true;
            ReadingAccess.NoStore(context.Response);
            try {
                int owner; if (!int.TryParse(Convert.ToString(context.Session["UserID"]), out owner) || !ReadingAccess.IsActiveAdmin(owner)) throw new HttpException(403, "Chỉ quản trị viên đang hoạt động được nhập truyện.");
                string action = context.Request.QueryString["action"] ?? "status";
                bool writing = new[] { "upload", "edit", "commit", "retry" }.Contains(action);
                if (context.Request.HttpMethod != (writing ? "POST" : "GET")) throw new HttpException(405, "Phương thức không được hỗ trợ.");
                if (writing && (context.Session["ImportCSRF"] == null || context.Request.Headers["X-Import-Token"] != Convert.ToString(context.Session["ImportCSRF"]))) throw new HttpException(403, "Phiên nhập đã hết hạn. Hãy tải lại trang.");
                if (action == "book" || action == "list" || action == "upload") {
                    int book; if (!int.TryParse(context.Request.QueryString["book"], out book) || book <= 0) throw new HttpException(400, "Mã sách không hợp lệ.");
                    if (action == "book") Write(context, BulkImportService.Book(book));
                    else if (action == "list") Write(context, BulkImportService.List(owner, book));
                    else Write(context, View(BulkImportService.Create(owner, book, context.Request.Files["file"])));
                    return;
                }
                string id = context.Request.QueryString["id"];
                var job = BulkImportService.Load(id);
                if (job.Owner != owner) throw new HttpException(403, "Lượt nhập thuộc tài khoản quản trị khác.");
                switch (action) {
                    case "status":
                        if (job.State == "Analyzing" || job.State == "Importing") BulkImportService.Queue(job.Id);
                        Write(context, View(job)); break;
                    case "chapter":
                        var chapter = Find(job, context.Request.QueryString["chapter"]);
                        Write(context, new { chapter.Title, chapter.Text, Pages = chapter.Pages.Count }); break;
                    case "page":
                        var imageChapter = Find(job, context.Request.QueryString["chapter"]);
                        int index; if (!int.TryParse(context.Request.QueryString["page"], out index) || index < 0 || index >= imageChapter.Pages.Count) throw new HttpException(404, "Không tìm thấy trang.");
                        using (var source = Image.FromFile(Path.Combine(BulkImportService.Folder(id), imageChapter.Pages[index]))) {
                            int width = Math.Min(600, source.Width), height = Math.Max(1, (int)((double)source.Height * width / source.Width));
                            using (var bitmap = new Bitmap(width, Math.Min(height, 1200))) using (var g = Graphics.FromImage(bitmap)) using (var ms = new MemoryStream()) {
                                g.Clear(Color.White); g.DrawImage(source, 0, 0, width, height); bitmap.Save(ms, ImageFormat.Png);
                                context.Response.ContentType = "image/png"; context.Response.BinaryWrite(ms.ToArray());
                            }
                        }
                        break;
                    case "edit": case "commit":
                        if (context.Request.ContentLength > 5 * 1024 * 1024) throw new HttpException(413, "Danh sách chỉnh sửa quá lớn.");
                        JObject body; using (var r = new StreamReader(context.Request.InputStream, Encoding.UTF8)) body = JObject.Parse(r.ReadToEnd());
                        var edits = body["chapters"] == null ? null : body["chapters"].ToObject<List<ImportChapter>>();
                        Write(context, View(BulkImportService.Edit(id, owner, (int?)body["revision"] ?? -1, edits, action == "commit"))); break;
                    case "retry": BulkImportService.Retry(id, owner); Write(context, View(BulkImportService.Load(id))); break;
                    default: throw new HttpException(400, "Thao tác không hợp lệ.");
                }
            } catch (HttpException ex) { context.Response.StatusCode = ex.GetHttpCode(); Write(context, new { error = ex.Message }); }
            catch (FileNotFoundException) { context.Response.StatusCode = 404; Write(context, new { error = "Không tìm thấy lượt nhập hoặc file xem trước." }); }
            catch (InvalidOperationException ex) { context.Response.StatusCode = 409; Write(context, new { error = ex.Message }); }
            catch (JsonException) { context.Response.StatusCode = 400; Write(context, new { error = "Dữ liệu chỉnh sửa không hợp lệ." }); }
            catch (Exception ex) { System.Diagnostics.Trace.TraceError("Bulk import endpoint: {0}", ex); context.Response.StatusCode = 500; Write(context, new { error = "Không thể xử lý yêu cầu. Vui lòng thử lại." }); }
        }
        static ImportChapter Find(ImportJob job, string key) { var chapter = job.Chapters.FirstOrDefault(c => c.Key == key); if (chapter == null) throw new HttpException(404, "Không tìm thấy chương."); return chapter; }
        static object View(ImportJob job) {
            return new { job.Id, job.Book, job.BookTitle, job.Comic, job.Filename, job.State, job.Revision, job.Error, job.Scanned, job.Warnings,
                Done = job.Chapters.Count(c => c.Selected && new[] { "Imported", "Unchanged", "Skipped", "Error" }.Contains(c.State)),
                Chapters = job.Chapters.Select(c => new { c.Key, c.Number, c.Title, c.Selected, c.Action, c.State, c.Error, c.Warning, c.Exists, Pages = c.Pages.Count, Characters = (c.Text ?? "").Length }) };
        }
        static void Write(HttpContext context, object value) { context.Response.Write(JsonConvert.SerializeObject(value)); }
    }
}
