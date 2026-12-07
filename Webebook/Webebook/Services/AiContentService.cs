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

    public sealed class ComicAiAnalysis
    {
        public string TenChuong { get; set; }
        public string TomTat { get; set; }
        public string NoiDungOcr { get; set; }
        public int ImageCount { get; set; }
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

            if (chapters.Count == 1 && !foundHeading && normalized.Length > 6000)
            {
                return SplitLongPlainTextByLength(normalized, startNum, 3500);
            }

            return chapters;
        }

        private static List<GeneratedChapter> SplitLongPlainTextByLength(string text, int startNum, int targetChars)
        {
            var paragraphs = Regex.Split(text.Trim(), @"\n\s*\n");
            var chapters = new List<GeneratedChapter>();
            var sb = new StringBuilder();
            int index = startNum;

            foreach (string para in paragraphs)
            {
                string trimmed = para.Trim();
                if (string.IsNullOrEmpty(trimmed)) continue;

                if (sb.Length > 0 && sb.Length + trimmed.Length > targetChars)
                {
                    chapters.Add(new GeneratedChapter
                    {
                        Selected = true,
                        SoChuong = index,
                        TenChuong = $"Phần {index - startNum + 1}",
                        NoiDung = sb.ToString().Trim()
                    });
                    index++;
                    sb.Clear();
                }
                if (sb.Length > 0) sb.AppendLine().AppendLine();
                sb.Append(trimmed);
            }

            if (sb.Length > 0)
            {
                chapters.Add(new GeneratedChapter
                {
                    Selected = true,
                    SoChuong = index,
                    TenChuong = $"Phần {index - startNum + 1}",
                    NoiDung = sb.ToString().Trim()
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

        public static ComicAiAnalysis AnalyzeComicImagesWithAi(
            HttpServerUtility server,
            string orderedTempFileNames,
            string bookTitle,
            AiConfig config)
        {
            if (server == null) throw new InvalidOperationException("Không xác định được thư mục ứng dụng.");
            if (config == null || !config.HasApiKey)
                throw new InvalidOperationException("Chưa cấu hình API Key AI (Gemini hoặc OpenAI).");

            var names = (orderedTempFileNames ?? string.Empty)
                .Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries)
                .Select(name => Path.GetFileName(name.Trim()))
                .Where(name => !string.IsNullOrWhiteSpace(name))
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .Take(6)
                .ToList();

            if (names.Count == 0)
                throw new InvalidOperationException("Hãy tải lên ít nhất một ảnh trước khi dùng AI.");

            var images = new List<Tuple<string, byte[]>>();
            foreach (string name in names)
            {
                string extension = Path.GetExtension(name).ToLowerInvariant();
                if (!AllowedImageExtensions.Contains(extension))
                    throw new InvalidOperationException($"Ảnh '{name}' có định dạng không được hỗ trợ.");

                string physicalPath = server.MapPath("~/Uploads/Temp/" + name);
                if (string.IsNullOrWhiteSpace(physicalPath) || !File.Exists(physicalPath))
                    throw new InvalidOperationException($"Không tìm thấy ảnh tạm '{name}'. Vui lòng tải lại ảnh.");

                byte[] bytes = File.ReadAllBytes(physicalPath);
                if (bytes.Length == 0 || bytes.Length > 8 * 1024 * 1024)
                    throw new InvalidOperationException($"Ảnh '{name}' phải có dung lượng từ 1 byte đến 8MB để AI phân tích.");
                images.Add(Tuple.Create(GetImageMimeType(extension), bytes));
            }

            string systemPrompt = "Bạn là trợ lý biên tập truyện tranh tiếng Việt. Phân tích các trang ảnh được cung cấp và trả về DUY NHẤT JSON hợp lệ dạng object: "
                + "{\"tenChuong\":\"...\",\"tomTat\":\"...\",\"noiDungOcr\":\"...\"}. "
                + "Không bịa thêm chi tiết không nhìn thấy. Nếu không đọc được chữ, để noiDungOcr là chuỗi rỗng.";
            var userPrompt = new StringBuilder();
            userPrompt.AppendLine($"Tên sách: {bookTitle ?? string.Empty}");
            userPrompt.AppendLine("Hãy đặt tên chương ngắn gọn dựa trên nội dung nhìn thấy, tóm tắt các diễn biến chính và OCR phần chữ có thể đọc được.");
            userPrompt.AppendLine("Đây là các trang đại diện của cùng một chương truyện tranh.");

            string rawJson = CallComicVisionModel(config, systemPrompt, userPrompt.ToString(), images);
            string cleaned = StripCodeFences(rawJson);
            JObject result;
            try
            {
                result = JObject.Parse(cleaned);
            }
            catch (JsonException)
            {
                int start = cleaned.IndexOf('{');
                int end = cleaned.LastIndexOf('}');
                if (start < 0 || end <= start) throw new InvalidOperationException("AI trả về dữ liệu phân tích ảnh không hợp lệ.");
                result = JObject.Parse(cleaned.Substring(start, end - start + 1));
            }

            return new ComicAiAnalysis
            {
                TenChuong = (result["tenChuong"] ?? result["title"])?.ToString()?.Trim(),
                TomTat = (result["tomTat"] ?? result["summary"])?.ToString()?.Trim(),
                NoiDungOcr = (result["noiDungOcr"] ?? result["ocrText"] ?? result["content"])?.ToString()?.Trim(),
                ImageCount = images.Count
            };
        }

        private static string CallComicVisionModel(
            AiConfig config,
            string systemPrompt,
            string userPrompt,
            IList<Tuple<string, byte[]>> images)
        {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            if (config.Provider.Equals("OpenAI", StringComparison.OrdinalIgnoreCase))
            {
                var content = new JArray(new JObject { ["type"] = "text", ["text"] = userPrompt });
                foreach (var image in images)
                {
                    content.Add(new JObject
                    {
                        ["type"] = "image_url",
                        ["image_url"] = new JObject { ["url"] = "data:" + image.Item1 + ";base64," + Convert.ToBase64String(image.Item2) }
                    });
                }

                var openAiPayload = new JObject
                {
                    ["model"] = string.IsNullOrWhiteSpace(config.Model) ? "gpt-4o-mini" : config.Model.Trim(),
                    ["temperature"] = 0.2,
                    ["messages"] = new JArray
                    {
                        new JObject { ["role"] = "system", ["content"] = systemPrompt },
                        new JObject { ["role"] = "user", ["content"] = content }
                    }
                };
                string url = string.IsNullOrWhiteSpace(config.Endpoint) ? "https://api.openai.com/v1/chat/completions" : config.Endpoint;
                return SendVisionRequest(config, url, openAiPayload, "choices[0].message.content");
            }

            var parts = new JArray(new JObject { ["text"] = userPrompt });
            foreach (var image in images)
            {
                parts.Add(new JObject
                {
                    ["inlineData"] = new JObject
                    {
                        ["mimeType"] = image.Item1,
                        ["data"] = Convert.ToBase64String(image.Item2)
                    }
                });
            }

            var geminiPayload = new JObject
            {
                ["systemInstruction"] = new JObject { ["parts"] = new JArray(new JObject { ["text"] = systemPrompt }) },
                ["contents"] = new JArray(new JObject { ["role"] = "user", ["parts"] = parts }),
                ["generationConfig"] = new JObject { ["temperature"] = 0.2, ["responseMimeType"] = "application/json" }
            };
            string model = string.IsNullOrWhiteSpace(config.Model) ? "gemini-3.5-flash-lite" : config.Model.Trim();
            string geminiUrl = string.IsNullOrWhiteSpace(config.Endpoint)
                ? $"https://generativelanguage.googleapis.com/v1beta/models/{Uri.EscapeDataString(model)}:generateContent?key={Uri.EscapeDataString(config.ApiKey)}"
                : config.Endpoint;
            return SendVisionRequest(config, geminiUrl, geminiPayload, "candidates[0].content.parts[0].text");
        }

        private static string SendVisionRequest(AiConfig config, string url, JObject payload, string responsePath)
        {
            const int maxAttempts = 3;
            for (int attempt = 1; attempt <= maxAttempts; attempt++)
            {
                using (var req = new HttpRequestMessage(HttpMethod.Post, url))
                {
                    if (config.Provider.Equals("OpenAI", StringComparison.OrdinalIgnoreCase))
                        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", config.ApiKey);
                    req.Content = new StringContent(payload.ToString(Formatting.None), Encoding.UTF8, "application/json");
                    using (HttpResponseMessage resp = SharedHttpClient.SendAsync(req).GetAwaiter().GetResult())
                    {
                        string responseText = resp.Content.ReadAsStringAsync().GetAwaiter().GetResult();
                        if (!resp.IsSuccessStatusCode)
                        {
                            bool retryable = (int)resp.StatusCode == 429 || (int)resp.StatusCode == 503;
                            if (retryable && attempt < maxAttempts)
                            {
                                System.Threading.Thread.Sleep(attempt == 1 ? 1500 : 4000);
                                continue;
                            }
                            string detail = ExtractApiError(responseText);
                            if ((int)resp.StatusCode == 503)
                                throw new InvalidOperationException("Dịch vụ AI đang quá tải sau nhiều lần thử. Vui lòng thử lại sau ít phút.");
                            throw new InvalidOperationException($"API AI lỗi ({(int)resp.StatusCode}): {detail}");
                        }

                        JObject root = JObject.Parse(responseText);
                        string text = root.SelectToken(responsePath)?.ToString();
                        if (string.IsNullOrWhiteSpace(text)) throw new InvalidOperationException("AI không trả về kết quả phân tích ảnh.");
                        return text;
                    }
                }
            }

            throw new InvalidOperationException("Không thể kết nối dịch vụ AI.");
        }

        private static string GetImageMimeType(string extension)
        {
            switch (extension)
            {
                case ".jpg":
                case ".jpeg": return "image/jpeg";
                case ".gif": return "image/gif";
                default: return "image/png";
            }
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

        public static BatchSaveResult ImportComicZipToBook(
            HttpServerUtility server,
            Stream zipStream,
            int bookId,
            int startingChapterNumber,
            bool overwriteExisting)
        {
            if (bookId <= 0) throw new InvalidOperationException("ID sách không hợp lệ.");
            if (zipStream == null) throw new InvalidOperationException("Không tìm thấy file ZIP.");

            var groupedEntries = new Dictionary<string, List<ZipArchiveEntry>>(StringComparer.OrdinalIgnoreCase);
            var createdFiles = new List<string>();
            var result = new BatchSaveResult();

            using (var archive = new ZipArchive(zipStream, ZipArchiveMode.Read, leaveOpen: true))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    if (string.IsNullOrEmpty(entry.Name) || entry.Length <= 0) continue;
                    string ext = Path.GetExtension(entry.Name).ToLowerInvariant();
                    if (!AllowedImageExtensions.Contains(ext)) continue;

                    string fullName = entry.FullName.Replace('\\', '/').Trim('/');
                    string[] parts = fullName.Split(new[] { '/' }, StringSplitOptions.RemoveEmptyEntries);
                    string folderKey = parts.Length > 1 ? parts[parts.Length - 2] : $"Chuong_{startingChapterNumber}";

                    if (!groupedEntries.ContainsKey(folderKey))
                        groupedEntries[folderKey] = new List<ZipArchiveEntry>();
                    groupedEntries[folderKey].Add(entry);
                }

                if (groupedEntries.Count == 0)
                    throw new InvalidOperationException("File ZIP không chứa ảnh hợp lệ (.jpg, .jpeg, .png, .gif).");

                var orderedFolders = groupedEntries.Keys
                    .OrderBy(k => ExtractLeadingNumber(k) ?? int.MaxValue)
                    .ThenBy(k => k, StringComparer.OrdinalIgnoreCase)
                    .ToList();

                using (var con = new SqlConnection(ReadingAccess.ConnectionString))
                {
                    con.Open();
                    using (var tx = con.BeginTransaction())
                    {
                        try
                        {
                            int nextSequential = Math.Max(1, startingChapterNumber);
                            foreach (string folder in orderedFolders)
                            {
                                int? detectedNum = ExtractLeadingNumber(folder);
                                int chapNum = detectedNum.HasValue && detectedNum.Value > 0 ? detectedNum.Value : nextSequential;
                                nextSequential = Math.Max(nextSequential, chapNum) + 1;

                                int? existingId = null;
                                using (var findCmd = new SqlCommand("SELECT IDNoiDung FROM NoiDungSach WHERE IDSach = @IDSach AND SoChuong = @SoChuong", con, tx))
                                {
                                    findCmd.Parameters.AddWithValue("@IDSach", bookId);
                                    findCmd.Parameters.AddWithValue("@SoChuong", chapNum);
                                    object scalar = findCmd.ExecuteScalar();
                                    if (scalar != null && scalar != DBNull.Value) existingId = Convert.ToInt32(scalar);
                                }

                                if (existingId.HasValue && !overwriteExisting)
                                {
                                    result.SkippedCount++;
                                    result.Notes.Add($"Bỏ qua chương {chapNum} ({folder}) vì đã tồn tại.");
                                    continue;
                                }

                                string relFolder = $"~/BookContent/Sach_{bookId}/Chuong_{chapNum}/";
                                string physFolder = server.MapPath(relFolder);
                                string folderBoundary = Path.GetFullPath(physFolder).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
                                Directory.CreateDirectory(physFolder);

                                var orderedPages = groupedEntries[folder]
                                    .OrderBy(e => ExtractLeadingNumber(e.Name) ?? int.MaxValue)
                                    .ThenBy(e => e.Name, StringComparer.OrdinalIgnoreCase)
                                    .ToList();

                                var dbPaths = new List<string>();
                                int pageIndex = 1;
                                foreach (ZipArchiveEntry pageEntry in orderedPages)
                                {
                                    string ext = Path.GetExtension(pageEntry.Name).ToLowerInvariant();
                                    string outFileName = $"page_{pageIndex:D3}{ext}";
                                    string outPhysPath = Path.GetFullPath(Path.Combine(physFolder, outFileName));
                                    if (!outPhysPath.StartsWith(folderBoundary, StringComparison.OrdinalIgnoreCase))
                                        throw new InvalidOperationException("Đường dẫn trong file ZIP không hợp lệ.");

                                    using (Stream entryStream = pageEntry.Open())
                                    using (FileStream fs = File.Create(outPhysPath))
                                    {
                                        entryStream.CopyTo(fs);
                                    }
                                    createdFiles.Add(outPhysPath);
                                    dbPaths.Add($"/BookContent/Sach_{bookId}/Chuong_{chapNum}/{outFileName}");
                                    pageIndex++;
                                }

                                string joinedPaths = string.Join(",", dbPaths);
                                if (existingId.HasValue)
                                {
                                    using (var upd = new SqlCommand(@"UPDATE NoiDungSach
                                        SET TenChuong = @TenChuong, LoaiNoiDung = 'Image', DuongDan = @DuongDan, NoiDungText = NULL, NgayTao = GETDATE()
                                        WHERE IDNoiDung = @IDNoiDung", con, tx))
                                    {
                                        upd.Parameters.AddWithValue("@TenChuong", folder);
                                        upd.Parameters.AddWithValue("@DuongDan", joinedPaths);
                                        upd.Parameters.AddWithValue("@IDNoiDung", existingId.Value);
                                        upd.ExecuteNonQuery();
                                    }
                                }
                                else
                                {
                                    using (var ins = new SqlCommand(@"INSERT INTO NoiDungSach (IDSach, SoChuong, TenChuong, LoaiNoiDung, DuongDan, NgayTao)
                                        VALUES (@IDSach, @SoChuong, @TenChuong, 'Image', @DuongDan, GETDATE())", con, tx))
                                    {
                                        ins.Parameters.AddWithValue("@IDSach", bookId);
                                        ins.Parameters.AddWithValue("@SoChuong", chapNum);
                                        ins.Parameters.AddWithValue("@TenChuong", folder);
                                        ins.Parameters.AddWithValue("@DuongDan", joinedPaths);
                                        ins.ExecuteNonQuery();
                                    }
                                }

                                result.SavedCount++;
                                result.Notes.Add($"Đã nhập chương {chapNum} ({folder}): {dbPaths.Count} trang ảnh.");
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

        private static int? ExtractLeadingNumber(string text)
        {
            if (string.IsNullOrWhiteSpace(text)) return null;
            Match m = Regex.Match(text, @"\d+");
            if (m.Success && int.TryParse(m.Value, out int val)) return val;
            return null;
        }
    }
}
