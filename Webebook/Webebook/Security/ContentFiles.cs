using System;
using System.IO;
using System.Web;

namespace Webebook.Security
{
    public static class ContentFiles
    {
        // Keep existing upload/edit paths working. IIS denies all HTTP access to this directory.
        public static string ResolvePath(HttpServerUtility server, string storedPath)
        {
            if (string.IsNullOrWhiteSpace(storedPath)) throw new HttpException(404, "Không tìm thấy nội dung.");
            string path = storedPath.Trim();
            if (path.StartsWith("~/", StringComparison.Ordinal)) path = path.Substring(1);
            if (!path.StartsWith("/BookContent/", StringComparison.OrdinalIgnoreCase) ||
                path.IndexOfAny(new[] { '\\', ':', '%', '?', '#', '\0' }) >= 0)
                throw new HttpException(404, "Không tìm thấy nội dung.");
            string root = Path.GetFullPath(server.MapPath("~/BookContent/"));
            string physical = Path.GetFullPath(Path.Combine(root, path.Substring("/BookContent/".Length).Replace('/', Path.DirectorySeparatorChar)));
            string boundary = root.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
            if (!physical.StartsWith(boundary, StringComparison.OrdinalIgnoreCase))
                throw new HttpException(404, "Không tìm thấy nội dung.");
            // Never follow an uploaded junction/symlink outside the private tree.
            for (string current = physical; current.Length >= root.Length; current = Path.GetDirectoryName(current))
            {
                if ((File.Exists(current) || Directory.Exists(current)) &&
                    (File.GetAttributes(current) & FileAttributes.ReparsePoint) != 0)
                    throw new HttpException(404, "Không tìm thấy nội dung.");
                if (string.Equals(current.TrimEnd(Path.DirectorySeparatorChar), root.TrimEnd(Path.DirectorySeparatorChar), StringComparison.OrdinalIgnoreCase)) break;
            }
            return physical;
        }
    }
}
