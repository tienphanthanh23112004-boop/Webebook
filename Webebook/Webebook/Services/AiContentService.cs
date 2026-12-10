using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data.SqlClient;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.RegularExpressions;
using System.Web;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using Webebook.Security;

namespace Webebook.Services
{
    [Serializable]
    public sealed class GeneratedChapter
    {
        public bool Selected { get; set; } = true;
        public int SoChuong { get; set; }
        public string TenChuong { get; set; }
        public string NoiDung { get; set; }
    }

    public sealed class AiConfig
    {
        public string Provider { get; set; }
        public string ApiKey { get; set; }
        public string Model { get; set; }
        public string Endpoint { get; set; }

        public bool HasApiKey => !string.IsNullOrWhiteSpace(ApiKey);

        public static AiConfig FromSettings(string overrideProvider = null, string overrideApiKey = null, string overrideModel = null)
        {
            string provider = !string.IsNullOrWhiteSpace(overrideProvider)
                ? overrideProvider.Trim()
                : (ConfigurationManager.AppSettings["AI.Provider"] ?? "Gemini").Trim();

            string apiKey = !string.IsNullOrWhiteSpace(overrideApiKey)
                ? overrideApiKey.Trim()
                : (ConfigurationManager.AppSettings["AI.ApiKey"] ?? string.Empty).Trim();

            string model = !string.IsNullOrWhiteSpace(overrideModel)
                ? overrideModel.Trim()
                : (ConfigurationManager.AppSettings["AI.Model"] ?? string.Empty).Trim();

            if (string.IsNullOrEmpty(model))
            {
                model = provider.Equals("OpenAI", StringComparison.OrdinalIgnoreCase)
                    ? "gpt-4o-mini"
                    : "gemini-3.5-flash-lite";
            }

            string endpoint = (ConfigurationManager.AppSettings["AI.Endpoint"] ?? string.Empty).Trim();

            return new AiConfig
            {
                Provider = provider,
                ApiKey = apiKey,
                Model = model,
                Endpoint = endpoint
            };
        }
    }

    public sealed class BatchSaveResult
    {
        public int SavedCount { get; set; }
        public int SkippedCount { get; set; }
        public List<string> Notes { get; set; } = new List<string>();
    }

    public static class AiContentService
    {
        private static readonly HttpClient SharedHttpClient = CreateHttpClient();
        private static readonly string[] AllowedImageExtensions = { ".jpg", ".jpeg", ".png", ".gif" };
        private static readonly Regex ChapterHeadingRegex = new Regex(
            @"^\s*(?:chương|chuong|chapter|hồi|hoi|phần|phan)\s+(\d+)(?:\s*[:\.\-–—]\s*(.+))?$",
            RegexOptions.IgnoreCase | RegexOptions.Compiled);

        private static HttpClient CreateHttpClient()
        {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            return new HttpClient { Timeout = TimeSpan.FromSeconds(120) };
        }

        public static List<GeneratedChapter> SplitTextByRules(string rawText, int startingChapterNumber)
        {
            if (string.IsNullOrWhiteSpace(rawText))
                throw new InvalidOperationException("Vui lòng nhập hoặc tải lên nội dung văn bản.");

            int startNum = Math.Max(1, startingChapterNumber);
            string normalized = rawText.Replace("\r\n", "\n").Replace("\r", "\n");
            string[] lines = normalized.Split('\n');

            var chapters = new List<GeneratedChapter>();
            int currentNum = startNum;
            string currentTitle = null;
            var buffer = new StringBuilder();
            bool foundHeading = false;

            foreach (string line in lines)
            {
                Match match = ChapterHeadingRegex.Match(line);
                if (match.Success)
                {
                    if (foundHeading || buffer.Length > 0)
                    {
                        string body = buffer.ToString().Trim();
                        if (!string.IsNullOrEmpty(body))
                        {
                            chapters.Add(new GeneratedChapter
                            {
                                Selected = true,
                                SoChuong = currentNum++,
                                TenChuong = string.IsNullOrWhiteSpace(currentTitle) ? $"Chương {currentNum - 1}" : currentTitle.Trim(),
                                NoiDung = body
                            });
                        }
                        buffer.Clear();
                    }

                    foundHeading = true;
                    string parsedTitle = match.Groups[2].Success ? match.Groups[2].Value.Trim() : string.Empty;
                    currentTitle = string.IsNullOrWhiteSpace(parsedTitle) ? line.Trim() : parsedTitle;
                }
                else
                {
                    buffer.AppendLine(line);
                }
            }

            string remaining = buffer.ToString().Trim();
            if (!string.IsNullOrEmpty(remaining))
            {
                chapters.Add(new GeneratedChapter
                {
                    Selected = true,
                    SoChuong = currentNum,
                    TenChuong = string.IsNullOrWhiteSpace(currentTitle) ? $"Chương {currentNum}" : currentTitle.Trim(),
                    NoiDung = remaining
                });
            }

            return chapters;
        }

