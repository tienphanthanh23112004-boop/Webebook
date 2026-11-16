using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Linq;
using Webebook.Security;

namespace Webebook.Services
{
    public sealed class PurchaseItem
    {
        public int BookId { get; set; }
        public int Quantity { get; set; }
        public decimal ExpectedPrice { get; set; }
    }

    public static class CheckoutService
    {
        public static bool DemoEnabled
        {
            get { return string.Equals(ConfigurationManager.AppSettings["Checkout.PaymentMode"], "Demo", StringComparison.Ordinal); }
        }

        // Demo only: no bank/card API is called and no real funds are charged.
        // The stock triggers, order, bookshelf, and cart changes all commit together.
        public static int CompleteDemoPurchase(int userId, IList<PurchaseItem> items, decimal expectedTotal, IList<int> cartIds)
        {
            if (!DemoEnabled) throw new InvalidOperationException("Thanh toán tự động hiện chưa khả dụng. Vui lòng thử lại sau.");
            if (userId <= 0 || items == null || items.Count == 0 || items.Count > 50 ||
                items.Any(i => i.BookId <= 0 || i.Quantity != 1 || i.ExpectedPrice < 0) ||
                items.Select(i => i.BookId).Distinct().Count() != items.Count)
                throw new InvalidOperationException("Mỗi sách điện tử chỉ mua một quyền đọc cho tài khoản. Vui lòng kiểm tra giỏ hàng.");

            using (var con = new SqlConnection(ReadingAccess.ConnectionString))
            {
                con.Open();
                using (var tx = con.BeginTransaction())
                {
                    try
                    {
                        using (var active = new SqlCommand(@"SELECT COUNT(*) FROM NguoiDung WITH (UPDLOCK,HOLDLOCK)
                            WHERE IDNguoiDung=@UserId AND ISNULL(TrangThai,'Active')='Active'", con, tx))
                        {
                            active.Parameters.AddWithValue("@UserId", userId);
                            if (Convert.ToInt32(active.ExecuteScalar()) != 1)
                                throw new InvalidOperationException("Tài khoản không còn hoạt động. Vui lòng đăng nhập lại.");
                        }
                        using (var migration = new SqlCommand(@"SELECT COUNT(*) FROM sys.triggers
                            WHERE name IN ('trg_ChiTietDonHang_Insert','trg_ChiTietDonHang_Update','trg_ChiTietDonHang_Delete','trg_DonHang_StockStatus') AND is_disabled=0", con, tx))
                        {
                            if (Convert.ToInt32(migration.ExecuteScalar()) != 4)
                                throw new InvalidOperationException("Thanh toán tạm thời chưa sẵn sàng. Vui lòng liên hệ hỗ trợ.");
                        }

                        decimal total = 0;
                        // Lock in a consistent order, so two buyers cannot purchase the last copy together.
                        foreach (var item in items.OrderBy(i => i.BookId))
                        {
                            decimal price;
                            int stock;
                            string title;
                            using (var verify = new SqlCommand("SELECT GiaSach,SoLuongTon,TenSach FROM Sach WITH (UPDLOCK,HOLDLOCK) WHERE IDSach=@BookId", con, tx))
                            {
                                verify.Parameters.AddWithValue("@BookId", item.BookId);
                                using (var reader = verify.ExecuteReader())
                                {
                                    if (!reader.Read() || reader["GiaSach"] == DBNull.Value)
                                        throw new InvalidOperationException("Một sách trong đơn không còn khả dụng. Vui lòng tải lại giỏ hàng.");
                                    price = Convert.ToDecimal(reader["GiaSach"]);
                                    stock = Convert.ToInt32(reader["SoLuongTon"]);
                                    title = Convert.ToString(reader["TenSach"]);
                                }
                            }
                            if (stock < 1) throw new InvalidOperationException("Sách “" + title + "” đã hết số lượng. Đơn chưa được thanh toán.");
                            if (price < 0 || price != item.ExpectedPrice)
                                throw new InvalidOperationException("Giá sách đã thay đổi. Vui lòng tải lại trang để xác nhận mức giá mới.");
                            using (var owned = new SqlCommand("SELECT COUNT(*) FROM (" + ReadingAccess.OwnedBooksSql + ") owned WHERE IDSach=@BookId", con, tx))
                            {
                                owned.Parameters.AddWithValue("@UserId", userId);
                                owned.Parameters.AddWithValue("@BookId", item.BookId);
                                if (Convert.ToInt32(owned.ExecuteScalar()) > 0)
                                    throw new InvalidOperationException("Bạn đã sở hữu sách “" + title + "”. Hãy mở tủ sách để đọc.");
                            }
                            total += price;
                        }
                        if (total != expectedTotal) throw new InvalidOperationException("Tổng tiền đã thay đổi. Vui lòng tải lại trang thanh toán.");

                        string cartParameters = null;
                        if (cartIds != null)
                        {
                            if (cartIds.Count != items.Count || cartIds.Any(id => id <= 0) || cartIds.Distinct().Count() != cartIds.Count)
                                throw new InvalidOperationException("Giỏ hàng đã thay đổi. Vui lòng chọn lại sách.");
                            cartParameters = string.Join(",", cartIds.Select((id, index) => "@Cart" + index));
                            using (var cart = new SqlCommand("SELECT IDSach,SoLuong FROM GioHang WITH (UPDLOCK,HOLDLOCK) WHERE IDNguoiDung=@UserId AND IDGioHang IN (" + cartParameters + ")", con, tx))
                            {
                                AddCartParameters(cart, userId, cartIds);
                                var actual = new List<int>();
                                using (var reader = cart.ExecuteReader())
                                {
                                    while (reader.Read())
                                    {
                                        if (Convert.ToInt32(reader["SoLuong"]) != 1) throw new InvalidOperationException("Số lượng trong giỏ hàng không hợp lệ.");
                                        actual.Add(Convert.ToInt32(reader["IDSach"]));
                                    }
                                }
                                if (!actual.OrderBy(id => id).SequenceEqual(items.Select(i => i.BookId).OrderBy(id => id)))
                                    throw new InvalidOperationException("Giỏ hàng đã thay đổi. Vui lòng chọn lại sách.");
                            }
                        }

                        int orderId;
                        using (var order = new SqlCommand(@"INSERT INTO DonHang (IDNguoiDung,NgayDat,SoTien,TrangThaiThanhToan,PhuongThucThanhToan)
                            OUTPUT INSERTED.IDDonHang VALUES (@UserId,GETDATE(),@Total,'Completed','Demo')", con, tx))
                        {
                            order.Parameters.AddWithValue("@UserId", userId);
                            order.Parameters.AddWithValue("@Total", total);
                            orderId = Convert.ToInt32(order.ExecuteScalar());
                        }
                        foreach (var item in items.OrderBy(i => i.BookId))
                        {
                            // The insert trigger subtracts stock exactly once; do not also UPDATE Sach here.
                            using (var detail = new SqlCommand(@"INSERT INTO ChiTietDonHang (IDDonHang,IDSach,SoLuong,Gia)
                                VALUES (@OrderId,@BookId,1,@Price)", con, tx))
                            {
                                detail.Parameters.AddWithValue("@OrderId", orderId);
                                detail.Parameters.AddWithValue("@BookId", item.BookId);
                                detail.Parameters.AddWithValue("@Price", item.ExpectedPrice);
                                detail.ExecuteNonQuery();
                            }
                            using (var shelf = new SqlCommand(@"INSERT INTO TuSach (IDNguoiDung,IDSach,NgayThem,ViTriDoc)
                                SELECT @UserId,@BookId,GETDATE(),NULL WHERE NOT EXISTS (
                                    SELECT 1 FROM TuSach WHERE IDNguoiDung=@UserId AND IDSach=@BookId)", con, tx))
                            {
                                shelf.Parameters.AddWithValue("@UserId", userId);
                                shelf.Parameters.AddWithValue("@BookId", item.BookId);
                                shelf.ExecuteNonQuery();
                            }
                        }
                        if (cartIds != null)
                        {
                            using (var remove = new SqlCommand("DELETE FROM GioHang WHERE IDNguoiDung=@UserId AND IDGioHang IN (" + cartParameters + ")", con, tx))
                            {
                                AddCartParameters(remove, userId, cartIds);
                                remove.ExecuteNonQuery();
                            }
                        }
                        tx.Commit();
                        return orderId;
                    }
                    catch
                    {
                        try { tx.Rollback(); } catch (InvalidOperationException) { }
                        throw;
                    }
                }
            }
        }

        private static void AddCartParameters(SqlCommand command, int userId, IList<int> ids)
        {
            command.Parameters.AddWithValue("@UserId", userId);
            for (int index = 0; index < ids.Count; index++) command.Parameters.AddWithValue("@Cart" + index, ids[index]);
        }
    }
}
