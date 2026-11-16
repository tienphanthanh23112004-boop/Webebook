<%@ Page Title="Thanh toán" Language="C#" MasterPageFile="~/WebForm/User/User.Master" AutoEventWireup="true" CodeBehind="thanhtoan.aspx.cs" Inherits="Webebook.WebForm.User.thanhtoan" %>
<asp:Content ID="Content1" ContentPlaceHolderID="head" runat="server" />
<asp:Content ID="Content2" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="max-w-5xl mx-auto">
        <p class="text-sm text-gray-500 mb-3">Giỏ hàng <i class="fas fa-chevron-right mx-2" aria-hidden="true"></i> Thanh toán <i class="fas fa-chevron-right mx-2" aria-hidden="true"></i> Tủ sách</p>
        <h1 class="text-3xl font-bold mb-3">Thanh toán &amp; nhận sách</h1>
        <p class="text-gray-600 mb-7">Kiểm tra số lượng còn lại và xác nhận để nhận quyền đọc ngay trong tủ sách.</p>
        <asp:Label ID="lblMessage" runat="server" Visible="false" role="alert"></asp:Label>
        <div class="grid lg:grid-cols-3 gap-6 items-start">
            <asp:Panel ID="pnlOrderSummary" runat="server" Visible="false" CssClass="lg:col-span-2 bg-white border border-gray-200 rounded-xl p-6">
                <h2 class="text-xl font-bold mb-5">Sách của bạn</h2>
                <asp:Repeater ID="rptSelectedItems" runat="server">
                    <ItemTemplate>
                        <div class="border-b border-gray-100 pb-5 mb-5">
                            <div class="flex justify-between gap-4"><h3 class="font-semibold"><%#: Eval("TenSach") %></h3><span class="font-bold whitespace-nowrap"><%# FormatCurrency(Eval("DonGia")) %></span></div>
                            <p class="text-sm text-gray-500 mt-2">1 quyền đọc cá nhân · Còn <%#: Eval("SoLuongTon") %> suất</p>
                        </div>
                    </ItemTemplate>
                </asp:Repeater>
                <div class="flex justify-between text-lg font-bold"><span>Tổng thanh toán</span><span><%: FormatCurrency(GrandTotal) %></span></div>
            </asp:Panel>
            <asp:Panel ID="pnlPaymentMethods" runat="server" Visible="false" CssClass="bg-white border border-gray-200 rounded-xl p-6">
                <h2 class="text-xl font-bold mb-4">Xác nhận giao dịch</h2>
                <asp:RadioButtonList ID="rblPaymentMethod" runat="server" CssClass="text-sm font-semibold" RepeatLayout="Flow">
                    <asp:ListItem Value="Demo" Selected="True">Thanh toán mô phỏng</asp:ListItem>
                </asp:RadioButtonList>
                <p class="text-sm text-gray-600 my-4">Không trừ tiền thật và không cần nhập thông tin thẻ. Đây là giao dịch demo để trải nghiệm mua và đọc sách.</p>
                <p class="text-sm text-gray-600 mb-5">Khi còn số lượng, hệ thống hoàn tất đơn, trừ 1 suất mỗi sách và thêm ngay vào tủ sách. Nếu một sách hết hàng, cả đơn sẽ không được thực hiện.</p>
                <asp:Button ID="btnXacNhan" runat="server" Enabled="false" Text="Thanh toán mô phỏng &amp; nhận sách" OnClick="btnXacNhan_Click" CssClass="w-full px-4 py-3 rounded-lg bg-yellow-300 hover:bg-yellow-400 text-gray-900 font-bold cursor-pointer disabled:opacity-50" />
            </asp:Panel>
        </div>
        <a href="<%: ResolveUrl("~/WebForm/User/giohang_user.aspx") %>" class="inline-block mt-7 text-sm text-blue-700"><i class="fas fa-arrow-left mr-2" aria-hidden="true"></i> Quay lại giỏ hàng</a>
    </div>
</asp:Content>