        public static List<GeneratedChapter> SplitAndFormatWithAi(
            string bookTitle,
            string bookAuthor,
            string rawText,
            int startingChapterNumber,
            string instruction,
            AiConfig config)
        {
            if (config == null || !config.HasApiKey)
                throw new InvalidOperationException("Chưa cấu hình API Key AI (Gemini hoặc OpenAI). Vui lòng nhập API Key để dùng tính năng AI.");
            if (string.IsNullOrWhiteSpace(rawText))
                throw new InvalidOperationException("Vui lòng nhập hoặc tải lên nội dung cần AI xử lý.");

            string clipped = rawText.Trim();
            if (clipped.Length > 80000)
                throw new InvalidOperationException("Văn bản quá dài cho một lượt AI (> 80.000 ký tự). Hãy chia nhỏ thành từng phần hoặc dùng chế độ tách nhanh theo tiêu đề.");

            string systemPrompt = "Bạn là trợ lý biên tập sách tiếng Việt chuyên nghiệp. Hãy trả về DUY NHẤT JSON hợp lệ dạng mảng các đối tượng: " +
                                  "[{\"tenChuong\": \"...\", \"noiDung\": \"...\"}]. Không thêm markdown ```json hay giải thích ngoài JSON.";

            var userPrompt = new StringBuilder();
            userPrompt.AppendLine($"Tên sách: {bookTitle}");
            if (!string.IsNullOrWhiteSpace(bookAuthor)) userPrompt.AppendLine($"Tác giả: {bookAuthor}");
            userPrompt.AppendLine("Nhiệm vụ: Tách văn bản thô dưới đây thành danh sách các chương mạch lạc, đặt tên chương ngắn gọn tự nhiên, chuẩn hóa ngắt đoạn và chính tả nhẹ (giữ nguyên ý nghĩa và nội dung gốc).");
            if (!string.IsNullOrWhiteSpace(instruction))
                userPrompt.AppendLine($"Yêu cầu bổ sung từ quản trị viên: {instruction.Trim()}");
            userPrompt.AppendLine("--- VĂN BẢN GỐC ---");
            userPrompt.AppendLine(clipped);

            string rawJson = CallAiModel(config, systemPrompt, userPrompt.ToString());
            return ParseChaptersFromAiJson(rawJson, startingChapterNumber);
        }

