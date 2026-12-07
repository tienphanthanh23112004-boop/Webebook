<%@ Page Title="Thanh toán" Language="C#" MasterPageFile="~/WebForm/User/User.Master" AutoEventWireup="true" CodeBehind="thanhtoan.aspx.cs" Inherits="Webebook.WebForm.User.thanhtoan" %>
<asp:Content ID="Content1" ContentPlaceHolderID="head" runat="server">
    <link href="<%: ResolveUrl("~/Content/Styles/checkout.css") %>" rel="stylesheet" />
</asp:Content>
<asp:Content ID="Content2" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="max-w-5xl mx-auto">
        <p class="text-sm text-gray-500 mb-3">Giỏ hàng <i class="fas fa-chevron-right mx-2" aria-hidden="true"></i> Thanh toán &amp; giao sách <i class="fas fa-chevron-right mx-2" aria-hidden="true"></i> Tủ sách</p>
        <h1 class="text-3xl font-bold mb-3">Thanh toán &amp; giao sách</h1>
        <p class="text-gray-600 mb-5">Mỗi đơn hàng bao gồm <strong>sách giấy giao tận nơi</strong> và <strong>quyền đọc trực tuyến ngay trên web</strong> (để bạn đọc mọi lúc ngay cả khi quên mang sách).</p>
        <div class="mb-6 rounded-xl border border-sky-200 bg-sky-50 px-4 py-3 text-sm text-sky-900 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
            <div><i class="fas fa-book-reader mr-2 text-sky-600" aria-hidden="true"></i><strong>Đọc ngay trên web</strong> sau khi thanh toán</div>
            <div><i class="fas fa-shipping-fast mr-2 text-sky-600" aria-hidden="true"></i><strong>Giao sách tận nơi</strong> · Miễn phí vận chuyển</div>
        </div>
        <asp:Label ID="lblMessage" runat="server" Visible="false" role="alert"></asp:Label>
        <div class="grid lg:grid-cols-3 gap-6 items-start">
            <div class="lg:col-span-2 space-y-6">
            <asp:Panel ID="pnlOrderSummary" runat="server" Visible="false" CssClass="bg-white border border-gray-200 rounded-xl p-6">
                <h2 class="text-xl font-bold mb-5">Sách của bạn</h2>
                <asp:Repeater ID="rptSelectedItems" runat="server">
                    <ItemTemplate>
                        <div class="border-b border-gray-100 pb-5 mb-5">
                            <div class="flex justify-between gap-4"><h3 class="font-semibold"><%#: Eval("TenSach") %></h3><span class="font-bold whitespace-nowrap"><%# FormatCurrency(Eval("DonGia")) %></span></div>
                            <p class="text-sm text-gray-500 mt-2">1 sách giấy giao tận nơi + quyền đọc trực tuyến cá nhân · Còn <%#: Eval("SoLuongTon") %> cuốn</p>
                        </div>
                    </ItemTemplate>
                </asp:Repeater>
                <div class="mb-4"><label for="offerCode">Mã ưu đãi</label><div class="flex gap-2 mt-2"><input id="offerCode" name="offerCode" maxlength="30" value="<%: ViewState["OfferCode"] as string ?? "" %>" class="border rounded p-2 w-full" placeholder="Nhập mã ưu đãi" /><asp:Button runat="server" Text="Áp dụng" OnClick="ApplyOffer" CausesValidation="false" CssClass="border rounded px-3 cursor-pointer" /></div></div>
                <p class="text-sm mb-2">Phí giao sách: <span class="font-semibold text-emerald-700">Miễn phí</span></p>
                <p class="text-sm mb-3">Ưu đãi: −<%: FormatCurrency(ViewState["OfferDiscount"] ?? 0m) %></p>
                <div class="flex justify-between text-lg font-bold"><span>Tổng thanh toán</span><span><%: FormatCurrency(GrandTotal) %></span></div>
            </asp:Panel>
            <asp:Panel ID="pnlDeliveryInfo" runat="server" Visible="false" CssClass="bg-white border border-gray-200 rounded-xl p-6">
                <div class="flex items-center justify-between mb-4">
                    <h2 class="text-xl font-bold"><i class="fas fa-truck mr-2 text-sky-700" aria-hidden="true"></i>Thông tin giao sách</h2>
                    <span class="text-xs font-medium px-2.5 py-1 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200">Giao tận nơi</span>
                </div>
                <p class="text-sm text-gray-600 mb-4">Nhập thông tin người nhận để chúng tôi gửi sách giấy đến địa chỉ của bạn. Trong lúc chờ giao sách, bạn vẫn có thể mở Tủ sách để đọc online ngay.</p>
                <div class="grid sm:grid-cols-2 gap-4 mb-4">
                    <div>
                        <label for="<%= txtTenNguoiNhan.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Họ tên người nhận <span class="text-red-600">*</span></label>
                        <asp:TextBox ID="txtTenNguoiNhan" runat="server" MaxLength="100" CssClass="w-full border border-gray-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-sky-500" placeholder="Ví dụ: Nguyễn Văn A"></asp:TextBox>
                    </div>
                    <div>
                        <label for="<%= txtSoDienThoaiNhan.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Số điện thoại nhận hàng <span class="text-red-600">*</span></label>
                        <asp:TextBox ID="txtSoDienThoaiNhan" runat="server" MaxLength="20" CssClass="w-full border border-gray-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-sky-500" placeholder="Ví dụ: 0901234567"></asp:TextBox>
                    </div>
                </div>
                <div class="mb-4">
                    <label for="<%= txtDiaChiGiaoHang.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Địa chỉ giao sách <span class="text-red-600">*</span></label>
                    <asp:TextBox ID="txtDiaChiGiaoHang" runat="server" TextMode="MultiLine" Rows="2" MaxLength="500" CssClass="w-full border border-gray-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-sky-500" placeholder="Số nhà, tên đường, phường/xã, quận/huyện, tỉnh/thành phố"></asp:TextBox>
                </div>
                <div class="mb-4">
                    <label for="<%= txtGhiChuGiaoHang.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Ghi chú giao hàng (không bắt buộc)</label>
                    <asp:TextBox ID="txtGhiChuGiaoHang" runat="server" MaxLength="500" CssClass="w-full border border-gray-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-sky-500" placeholder="Ví dụ: Giao giờ hành chính, gọi trước khi đến"></asp:TextBox>
                </div>
                <label class="inline-flex items-center gap-2 text-sm text-gray-700 cursor-pointer">
                    <asp:CheckBox ID="chkSaveDefaultAddress" runat="server" Checked="true" />
                    <span>Lưu thông tin giao sách này làm địa chỉ mặc định cho lần mua sau</span>
                </label>
            </asp:Panel>
            </div>
            <asp:Panel ID="pnlPaymentMethods" runat="server" Visible="false" CssClass="bg-white border border-gray-200 rounded-xl p-6">
                <h2 class="text-xl font-bold mb-4">Chọn phương thức thanh toán</h2>
                <asp:RadioButtonList ID="rblPaymentMethod" runat="server" ClientIDMode="Static" CssClass="payment-options" RepeatLayout="Flow">
                    <asp:ListItem Value="Bank" Selected="True">Chuyển khoản ngân hàng</asp:ListItem>
                    <asp:ListItem Value="Card">Thẻ tín dụng / Ghi nợ</asp:ListItem>
                    <asp:ListItem Value="EWallet">Ví điện tử / Cổng thanh toán</asp:ListItem>
                </asp:RadioButtonList>
                <div class="payment-detail" data-payment="Bank">
                    <h3>Thông tin chuyển khoản</h3>
                    <dl><dt>Ngân hàng</dt><dd>MB Bank</dd><dt>Số tài khoản </dt><dd>0000 1234 5678</dd><dt>Chủ tài khoản </dt><dd>WEBEBOOK</dd><dt>Nội dung</dt><dd>Mua sách</dd><dt>Số tiền</dt><dd><%: FormatCurrency(GrandTotal) %></dd></dl>
                    <img class="payment-qr" src="<%: ResolveUrl("~/Images/QR/placeholder-qr.png") %>" alt="Mã QR cho chuyển khoản " />
                    <p class="payment-caption">QR</p>
                </div>
                <div class="payment-detail" data-payment="Card" hidden>
                    <h3>Thanh toán bằng thẻ</h3>
                    <div class="demo-bank-card"><span>WEBEBOOK </span><strong>•••• &nbsp; •••• &nbsp; •••• &nbsp; 4242</strong><span>THẺ  &nbsp; / &nbsp; 12/30</span></div>
                    <p class="payment-caption">Kiểm tra thông tin đơn hàng trước khi xác nhận.</p>
                </div>
                <div class="payment-detail" data-payment="EWallet" hidden>
                    <h3>Chọn ví điện tử</h3>
                    <label class="wallet-label" for="demoWallet">Ví điện tử</label>
                    <select id="demoWallet"><option value="momo">MoMo</option><option value="vnpay">VNPay</option><option value="viettelmoney">Viettel Money</option></select>
                    <img id="walletQr" class="payment-qr" src="<%: ResolveUrl("~/Images/QR/placeholder-qr-momo.png") %>" data-qr-root="<%: ResolveUrl("~/Images/QR/") %>" alt="Mã QR ví MoMo" />
                    <p class="payment-caption">QR</p>
                </div>
                <asp:Button ID="btnXacNhan" runat="server" Enabled="false" Text="Thanh toán &amp; nhận sách" OnClick="btnXacNhan_Click" CssClass="w-full px-4 py-3 rounded-lg bg-yellow-300 hover:bg-yellow-400 text-gray-900 font-bold cursor-pointer disabled:opacity-50" />
            </asp:Panel>
        </div>
        <a href="<%: ResolveUrl("~/WebForm/User/giohang_user.aspx") %>" class="inline-block mt-7 text-sm text-blue-700"><i class="fas fa-arrow-left mr-2" aria-hidden="true"></i> Quay lại giỏ hàng</a>
    </div>
    <script src="<%: ResolveUrl("~/Scripts/checkout.js") %>"></script>
</asp:Content>
