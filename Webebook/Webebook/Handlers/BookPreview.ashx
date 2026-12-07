<%@ WebHandler Language="C#" Class="BookPreview" %>
using System;
using System.Data.SqlClient;
using System.IO;
using System.Web;
using Webebook.Security;
public class BookPreview : IHttpHandler {
 public bool IsReusable { get { return false; } }
 public void ProcessRequest(HttpContext context) {
  context.Response.ContentType="text/html; charset=utf-8";
  context.Response.Headers["X-Content-Type-Options"]="nosniff";
  context.Response.Headers["Content-Security-Policy"]="default-src 'none'; style-src 'unsafe-inline'; img-src data:; base-uri 'none'";
  ReadingAccess.NoStore(context.Response);
  if(context.Request.HttpMethod!="GET") { context.Response.StatusCode=405; return; }
  int book; if(!int.TryParse(context.Request.QueryString["id"],out book)||book<=0) {context.Response.StatusCode=400; return;}
  try {
   string title="",text="",type="",paths="";
   using(var con=new SqlConnection(ReadingAccess.ConnectionString))
   using(var cmd=new SqlCommand(@"SELECT TOP(1) s.TenSach,n.LoaiNoiDung,n.NoiDungText,n.DuongDan FROM Sach s JOIN NoiDungSach n ON n.IDSach=s.IDSach WHERE s.IDSach=@Book ORDER BY n.SoChuong",con)) {
    cmd.Parameters.AddWithValue("@Book",book);con.Open();using(var r=cmd.ExecuteReader()) {if(!r.Read()){context.Response.StatusCode=404;return;}title=Convert.ToString(r[0]);type=Convert.ToString(r[1]);text=Convert.ToString(r[2]);paths=Convert.ToString(r[3]);}
   }
   string body="";
   if(type.Equals("File",StringComparison.OrdinalIgnoreCase)) {
    string physical=ContentFiles.ResolvePath(context.Server,paths);
    if(Path.GetExtension(physical).Equals(".txt",StringComparison.OrdinalIgnoreCase)) using(var reader=new StreamReader(physical)) {char[] buffer=new char[800];int length=reader.ReadBlock(buffer,0,800);text=new string(buffer,0,length);}
   }
   if(type.Equals("Image",StringComparison.OrdinalIgnoreCase)) {
    string physical=ContentFiles.ResolvePath(context.Server,paths.Split(',')[0].Trim());
    using(var source=System.Drawing.Image.FromFile(physical)) {
     if((long)source.Width*source.Height>40000000)throw new InvalidOperationException();
     int width=Math.Min(480,source.Width),height=Math.Max(1,(int)((double)source.Height*width/source.Width));
     using(var bitmap=new System.Drawing.Bitmap(width,Math.Min(height,640)))using(var g=System.Drawing.Graphics.FromImage(bitmap))using(var font=new System.Drawing.Font("Arial",16))using(var ms=new MemoryStream()){
      g.Clear(System.Drawing.Color.White);g.DrawImage(source,0,0,width,height);
      g.FillRectangle(System.Drawing.Brushes.White,0,bitmap.Height-40,width,40);g.DrawString("WEBEBOOK - XEM THU",font,System.Drawing.Brushes.Black,10,bitmap.Height-32);
      bitmap.Save(ms,System.Drawing.Imaging.ImageFormat.Png);body="<img alt='Trang xem thử' style='max-width:100%' src='data:image/png;base64,"+Convert.ToBase64String(ms.ToArray())+"'>";
     }
    }
   } else {text=text.Length>800?text.Substring(0,800):text;body="<p style='white-space:pre-wrap'>"+HttpUtility.HtmlEncode(string.IsNullOrWhiteSpace(text)?"Chưa có bản xem thử dạng văn bản cho sách này.":text)+"</p>";}
   context.Response.Write("<!doctype html><html lang='vi'><meta name='viewport' content='width=device-width,initial-scale=1'><meta charset='utf-8'><title>Xem thử sách</title><body style='max-width:720px;margin:32px auto;padding:16px;font:18px/1.7 Arial;color:#172333'><h1>"+HttpUtility.HtmlEncode(title)+"</h1><p>Bản xem thử · Trích đoạn chương đầu</p>"+body+"<p>Hết phần xem thử. Mua sách để đọc đầy đủ.</p></body></html>");
  }catch(Exception ex){System.Diagnostics.Trace.TraceError("Book preview: {0}",ex);context.Response.StatusCode=503;context.Response.Write("Chưa thể tải bản xem thử.");}
 }
}