        public static List<GeneratedChapter> GenerateChaptersWithAi(
            string bookTitle,
            string bookAuthor,
            string genres,
            string description,
            string outlineOrTopic,
            int startingChapterNumber,
            int chapterCount,
            string styleNote,
            AiConfig config)
        {
            if (config == null || !config.HasApiKey)
                throw new InvalidOperationException("Chưa cấu hình API Key AI (Gemini hoặc OpenAI). Vui lòng nhập API Key để dùng tính năng AI.");
            if (chapterCount < 1 || chapterCount > 10)
                throw new InvalidOperationException("Số chương mỗi lượt tạo bằng AI phải từ 1 đến 10.");
            if (string.IsNullOrWhiteSpace(outlineOrTopic) && string.IsNullOrWhiteSpace(description))
                throw new InvalidOperationException("Vui lòng nhập chủ đề hoặc dàn ý để AI biên soạn nội dung.");

            string systemPrompt = "Bạn là tác giả & biên tập viên sách tiếng Việt chuyên nghiệp. Hãy trả về DUY NHẤT JSON hợp lệ dạng mảng các đối tượng: " +
                                  "[{\"tenChuong\": \"...\", \"noiDung\": \"...\"}]. Không thêm markdown ```json hay văn bản thừa.";

            var userPrompt = new StringBuilder();
            userPrompt.AppendLine($"Hãy viết {chapterCount} chương liên tiếp cho cuốn sách sau bằng tiếng Việt tự nhiên, rõ ràng, có chiều sâu:");
            userPrompt.AppendLine($"- Tên sách: {bookTitle}");
            if (!string.IsNullOrWhiteSpace(bookAuthor)) userPrompt.AppendLine($"- Tác giả: {bookAuthor}");
            if (!string.IsNullOrWhiteSpace(genres)) userPrompt.AppendLine($"- Thể loại: {genres}");
            if (!string.IsNullOrWhiteSpace(description)) userPrompt.AppendLine($"- Mô tả sách: {description}");
            userPrompt.AppendLine($"- Bắt đầu từ chương số: {startingChapterNumber}");
            if (!string.IsNullOrWhiteSpace(outlineOrTopic)) userPrompt.AppendLine($"- Chủ đề / dàn ý chi tiết: {outlineOrTopic.Trim()}");
            if (!string.IsNullOrWhiteSpace(styleNote)) userPrompt.AppendLine($"- Phong cách & độ dài mong muốn: {styleNote.Trim()}");
            userPrompt.AppendLine("Mỗi chương cần có tiêu đề súc tích và nội dung hoàn chỉnh, chia đoạn rõ ràng bằng \\n\\n.");

            string rawJson = CallAiModel(config, systemPrompt, userPrompt.ToString());
            return ParseChaptersFromAiJson(rawJson, startingChapterNumber);
        }

        private static string CallAiModel(AiConfig config, string systemPrompt, string userPrompt)
        {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            if (config.Provider.Equals("OpenAI", StringComparison.OrdinalIgnoreCase))
            {
                return CallOpenAiCompatible(config, systemPrompt, userPrompt);
            }
            return CallGemini(config, systemPrompt, userPrompt);
        }

        private static string CallGemini(AiConfig config, string systemPrompt, string userPrompt)
        {
            string model = string.IsNullOrWhiteSpace(config.Model) ? "gemini-3.5-flash-lite" : config.Model.Trim();
            string url = string.IsNullOrWhiteSpace(config.Endpoint)
                ? $"https://generativelanguage.googleapis.com/v1beta/models/{Uri.EscapeDataString(model)}:generateContent?key={Uri.EscapeDataString(config.ApiKey)}"
                : config.Endpoint;

            var payload = new
            {
                systemInstruction = new { parts = new[] { new { text = systemPrompt } } },
                contents = new[]
                {
                    new { role = "user", parts = new[] { new { text = userPrompt } } }
                },
                generationConfig = new
                {
                    temperature = 0.7,
                    responseMimeType = "application/json"
                }
            };

            string jsonBody = JsonConvert.SerializeObject(payload);
            using (var req = new HttpRequestMessage(HttpMethod.Post, url))
            {
                req.Content = new StringContent(jsonBody, Encoding.UTF8, "application/json");
                using (HttpResponseMessage resp = SharedHttpClient.SendAsync(req).GetAwaiter().GetResult())
                {
                    string respText = resp.Content.ReadAsStringAsync().GetAwaiter().GetResult();
                    if (!resp.IsSuccessStatusCode)
                    {
                        throw new InvalidOperationException($"Gemini API lỗi ({(int)resp.StatusCode}): {ExtractApiError(respText)}");
                    }

                    JObject root = JObject.Parse(respText);
                    string text = root["candidates"]?[0]?["content"]?["parts"]?[0]?["text"]?.ToString();
                    if (string.IsNullOrWhiteSpace(text))
                        throw new InvalidOperationException("Gemini API không trả về nội dung văn bản hợp lệ.");
                    return text;
                }
            }
        }

