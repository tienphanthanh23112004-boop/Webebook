using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web;
using System.Web.Hosting;
using System.Xml;
using System.Xml.Linq;
using Newtonsoft.Json;
using Webebook.Security;

namespace Webebook.Services
{
    public sealed class ImportChapter
    {
        public string Key = Guid.NewGuid().ToString("N");
        public int Number;
        public string Title;
        public string Text;
        public List<string> Pages = new List<string>();
        public bool Selected = true;
        public string Action = "skip";
        public string State = "Pending";
        public string Error;
        public string Warning;
        public bool Exists;
    }
    public sealed class ImportJob
    {
        public string Id;
        public int Owner, Book, Revision;
        public bool Comic;
        public string BookTitle, Filename, State, Error;
        public DateTime Created = DateTime.UtcNow;
        public int Scanned;
        public long TextChars;
        public List<ImportChapter> Chapters = new List<ImportChapter>();
        public List<string> Warnings = new List<string>();
    }
    public sealed class ImportBook { public string Title; public bool Comic; }
    public static class BulkImportService
    {
        public const long MaxUpload = 500L * 1024 * 1024;
        const long MaxExpanded = 2L * 1024 * 1024 * 1024;
        const int MaxChapters = 3000, MaxEntries = 30000;
        static readonly string[] Images = { ".jpg", ".jpeg", ".png", ".gif" };
        static readonly ConcurrentDictionary<string, byte> Running = new ConcurrentDictionary<string, byte>();
        static readonly SemaphoreSlim Workers = new SemaphoreSlim(2);
        static readonly Regex Heading = new Regex(@"^\s*(?:chương|chuong|chapter|chap|hồi|hoi)\s*(\d{1,8})(?:\s*[:.\-–—]?\s*(.*))?$", RegexOptions.IgnoreCase);
        static string Root { get { return HostingEnvironment.MapPath("~/App_Data/Imports"); } }
        public static string Folder(string id) { Guid value; if (!Guid.TryParseExact(id, "N", out value)) throw new InvalidOperationException("Mã lượt nhập không hợp lệ."); return Path.Combine(Root, value.ToString("N")); }
        static string Manifest(string id) { return Path.Combine(Folder(id), "job.json"); }
        public static ImportJob Load(string id) {
            // ReplaceFile can briefly make the name unavailable on Windows while a checkpoint changes.
            for (int attempt = 0; ; attempt++) {
                try {
                    using (var stream = new FileStream(Manifest(id), FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                    using (var reader = new StreamReader(stream, Encoding.UTF8)) return JsonConvert.DeserializeObject<ImportJob>(reader.ReadToEnd());
                } catch (IOException) { if (attempt >= 9) throw; Thread.Sleep(20); }
            }
        }
        static void Save(ImportJob job)
        {
            job.Revision++;
            string path = Manifest(job.Id), temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            File.WriteAllText(temp, JsonConvert.SerializeObject(job), new UTF8Encoding(false));
            if (File.Exists(path)) File.Replace(temp, path, null); else File.Move(temp, path);
        }
        static SqlConnection Lock(string resource)
        {
            var cs = new SqlConnectionStringBuilder(ReadingAccess.ConnectionString) { Pooling = false };
            var con = new SqlConnection(cs.ConnectionString); con.Open();
            using (var cmd = new SqlCommand("DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=@Key,@LockMode='Exclusive',@LockOwner='Session',@LockTimeout=@Timeout; SELECT @r", con))
            {
                cmd.CommandTimeout = 65;
                cmd.Parameters.AddWithValue("@Key", "Webebook.Import." + resource);
                cmd.Parameters.AddWithValue("@Timeout", resource.StartsWith("Book.", StringComparison.Ordinal) ? 60000 : 0);
                if (Convert.ToInt32(cmd.ExecuteScalar()) < 0) { con.Dispose(); throw new InvalidOperationException("Lượt nhập đang được xử lý. Vui lòng thử lại sau."); }
            }
            return con;
        }
        public static ImportBook Book(int book)
        {
            using (var con = new SqlConnection(ReadingAccess.ConnectionString))
            using (var cmd = new SqlCommand("SELECT TenSach,LoaiSach FROM Sach WHERE IDSach=@Book", con))
            {
                cmd.Parameters.AddWithValue("@Book", book); con.Open(); using (var r = cmd.ExecuteReader())
                {
                    if (!r.Read()) throw new InvalidOperationException("Không tìm thấy sách.");
                    string type = Convert.ToString(r[1]).Trim();
                    if (!type.Equals("Truyện Tranh", StringComparison.OrdinalIgnoreCase) && !type.Equals("Truyện Chữ", StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Hãy chọn loại Truyện Tranh hoặc Truyện Chữ cho sách trước khi nhập.");
                    return new ImportBook { Title = Convert.ToString(r[0]), Comic = type.Equals("Truyện Tranh", StringComparison.OrdinalIgnoreCase) };
                }
            }
        }
        public static ImportJob Create(int owner, int book, HttpPostedFile file)
        {
            if (file == null || file.ContentLength < 1 || file.ContentLength > MaxUpload) throw new InvalidOperationException("Chọn file từ 1 byte đến 500 MB.");
            string name = Path.GetFileName(file.FileName), ext = Path.GetExtension(name).ToLowerInvariant();
            if (!new[] { ".zip", ".txt", ".docx", ".epub" }.Contains(ext)) throw new InvalidOperationException("Chỉ nhận ZIP, TXT, DOCX hoặc EPUB.");
            var context = Book(book);
            if ((bool)context.Comic && ext != ".zip") throw new InvalidOperationException("Truyện tranh cần ZIP ảnh, mỗi thư mục là một chương.");
            var job = new ImportJob { Id = Guid.NewGuid().ToString("N"), Owner = owner, Book = book, Comic = context.Comic, BookTitle = context.Title, Filename = name, State = "Analyzing" };
            Directory.CreateDirectory(Folder(job.Id));
            file.SaveAs(Path.Combine(Folder(job.Id), "source" + ext));
            Save(job); Queue(job.Id); return job;
        }
        public static IEnumerable<object> List(int owner, int book)
        {
            if (!Directory.Exists(Root)) return new object[0];
            var jobs = new List<ImportJob>();
            foreach (var directory in Directory.GetDirectories(Root))
            { try { var j = Load(Path.GetFileName(directory)); if (j.Owner == owner && j.Book == book) jobs.Add(j); } catch (IOException) { } catch (JsonException) { } }
            return jobs.OrderByDescending(j => j.Created).Take(20).Select(j => new { j.Id, j.Filename, j.State, j.Created });
        }
        public static void Resume()
        {
            try {
                if (!Directory.Exists(Root)) return;
                foreach (string dir in Directory.GetDirectories(Root)) {
                    try { var job = Load(Path.GetFileName(dir)); if (job.State == "Analyzing" || job.State == "Importing") Queue(job.Id); }
                    catch (Exception ex) { System.Diagnostics.Trace.TraceWarning("Import resume: {0}", ex.Message); }
                }
            } catch (Exception ex) { System.Diagnostics.Trace.TraceError("Import recovery: {0}", ex); }
        }
        public static void Queue(string id)
        {
            if (!Running.TryAdd(id, 0)) return;
            try { HostingEnvironment.QueueBackgroundWorkItem(token => {
                try {
                    Workers.Wait(token);
                    try { using (var con = Lock(id)) {
                        var job = Load(id);
                        if (!ReadingAccess.IsActiveAdmin(job.Owner)) { job.State = "Failed"; job.Error = "Tài khoản tạo lượt nhập không còn quyền quản trị."; Save(job); return; }
                        try { if (job.State == "Analyzing") Analyze(job, token); else if (job.State == "Importing") Publish(job, token); }
                        catch (OperationCanceledException) { /* The last durable checkpoint is resumed at startup. */ }
                        catch (Exception ex) { System.Diagnostics.Trace.TraceError("Import {0}: {1}", id, ex); job.State = "Failed"; job.Error = ex is InvalidOperationException || ex is InvalidDataException ? ex.Message : "Không thể xử lý file. Kiểm tra định dạng rồi thử lại."; Save(job); }
                    } } finally { Workers.Release(); }
                } catch (OperationCanceledException) { } catch (Exception ex) { System.Diagnostics.Trace.TraceError("Import worker: {0}", ex); }
                finally { byte ignored; Running.TryRemove(id, out ignored); }
            }); } catch { byte ignored; Running.TryRemove(id, out ignored); throw; }
        }
        static string Natural(string name) { return Regex.Replace(name, @"\d+", m => m.Value.TrimStart('0').PadLeft(20, '0')); }
        static int Number(string label)
        {
            var m = Regex.Match(label, @"^\s*(?:(?:chương|chuong|chapter|chap|hồi|hoi)[ _\-]*)?(\d{1,8})(?=\D|$)", RegexOptions.IgnoreCase);
            int n; return m.Success && int.TryParse(m.Groups[1].Value, out n) && n > 0 ? n : 0;
        }
        static void Add(ImportJob job, ImportChapter chapter)
        {
            if (job.Chapters.Count >= MaxChapters) throw new InvalidOperationException("Mỗi lượt tối đa 3.000 chương.");
            if (chapter.Text != null && chapter.Text.Length > 2000000) throw new InvalidDataException("Một chương vượt 2 triệu ký tự. Hãy chia gói theo chương gốc.");
            job.TextChars += chapter.Text == null ? 0 : chapter.Text.Length;
            if (job.TextChars > 50000000) throw new InvalidDataException("Tổng văn bản vượt 50 triệu ký tự. Hãy chia gói nhập.");
            if (chapter.Number == 0) chapter.Warning = "Chưa xác định số chương. Hãy nhập số hoặc bỏ chọn.";
            if (chapter.Title.Length > 255) chapter.Warning = "Tên chương vượt 255 ký tự. Hãy rút gọn tên.";
            job.Chapters.Add(chapter);
        }
        static void Analyze(ImportJob job, CancellationToken token)
        {
            job.Chapters.Clear(); job.Warnings.Clear(); job.Scanned = 0; job.TextChars = 0; job.Error = null;
            string source = Path.Combine(Folder(job.Id), "source" + Path.GetExtension(job.Filename).ToLowerInvariant());
            string ext = Path.GetExtension(source);
            if (ext == ".zip") {
                using (var archive = ZipFile.OpenRead(source)) {
                    CheckArchive(archive);
                    var groups = new Dictionary<string, ImportChapter>(StringComparer.OrdinalIgnoreCase);
                    foreach (var entry in archive.Entries.OrderBy(e => Natural(e.FullName), StringComparer.OrdinalIgnoreCase).ThenBy(e => e.FullName, StringComparer.Ordinal)) {
                        token.ThrowIfCancellationRequested();
                        string path = SafeEntry(entry.FullName);
                        if (entry.Name.Length == 0 || path.Split('/').Any(p => p.StartsWith(".")) || path.Contains("__MACOSX")) continue;
                        string extension = Path.GetExtension(path).ToLowerInvariant();
                        if (job.Comic && Images.Contains(extension)) {
                            if (entry.Length > 25 * 1024 * 1024) throw new InvalidDataException("Một ảnh vượt 25 MB: " + path);
                            string group = Path.GetDirectoryName(path.Replace('/', Path.DirectorySeparatorChar)) ?? "";
                            string label = group.Length == 0 ? Path.GetFileNameWithoutExtension(job.Filename) : Path.GetFileName(group);
                            ImportChapter chapter;
                            if (!groups.TryGetValue(group, out chapter)) { chapter = new ImportChapter { Title = label, Number = Number(label) }; groups.Add(group, chapter); Add(job, chapter); }
                            string image; using (var sha = SHA256.Create()) image = BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(path))).Replace("-", "") + extension;
                            string destination = Path.Combine(Folder(job.Id), image);
                            using (var stream = entry.Open()) using (var output = File.Create(destination)) CopyLimited(stream, output, 25 * 1024 * 1024, token);
                            try {
                                using (var decoded = System.Drawing.Image.FromFile(destination)) if ((long)decoded.Width * decoded.Height > 40000000) throw new InvalidDataException("Ảnh vượt 40 triệu điểm ảnh: " + path);
                                chapter.Pages.Add(image);
                            } catch (Exception ex) when (ex is ArgumentException || ex is OutOfMemoryException || ex is InvalidDataException) {
                                chapter.State = "Invalid"; chapter.Selected = false; chapter.Error = "Ảnh không hợp lệ hoặc quá lớn: " + Path.GetFileName(path) + ". Hãy kiểm tra và tải lại chương này.";
                            }
                        } else if (!job.Comic && (extension == ".txt" || extension == ".docx")) {
                            if (entry.Length > 30 * 1024 * 1024) throw new InvalidDataException("File chương vượt 30 MB: " + path);
                            using (var input = entry.Open()) using (var buffer = new MemoryStream()) {
                                CopyLimited(input, buffer, 30 * 1024 * 1024, token); buffer.Position = 0;
                                ReadNovel(job, buffer, extension, Path.GetFileNameWithoutExtension(path), true);
                            }
                        }
                        job.Scanned++; if (job.Scanned % 25 == 0) Save(job);
                    }
                }
            } else if (ext == ".epub") ReadEpub(job, source, token);
            else using (var stream = File.OpenRead(source)) ReadNovel(job, stream, ext, Path.GetFileNameWithoutExtension(job.Filename), false);
            if (job.Chapters.Count == 0) throw new InvalidDataException(job.Comic ? "ZIP không có ảnh JPG, PNG hoặc GIF hợp lệ." : "Không tìm thấy nội dung TXT/DOCX/EPUB.");
            using (var con = new SqlConnection(ReadingAccess.ConnectionString))
            using (var cmd = new SqlCommand("SELECT SoChuong FROM NoiDungSach WHERE IDSach=@Book", con)) {
                cmd.Parameters.AddWithValue("@Book", job.Book); con.Open(); var existing = new HashSet<int>(); using (var r = cmd.ExecuteReader()) while (r.Read()) existing.Add(Convert.ToInt32(r[0]));
                foreach (var ch in job.Chapters) ch.Exists = existing.Contains(ch.Number);
            }
            foreach (var group in job.Chapters.Where(c => c.Number > 0).GroupBy(c => c.Number).Where(g => g.Count() > 1)) foreach (var ch in group) ch.Warning = "Trùng số chương trong file nhập. Hãy sửa trước khi xác nhận.";
            job.State = "Review"; Save(job);
        }
        public static void CopyLimited(Stream source, Stream target, long limit, CancellationToken token)
        {
            byte[] buffer = new byte[81920]; long total = 0; int read;
            while ((read = source.Read(buffer, 0, buffer.Length)) > 0) { token.ThrowIfCancellationRequested(); total += read; if (total > limit) throw new InvalidDataException("File giải nén vượt giới hạn cho phép."); target.Write(buffer, 0, read); }
        }
        static string SafeEntry(string name)
        {
            string path = name.Replace('\\', '/');
            if (path.StartsWith("/") || path.Contains(":") || path.IndexOf('\0') >= 0 || path.Split('/').Any(p => p == "..")) throw new InvalidDataException("ZIP chứa đường dẫn không hợp lệ.");
            return path;
        }
        static void CheckArchive(ZipArchive zip)
        {
            if (zip.Entries.Count > MaxEntries) throw new InvalidDataException("Gói nén vượt 30.000 mục.");
            long expanded = 0; var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var entry in zip.Entries) { string path = SafeEntry(entry.FullName); if (!names.Add(path)) throw new InvalidDataException("Gói nén chứa đường dẫn trùng nhau."); expanded += entry.Length; if (expanded > MaxExpanded) throw new InvalidDataException("Dung lượng giải nén vượt 2 GB. Hãy chia thành nhiều gói."); }
        }
        static XDocument Xml(Stream stream)
        { using (var r = XmlReader.Create(stream, new XmlReaderSettings { DtdProcessing = DtdProcessing.Ignore, XmlResolver = null, MaxCharactersInDocument = 16000000 })) return XDocument.Load(r); }
        static string Paragraph(XElement p)
        { return string.Concat(p.Descendants().Where(e => e.Name.LocalName == "t" || e.Name.LocalName == "br" || e.Name.LocalName == "tab").Select(e => e.Name.LocalName == "br" ? "\n" : e.Name.LocalName == "tab" ? "\t" : e.Value)); }
        static void ReadNovel(ImportJob job, Stream stream, string ext, string label, bool perFile)
        {
            var lines = new List<Tuple<string, bool>>();
            if (ext == ".txt") {
                using (var reader = new StreamReader(stream, new UTF8Encoding(false, true), true, 4096, true)) {
                    var text = new StringBuilder(); char[] chunk = new char[8192]; int read;
                    while ((read = reader.Read(chunk, 0, chunk.Length)) > 0) { text.Append(chunk, 0, read); if (text.Length > 12000000) throw new InvalidDataException("Văn bản vượt 12 triệu ký tự."); }
                    string raw = text.ToString();
                    foreach (string line in raw.Replace("\r\n", "\n").Replace('\r', '\n').Split('\n')) lines.Add(Tuple.Create(line, Heading.IsMatch(line)));
                }
            } else {
                using (var zip = new ZipArchive(stream, ZipArchiveMode.Read, true)) {
                    CheckArchive(zip); var entry = zip.GetEntry("word/document.xml"); if (entry == null) throw new InvalidDataException("DOCX thiếu nội dung Word.");
                    using (var input = entry.Open()) foreach (var p in Xml(input).Descendants().Where(e => e.Name.LocalName == "p")) {
                        string text = Paragraph(p);
                        bool heading = Heading.IsMatch(text) || p.Descendants().Any(e => e.Name.LocalName == "pStyle" && e.Attributes().Any(a => a.Name.LocalName == "val" && Regex.IsMatch(a.Value, @"^Heading[12]$", RegexOptions.IgnoreCase)));
                        lines.Add(Tuple.Create(text, heading));
                    }
                }
            }
            var found = new List<ImportChapter>(); var body = new StringBuilder(); string title = label; int number = Number(label); bool sawHeading = false;
            Action flush = () => { string text = body.ToString().Trim('\r', '\n'); if (!string.IsNullOrWhiteSpace(text)) found.Add(new ImportChapter { Number = number, Title = title, Text = text }); body.Clear(); };
            foreach (var line in lines) {
                if (line.Item2) { flush(); sawHeading = true; title = line.Item1.Trim(); number = Number(title); }
                else { if (body.Length > 2000000) throw new InvalidDataException("Một chương vượt 2 triệu ký tự."); body.AppendLine(line.Item1); }
            }
            flush();
            if (perFile && found.Count == 1 && Number(label) > 0) { found[0].Number = Number(label); found[0].Title = label; }
            if (!sawHeading && !perFile) job.Warnings.Add("Không thấy tiêu đề chương trong " + label + ". Giữ nguyên một chương; không tự chia theo độ dài.");
            foreach (var chapter in found) Add(job, chapter);
        }
        static string EpubPath(string root, string href)
        {
            string decoded = Uri.UnescapeDataString(href.Split('#')[0]);
            if (decoded.Contains(":") || decoded.StartsWith("/")) throw new InvalidDataException("EPUB tham chiếu tài nguyên bên ngoài.");
            var segments = new List<string>();
            foreach (string part in (root + "/" + decoded).Split('/')) {
                if (part.Length == 0 || part == ".") continue;
                if (part == "..") { if (segments.Count == 0) throw new InvalidDataException("Đường dẫn EPUB không hợp lệ."); segments.RemoveAt(segments.Count - 1); } else segments.Add(part);
            }
            return string.Join("/", segments);
        }
        static void ReadEpub(ImportJob job, string file, CancellationToken token)
        {
            using (var zip = ZipFile.OpenRead(file)) {
                CheckArchive(zip); if (zip.GetEntry("META-INF/encryption.xml") != null) throw new InvalidDataException("EPUB có tài nguyên mã hóa. Hãy yêu cầu bản nguồn không mã hóa từ tác giả.");
                var container = zip.GetEntry("META-INF/container.xml"); if (container == null) throw new InvalidDataException("EPUB thiếu container.xml.");
                string opf; using (var input = container.Open()) opf = Xml(input).Descendants().Where(e => e.Name.LocalName == "rootfile").Select(e => (string)e.Attribute("full-path")).FirstOrDefault();
                var package = zip.GetEntry(SafeEntry(opf ?? "")); if (package == null) throw new InvalidDataException("EPUB thiếu package.");
                XDocument doc; using (var input = package.Open()) doc = Xml(input);
                var items = doc.Descendants().Where(e => e.Name.LocalName == "item").ToDictionary(e => (string)e.Attribute("id"), e => (string)e.Attribute("href"));
                string root = (Path.GetDirectoryName(opf) ?? "").Replace('\\', '/');
                foreach (var item in doc.Descendants().Where(e => e.Name.LocalName == "itemref" && (string)e.Attribute("linear") != "no")) {
                    token.ThrowIfCancellationRequested(); string href;
                    if (!items.TryGetValue((string)item.Attribute("idref"), out href)) throw new InvalidDataException("EPUB tham chiếu nội dung bị thiếu.");
                    var entry = zip.GetEntry(EpubPath(root, href)); if (entry == null) throw new InvalidDataException("Thiếu trang nội dung EPUB.");
                    XDocument html; using (var input = entry.Open()) html = Xml(input);
                    var content = html.Descendants().FirstOrDefault(e => e.Name.LocalName == "body"); if (content == null) continue;
                    var blocks = content.Descendants().Where(e => new[] { "p", "h1", "h2", "h3", "li", "pre" }.Contains(e.Name.LocalName) && !e.Ancestors().TakeWhile(a => a != content).Any(a => new[] { "p", "li", "pre" }.Contains(a.Name.LocalName))).ToList();
                    string text = string.Join("\n\n", blocks.Select(e => string.Concat(e.DescendantNodes().OfType<XText>().Select(t => t.Value))));
                    if (blocks.Count == 0) text = content.Value;
                    if (string.IsNullOrWhiteSpace(text)) continue;
                    if (text.Length > 2000000) throw new InvalidDataException("Một mục EPUB vượt 2 triệu ký tự.");
                    var heading = blocks.FirstOrDefault(e => e.Name.LocalName.StartsWith("h")); string title = heading == null ? Path.GetFileNameWithoutExtension(href) : heading.Value.Trim();
                    Add(job, new ImportChapter { Title = title, Number = Number(title), Text = text });
                }
                job.Warnings.Add("EPUB được đọc theo thứ tự spine. Một mục có thể là lời tựa hoặc phần phụ; hãy kiểm tra, bỏ chọn hoặc sửa số chương trước khi xuất bản.");
            }
        }
        public static ImportJob Edit(string id, int owner, int revision, List<ImportChapter> edits, bool publish)
        {
            using (var con = Lock(id)) {
                var job = Load(id); if (job.Owner != owner) throw new HttpException(403, "Không có quyền với lượt nhập này.");
                if (job.Revision != revision) throw new InvalidOperationException("Danh sách đã thay đổi. Hãy tải lại trước khi xác nhận.");
                if (job.State != "Review" && job.State != "Completed" && job.State != "CompletedWithErrors") throw new InvalidOperationException("Lượt nhập chưa sẵn sàng để chỉnh sửa.");
                if (edits == null || edits.Count != job.Chapters.Count || edits.Select(e => e.Key).Distinct().Count() != edits.Count) throw new InvalidOperationException("Danh sách chỉnh sửa không đầy đủ.");
                var map = edits.ToDictionary(c => c.Key);
                foreach (var c in job.Chapters) {
                    ImportChapter e; if (!map.TryGetValue(c.Key, out e)) throw new InvalidOperationException("Chương không thuộc lượt nhập.");
                    if (c.State == "Imported" || c.State == "Unchanged") continue;
                    c.Number = e.Number; c.Title = (e.Title ?? "").Trim(); c.Selected = e.Selected; c.Action = e.Action == "replace" ? "replace" : "skip";
                    if (c.Selected && (c.Number <= 0 || c.Title.Length == 0 || c.Title.Length > 255)) throw new InvalidOperationException("Chương được chọn cần số dương và tên từ 1 đến 255 ký tự.");
                    if (c.Selected && c.State == "Invalid") throw new InvalidOperationException("Bỏ chọn chương có file lỗi và tải lại bản nguồn hợp lệ.");
                }
                if (job.Chapters.Where(c => c.Selected).GroupBy(c => c.Number).Any(g => g.Count() > 1)) throw new InvalidOperationException("Các chương được chọn đang trùng số.");
                foreach (var c in job.Chapters) c.Warning = c.Number <= 0 ? "Chưa xác định số chương. Hãy nhập số hoặc bỏ chọn." : c.Title.Length > 255 ? "Tên chương vượt 255 ký tự." : null;
                if (publish && !job.Chapters.Any(c => c.Selected && c.State != "Imported" && c.State != "Unchanged")) throw new InvalidOperationException("Không có chương mới hoặc chương lỗi để xử lý.");
                job.Error = null; job.State = publish ? "Importing" : "Review"; Save(job);
            }
            if (publish) Queue(id); return Load(id);
        }
        public static void Retry(string id, int owner)
        {
            using (var con = Lock(id)) { var job = Load(id); if (job.Owner != owner) throw new HttpException(403, "Không có quyền."); if (job.State != "Failed") throw new InvalidOperationException("Chỉ thử lại lượt phân tích bị lỗi; chương lỗi có thể chọn nhập lại trong bảng."); job.State = "Analyzing"; job.Error = null; Save(job); } Queue(id);
        }
        static string Digest(IEnumerable<string> files)
        { using (var sha = SHA256.Create()) { var parts = files.Select(path => { using (var s = File.OpenRead(path)) return BitConverter.ToString(sha.ComputeHash(s)); }); return string.Join("|", parts); } }
        static void Publish(ImportJob job, CancellationToken token)
        {
            foreach (var chapter in job.Chapters.Where(c => c.Selected && c.State != "Imported" && c.State != "Unchanged")) {
                token.ThrowIfCancellationRequested();
                if (!ReadingAccess.IsActiveAdmin(job.Owner)) throw new InvalidOperationException("Tài khoản không còn quyền quản trị.");
                try { PublishChapter(job, chapter, token); chapter.Error = null; }
                catch (OperationCanceledException) { throw; }
                catch (Exception ex) { System.Diagnostics.Trace.TraceError("Import chapter: {0}", ex); chapter.State = "Error"; chapter.Error = ex is InvalidOperationException ? ex.Message : "Không thể nhập chương. Có thể chọn thử lại."; }
                Save(job);
            }
            job.State = job.Chapters.Any(c => c.Selected && c.State == "Error") ? "CompletedWithErrors" : "Completed"; Save(job);
        }
        static void PublishChapter(ImportJob job, ImportChapter chapter, CancellationToken token)
        {
            using (var con = Lock("Book." + job.Book))
            using (var tx = con.BeginTransaction()) {
                try {
                    using (var book = new SqlCommand("SELECT COUNT(*) FROM Sach WHERE IDSach=@Book", con, tx)) { book.Parameters.AddWithValue("@Book", job.Book); if (Convert.ToInt32(book.ExecuteScalar()) != 1) throw new InvalidOperationException("Sách đã bị xóa."); }
                    int? existing = null; string oldPaths = null, oldText = null, oldType = null, oldTitle = null;
                    using (var find = new SqlCommand("SELECT IDNoiDung,DuongDan,NoiDungText,LoaiNoiDung,TenChuong FROM NoiDungSach WITH(UPDLOCK,HOLDLOCK) WHERE IDSach=@Book AND SoChuong=@Number", con, tx)) {
                        find.Parameters.AddWithValue("@Book", job.Book); find.Parameters.AddWithValue("@Number", chapter.Number);
                        using (var r = find.ExecuteReader()) if (r.Read()) { existing = Convert.ToInt32(r[0]); oldPaths = Convert.ToString(r[1]); oldText = Convert.ToString(r[2]); oldType = Convert.ToString(r[3]); oldTitle = Convert.ToString(r[4]); }
                    }
                    if (existing.HasValue) {
                        bool same = false;
                        try {
                            if (job.Comic && oldType.Equals("Image", StringComparison.OrdinalIgnoreCase)) same = Digest(chapter.Pages.Select(p => Path.Combine(Folder(job.Id), p))) == Digest(oldPaths.Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries).Select(ResolveContent));
                            else if (!job.Comic && oldType.Equals("Text", StringComparison.OrdinalIgnoreCase)) same = oldText == chapter.Text;
                            else if (!job.Comic && oldType.Equals("File", StringComparison.OrdinalIgnoreCase) && Path.GetExtension(oldPaths).Equals(".txt", StringComparison.OrdinalIgnoreCase)) same = File.ReadAllText(ResolveContent(oldPaths), Encoding.UTF8) == chapter.Text;
                        } catch (IOException) { } catch (HttpException) { }
                        if (same && oldTitle == chapter.Title) { chapter.State = "Unchanged"; tx.Commit(); return; }
                        if (chapter.Action != "replace") { chapter.State = "Skipped"; tx.Commit(); return; }
                    }
                    string paths = null;
                    if (job.Comic) {
                        string rel = "/BookContent/Sach_" + job.Book + "/Import_" + Guid.NewGuid().ToString("N") + "/";
                        string createdFolder = HostingEnvironment.MapPath("~" + rel); Directory.CreateDirectory(createdFolder); var pages = new List<string>();
                        for (int i = 0; i < chapter.Pages.Count; i++) {
                            token.ThrowIfCancellationRequested(); string filename = "page_" + (i + 1).ToString("D4") + Path.GetExtension(chapter.Pages[i]);
                            File.Copy(Path.Combine(Folder(job.Id), chapter.Pages[i]), Path.Combine(createdFolder, filename)); pages.Add(rel + filename);
                        }
                        paths = string.Join(",", pages);
                    }
                    using (var cmd = new SqlCommand(existing.HasValue ? "UPDATE NoiDungSach SET TenChuong=@Title,LoaiNoiDung=@Type,DuongDan=@Paths,NoiDungText=@Text WHERE IDNoiDung=@Id" : "INSERT INTO NoiDungSach(IDSach,SoChuong,TenChuong,LoaiNoiDung,DuongDan,NoiDungText,NgayTao) VALUES(@Book,@Number,@Title,@Type,@Paths,@Text,GETDATE())", con, tx)) {
                        cmd.Parameters.AddWithValue("@Id", (object)existing ?? DBNull.Value); cmd.Parameters.AddWithValue("@Book", job.Book); cmd.Parameters.AddWithValue("@Number", chapter.Number); cmd.Parameters.AddWithValue("@Title", chapter.Title); cmd.Parameters.AddWithValue("@Type", job.Comic ? "Image" : "Text"); cmd.Parameters.AddWithValue("@Paths", (object)paths ?? DBNull.Value); cmd.Parameters.AddWithValue("@Text", job.Comic ? (object)DBNull.Value : chapter.Text); cmd.ExecuteNonQuery();
                    }
                    tx.Commit(); chapter.State = "Imported";
                } catch { tx.Rollback(); /* Unreferenced version folders are safe; never delete a possibly committed version. */ throw; }
            }
        }
        static string ResolveContent(string path)
        {
            string root = Path.GetFullPath(HostingEnvironment.MapPath("~/BookContent/"));
            string p = (path ?? "").Replace("~/", "/");
            if (!p.StartsWith("/BookContent/", StringComparison.OrdinalIgnoreCase) || p.Contains("..") || p.Contains(":")) throw new IOException("Invalid content path");
            string resolved = Path.GetFullPath(Path.Combine(root, p.Substring(13).Replace('/', Path.DirectorySeparatorChar)));
            if (!resolved.StartsWith(root.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase)) throw new IOException("Invalid content path");
            for (string current = resolved; current.Length >= root.Length; current = Path.GetDirectoryName(current)) { if ((File.Exists(current) || Directory.Exists(current)) && (File.GetAttributes(current) & FileAttributes.ReparsePoint) != 0) throw new IOException("Invalid content path"); if (current.TrimEnd(Path.DirectorySeparatorChar).Equals(root.TrimEnd(Path.DirectorySeparatorChar), StringComparison.OrdinalIgnoreCase)) break; }
            return resolved;
        }
    }
}