        private static string CallOpenAiCompatible(AiConfig config, string systemPrompt, string userPrompt)
        {
            string url = string.IsNullOrWhiteSpace(config.Endpoint)
                ? "https://api.openai.com/v1/chat/completions"
                : config.Endpoint;
            string model = string.IsNullOrWhiteSpace(config.Model) ? "gpt-4o-mini" : config.Model.Trim();

            var payload = new
            {
                model = model,
                temperature = 0.7,
                messages = new[]
                {
                    new { role = "system", content = systemPrompt },
                    new { role = "user", content = userPrompt }
                }
            };

            string jsonBody = JsonConvert.SerializeObject(payload);
            using (var req = new HttpRequestMessage(HttpMethod.Post, url))
            {
                req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", config.ApiKey);
                req.Content = new StringContent(jsonBody, Encoding.UTF8, "application/json");
                using (HttpResponseMessage resp = SharedHttpClient.SendAsync(req).GetAwaiter().GetResult())
                {
                    string respText = resp.Content.ReadAsStringAsync().GetAwaiter().GetResult();
                    if (!resp.IsSuccessStatusCode)
                    {
                        throw new InvalidOperationException($"OpenAI API lỗi ({(int)resp.StatusCode}): {ExtractApiError(respText)}");
                    }

                    JObject root = JObject.Parse(respText);
                    string text = root["choices"]?[0]?["message"]?["content"]?.ToString();
                    if (string.IsNullOrWhiteSpace(text))
                        throw new InvalidOperationException("OpenAI API không trả về nội dung hợp lệ.");
                    return text;
                }
            }
        }

        private static string ExtractApiError(string respText)
        {
            try
            {
                JObject obj = JObject.Parse(respText);
                string msg = obj["error"]?["message"]?.ToString() ?? obj["message"]?.ToString();
                if (!string.IsNullOrWhiteSpace(msg)) return msg;
            }
            catch { }
            return respText.Length > 250 ? respText.Substring(0, 250) : respText;
        }

        private static List<GeneratedChapter> ParseChaptersFromAiJson(string rawText, int startingChapterNumber)
        {
            string cleaned = StripCodeFences(rawText);
            JToken token;
            try
            {
                token = JToken.Parse(cleaned);
            }
            catch (JsonException)
            {
                int startBracket = cleaned.IndexOf('[');
                int endBracket = cleaned.LastIndexOf(']');
                if (startBracket >= 0 && endBracket > startBracket)
                {
                    cleaned = cleaned.Substring(startBracket, endBracket - startBracket + 1);
                    token = JToken.Parse(cleaned);
                }
                else
                {
                    throw new InvalidOperationException("AI trả về dữ liệu không đúng định dạng JSON mảng chương. Vui lòng thử lại.");
                }
            }

            JArray arr = token as JArray;
            if (arr == null && token is JObject obj && obj["chapters"] is JArray nested)
            {
                arr = nested;
            }
            if (arr == null || arr.Count == 0)
                throw new InvalidOperationException("AI không tạo được chương nào. Vui lòng thử lại với mô tả chi tiết hơn.");

            var result = new List<GeneratedChapter>();
            int num = Math.Max(1, startingChapterNumber);
            foreach (JToken item in arr)
            {
                string title = item["tenChuong"]?.ToString() ?? item["title"]?.ToString() ?? $"Chương {num}";
                string content = item["noiDung"]?.ToString() ?? item["content"]?.ToString() ?? string.Empty;
                if (string.IsNullOrWhiteSpace(content)) continue;

                result.Add(new GeneratedChapter
                {
                    Selected = true,
                    SoChuong = num++,
                    TenChuong = title.Trim(),
                    NoiDung = content.Trim()
                });
            }

            if (result.Count == 0)
                throw new InvalidOperationException("Các chương AI trả về đều không có nội dung.");

            return result;
        }

        private static string StripCodeFences(string text)
        {
            string s = (text ?? string.Empty).Trim();
            if (s.StartsWith("```"))
            {
                int firstNewline = s.IndexOf('\n');
                if (firstNewline >= 0) s = s.Substring(firstNewline + 1);
                if (s.EndsWith("```")) s = s.Substring(0, s.Length - 3);
            }
            return s.Trim();
        }

        public static BatchSaveResult SaveChaptersToBook(
            HttpServerUtility server,
            int bookId,
            IList<GeneratedChapter> chapters,
            bool overwriteExisting)
        {
            if (bookId <= 0) throw new InvalidOperationException("ID sách không hợp lệ.");
            if (chapters == null || chapters.Count == 0)
                throw new InvalidOperationException("Chưa có chương nào để lưu.");

            var toSave = chapters.Where(c => c != null && c.Selected && c.SoChuong > 0 && !string.IsNullOrWhiteSpace(c.NoiDung))
                                 .OrderBy(c => c.SoChuong)
                                 .ToList();
            if (toSave.Count == 0)
                throw new InvalidOperationException("Không có chương hợp lệ nào được chọn để lưu.");

            var createdFiles = new List<string>();
            var result = new BatchSaveResult();

            using (var con = new SqlConnection(ReadingAccess.ConnectionString))
            {
                con.Open();
                using (var tx = con.BeginTransaction())
                {
                    try
                    {
                        using (var checkBook = new SqlCommand("SELECT COUNT(*) FROM Sach WHERE IDSach = @IDSach", con, tx))
                        {
                            checkBook.Parameters.AddWithValue("@IDSach", bookId);
                            if (Convert.ToInt32(checkBook.ExecuteScalar()) != 1)
                                throw new InvalidOperationException("Không tìm thấy sách được chọn.");
                        }

                        foreach (GeneratedChapter chap in toSave)
                        {
                            int? existingId = null;
                            using (var findCmd = new SqlCommand("SELECT IDNoiDung FROM NoiDungSach WHERE IDSach = @IDSach AND SoChuong = @SoChuong", con, tx))
                            {
                                findCmd.Parameters.AddWithValue("@IDSach", bookId);
                                findCmd.Parameters.AddWithValue("@SoChuong", chap.SoChuong);
                                object scalar = findCmd.ExecuteScalar();
                                if (scalar != null && scalar != DBNull.Value)
                                    existingId = Convert.ToInt32(scalar);
                            }

                            if (existingId.HasValue && !overwriteExisting)
                            {
                                result.SkippedCount++;
                                result.Notes.Add($"Bỏ qua chương {chap.SoChuong} (đã tồn tại).");
                                continue;
                            }

                            string relFolder = $"~/BookContent/Sach_{bookId}/Chuong_{chap.SoChuong}/";
                            string physFolder = server.MapPath(relFolder);
                            Directory.CreateDirectory(physFolder);

                            string fileName = $"content_{Guid.NewGuid():N}.txt";
                            string physFile = Path.Combine(physFolder, fileName);
                            string dbPath = $"/BookContent/Sach_{bookId}/Chuong_{chap.SoChuong}/{fileName}";

                            File.WriteAllText(physFile, chap.NoiDung, Encoding.UTF8);
                            createdFiles.Add(physFile);

                            if (existingId.HasValue)
                            {
                                using (var upd = new SqlCommand(@"UPDATE NoiDungSach
                                    SET TenChuong = @TenChuong,
                                        LoaiNoiDung = 'File',
                                        DuongDan = @DuongDan,
                                        NoiDungText = NULL,
                                        NgayTao = GETDATE()
                                    WHERE IDNoiDung = @IDNoiDung", con, tx))
                                {
                                    upd.Parameters.AddWithValue("@TenChuong", string.IsNullOrWhiteSpace(chap.TenChuong) ? (object)DBNull.Value : chap.TenChuong.Trim());
                                    upd.Parameters.AddWithValue("@DuongDan", dbPath);
                                    upd.Parameters.AddWithValue("@IDNoiDung", existingId.Value);
                                    upd.ExecuteNonQuery();
                                }
                                result.Notes.Add($"Đã ghi đè chương {chap.SoChuong}: {chap.TenChuong}");
                            }
                            else
                            {
                                using (var ins = new SqlCommand(@"INSERT INTO NoiDungSach (IDSach, SoChuong, TenChuong, LoaiNoiDung, DuongDan, NgayTao)
                                    VALUES (@IDSach, @SoChuong, @TenChuong, 'File', @DuongDan, GETDATE())", con, tx))
                                {
                                    ins.Parameters.AddWithValue("@IDSach", bookId);
                                    ins.Parameters.AddWithValue("@SoChuong", chap.SoChuong);
                                    ins.Parameters.AddWithValue("@TenChuong", string.IsNullOrWhiteSpace(chap.TenChuong) ? (object)DBNull.Value : chap.TenChuong.Trim());
                                    ins.Parameters.AddWithValue("@DuongDan", dbPath);
                                    ins.ExecuteNonQuery();
                                }
                                result.Notes.Add($"Đã thêm chương {chap.SoChuong}: {chap.TenChuong}");
                            }
                            result.SavedCount++;
                        }

                        tx.Commit();
                        return result;
                    }
                    catch
                    {
                        try { tx.Rollback(); } catch { }
                        foreach (string file in createdFiles)
                        {
                            try { if (File.Exists(file)) File.Delete(file); } catch { }
                        }
                        throw;
                    }
                }
            }
        }

    }
}
