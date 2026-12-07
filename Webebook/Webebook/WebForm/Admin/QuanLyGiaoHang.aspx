<%@ Page Title="Quản Lý Giao Sách" Language="C#" MasterPageFile="~/WebForm/Admin/Admin.Master" AutoEventWireup="true" CodeBehind="QuanLyGiaoHang.aspx.cs" Inherits="Webebook.WebForm.Admin.QuanLyGiaoHang" %>

<asp:Content ID="Content1" ContentPlaceHolderID="head" runat="server">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" />
</asp:Content>

<asp:Content ID="Content2" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="container mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 mb-6">
            <div>
                <h2 class="text-3xl font-bold leading-tight text-gray-900">Quản Lý Giao Sách</h2>
                <p class="text-sm text-gray-600 mt-1">Theo dõi và cập nhật tiến độ giao sách giấy tới khách hàng (song song với quyền đọc trực tuyến trên web).</p>
            </div>
            <a href="<%: ResolveUrl("~/WebForm/Admin/QuanLyDonHang.aspx") %>" class="inline-flex items-center px-4 py-2 rounded-md border border-gray-300 bg-white text-sm font-medium text-gray-700 hover:bg-gray-50 no-underline">
                <i class="fas fa-shopping-cart mr-2 text-gray-500"></i> Xem Tất Cả Đơn Hàng
            </a>
        </div>

        <asp:Panel ID="pnlMessage" runat="server" Visible="false" role="alert" CssClass="mb-6 p-4 rounded-md border">
            <asp:Label ID="lblMessage" runat="server" EnableViewState="false"></asp:Label>
        </asp:Panel>

        <%-- Thống kê nhanh --%>
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
            <div class="bg-white rounded-lg border border-amber-200 p-4 shadow-sm">
                <div class="text-xs font-semibold text-amber-700 uppercase">Chờ chuẩn bị</div>
                <div class="text-2xl font-bold text-gray-900 mt-1"><asp:Literal ID="litCountPending" runat="server">0</asp:Literal></div>
            </div>
            <div class="bg-white rounded-lg border border-sky-200 p-4 shadow-sm">
                <div class="text-xs font-semibold text-sky-700 uppercase">Đang đóng gói</div>
                <div class="text-2xl font-bold text-gray-900 mt-1"><asp:Literal ID="litCountPacking" runat="server">0</asp:Literal></div>
            </div>
            <div class="bg-white rounded-lg border border-indigo-200 p-4 shadow-sm">
                <div class="text-xs font-semibold text-indigo-700 uppercase">Đang giao sách</div>
                <div class="text-2xl font-bold text-gray-900 mt-1"><asp:Literal ID="litCountShipping" runat="server">0</asp:Literal></div>
            </div>
            <div class="bg-white rounded-lg border border-emerald-200 p-4 shadow-sm">
                <div class="text-xs font-semibold text-emerald-700 uppercase">Đã giao thành công</div>
                <div class="text-2xl font-bold text-gray-900 mt-1"><asp:Literal ID="litCountDelivered" runat="server">0</asp:Literal></div>
            </div>
        </div>

        <%-- Bộ lọc --%>
        <div class="bg-white rounded-lg border border-gray-200 p-5 mb-6 shadow-sm">
            <div class="grid grid-cols-1 sm:grid-cols-3 gap-4 items-end">
                <div>
                    <label for="<%= ddlFilterDeliveryStatus.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Trạng thái giao sách</label>
                    <asp:DropDownList ID="ddlFilterDeliveryStatus" runat="server" AutoPostBack="true" OnSelectedIndexChanged="Filter_Changed"
                        CssClass="w-full border border-gray-300 rounded-md px-3 py-2 text-sm bg-white">
                        <asp:ListItem Text="-- Tất cả --" Value=""></asp:ListItem>
                        <asp:ListItem Text="Chờ chuẩn bị sách" Value="Pending"></asp:ListItem>
                        <asp:ListItem Text="Đang đóng gói" Value="Packing"></asp:ListItem>
                        <asp:ListItem Text="Đang giao sách" Value="Shipping"></asp:ListItem>
                        <asp:ListItem Text="Đã giao sách" Value="Delivered"></asp:ListItem>
                        <asp:ListItem Text="Đã hủy giao" Value="Cancelled"></asp:ListItem>
                    </asp:DropDownList>
                </div>
                <div>
                    <label for="<%= txtSearch.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Tìm kiếm</label>
                    <asp:TextBox ID="txtSearch" runat="server" CssClass="w-full border border-gray-300 rounded-md px-3 py-2 text-sm" placeholder="Mã đơn, người nhận, SĐT, địa chỉ, mã vận đơn..."></asp:TextBox>
                </div>
                <div class="flex gap-2 justify-end">
                    <asp:Button ID="btnReset" runat="server" Text="Đặt lại" OnClick="btnReset_Click" CausesValidation="false"
                        CssClass="px-4 py-2 rounded-md border border-gray-300 bg-white text-sm font-medium text-gray-700 hover:bg-gray-50 cursor-pointer" />
                    <asp:Button ID="btnSearch" runat="server" Text="Lọc dữ liệu" OnClick="btnSearch_Click"
                        CssClass="px-4 py-2 rounded-md bg-indigo-600 hover:bg-indigo-700 text-sm font-medium text-white cursor-pointer" />
                </div>
            </div>
        </div>

        <%-- Danh sách đơn giao sách --%>
        <div class="bg-white shadow-md rounded-lg overflow-hidden border border-gray-200">
            <div class="overflow-x-auto">
                <asp:GridView ID="gvDelivery" runat="server" AutoGenerateColumns="False" DataKeyNames="IDDonHang"
                    AllowPaging="True" PageSize="15" OnPageIndexChanging="gvDelivery_PageIndexChanging"
                    OnRowCommand="gvDelivery_RowCommand" OnRowDataBound="gvDelivery_RowDataBound"
                    CssClass="min-w-full divide-y divide-gray-200">
                    <HeaderStyle CssClass="bg-gray-100 text-left text-xs font-semibold text-gray-700 uppercase tracking-wider" />
                    <RowStyle CssClass="bg-white hover:bg-indigo-50 transition" />
                    <AlternatingRowStyle CssClass="bg-gray-50 hover:bg-indigo-50 transition" />
                    <PagerStyle CssClass="bg-gray-100 px-4 py-3 border-t border-gray-200 text-right" HorizontalAlign="Right" />
                    <EmptyDataTemplate>
                        <div class="text-center py-12 px-6 text-gray-500">
                            <i class="fas fa-truck text-3xl text-gray-300 mb-3 block"></i>
                            Không có đơn giao sách nào phù hợp.
                        </div>
                    </EmptyDataTemplate>
                    <Columns>
                        <asp:TemplateField HeaderText="Đơn hàng" HeaderStyle-CssClass="px-4 py-3" ItemStyle-CssClass="px-4 py-4 text-sm align-top whitespace-nowrap">
                            <ItemTemplate>
                                <div class="font-bold text-gray-900">#<%# Eval("IDDonHang") %></div>
                                <div class="text-xs text-gray-500"><%# Eval("NgayDat", "{0:dd/MM/yyyy HH:mm}") %></div>
                                <div class="text-xs text-gray-600 mt-1"><%# Eval("SoSach") %> đầu sách · <%# string.Format("{0:N0} VNĐ", Eval("SoTien")) %></div>
                            </ItemTemplate>
                        </asp:TemplateField>

                        <asp:TemplateField HeaderText="Người nhận &amp; Địa chỉ" HeaderStyle-CssClass="px-4 py-3 min-w-[240px]" ItemStyle-CssClass="px-4 py-4 text-sm align-top">
                            <ItemTemplate>
                                <div class="font-semibold text-gray-900"><%# FormatOrFallback(Eval("TenNguoiNhan"), Eval("TenTaiKhoan")) %></div>
                                <div class="text-xs text-gray-600"><i class="fas fa-phone mr-1 text-gray-400"></i><%# FormatOrFallback(Eval("SoDienThoaiNhan"), "Chưa có SĐT") %></div>
                                <div class="text-xs text-gray-700 mt-1 max-w-xs break-words"><i class="fas fa-map-marker-alt mr-1 text-gray-400"></i><%# FormatOrFallback(Eval("DiaChiGiaoHang"), "Chưa cập nhật địa chỉ") %></div>
                                <div class="text-xs text-gray-500 italic mt-0.5"><%# FormatNote(Eval("GhiChuGiaoHang")) %></div>
                            </ItemTemplate>
                        </asp:TemplateField>

                        <asp:TemplateField HeaderText="Thanh toán" HeaderStyle-CssClass="px-4 py-3" ItemStyle-CssClass="px-4 py-4 text-sm align-top whitespace-nowrap">
                            <ItemTemplate>
                                <%# RenderPaymentBadge(Eval("TrangThaiThanhToan")) %>
                            </ItemTemplate>
                        </asp:TemplateField>

                        <asp:TemplateField HeaderText="Vận chuyển" HeaderStyle-CssClass="px-4 py-3 min-w-[190px]" ItemStyle-CssClass="px-4 py-4 text-sm align-top">
                            <ItemTemplate>
                                <div class="text-xs text-gray-700 font-medium"><%# FormatOrFallback(Eval("DonViVanChuyen"), "Chưa phân công") %></div>
                                <div class="text-xs text-indigo-700 font-mono mt-0.5"><%# FormatOrFallback(Eval("MaVanDon"), "Chưa có mã vận đơn") %></div>
                                <div class="text-xs text-gray-400 mt-1"><%# FormatUpdatedAt(Eval("NgayCapNhatGiaoHang"), Eval("NgayGiaoThanhCong")) %></div>
                            </ItemTemplate>
                            <EditItemTemplate>
                                <div class="space-y-1.5">
                                    <asp:DropDownList ID="ddlEditCarrier" runat="server" CssClass="w-full border border-gray-300 rounded px-2 py-1 text-xs bg-white"></asp:DropDownList>
                                    <asp:TextBox ID="txtEditTracking" runat="server" Text='<%# Bind("MaVanDon") %>' MaxLength="100" CssClass="w-full border border-gray-300 rounded px-2 py-1 text-xs" placeholder="Mã vận đơn"></asp:TextBox>
                                </div>
                            </EditItemTemplate>
                        </asp:TemplateField>

                        <asp:TemplateField HeaderText="Trạng thái giao" HeaderStyle-CssClass="px-4 py-3" ItemStyle-CssClass="px-4 py-4 text-sm align-top whitespace-nowrap">
                            <ItemTemplate>
                                <%# RenderDeliveryBadge(Eval("TrangThaiGiaoHang"), Eval("TrangThaiThanhToan")) %>
                            </ItemTemplate>
                            <EditItemTemplate>
                                <asp:DropDownList ID="ddlEditDeliveryStatus" runat="server" CssClass="w-full border border-gray-300 rounded px-2 py-1 text-xs bg-white">
                                    <asp:ListItem Text="Chờ chuẩn bị sách" Value="Pending"></asp:ListItem>
                                    <asp:ListItem Text="Đang đóng gói" Value="Packing"></asp:ListItem>
                                    <asp:ListItem Text="Đang giao sách" Value="Shipping"></asp:ListItem>
                                    <asp:ListItem Text="Đã giao sách" Value="Delivered"></asp:ListItem>
                                    <asp:ListItem Text="Đã hủy giao" Value="Cancelled"></asp:ListItem>
                                </asp:DropDownList>
                            </EditItemTemplate>
                        </asp:TemplateField>

                        <asp:TemplateField HeaderText="Thao tác" HeaderStyle-CssClass="px-4 py-3 text-right" ItemStyle-CssClass="px-4 py-4 text-right text-sm align-top whitespace-nowrap">
                            <ItemTemplate>
                                <div class="flex items-center justify-end gap-2">
                                    <asp:LinkButton ID="lnkQuickAdvance" runat="server" CommandName="QuickAdvance" CommandArgument='<%# Eval("IDDonHang") %>'
                                        CssClass="inline-flex items-center px-2.5 py-1 rounded text-xs font-medium bg-emerald-50 text-emerald-700 border border-emerald-200 hover:bg-emerald-100"
                                        Visible='<%# CanQuickAdvance(Eval("TrangThaiGiaoHang"), Eval("TrangThaiThanhToan")) %>'>
                                        <%# GetQuickAdvanceLabel(Eval("TrangThaiGiaoHang")) %>
                                    </asp:LinkButton>
                                    <asp:LinkButton ID="lnkEditDelivery" runat="server" CommandName="EditDelivery" CommandArgument='<%# Container.DataItemIndex %>'
                                        CssClass="text-blue-600 hover:text-blue-800 px-1.5" ToolTip="Sửa nhanh vận chuyển">
                                        <i class="fas fa-edit"></i>
                                    </asp:LinkButton>
                                    <asp:HyperLink ID="hlDetails" runat="server"
                                        NavigateUrl='<%# ResolveUrl("~/WebForm/Admin/ChiTietDonHang_Admin.aspx?IDDonHang=") + Eval("IDDonHang") + "#delivery" %>'
                                        CssClass="text-gray-500 hover:text-indigo-700 px-1.5" ToolTip="Chi tiết &amp; sửa địa chỉ">
                                        <i class="fas fa-external-link-alt"></i>
                                    </asp:HyperLink>
                                </div>
                            </ItemTemplate>
                            <EditItemTemplate>
                                <div class="flex items-center justify-end gap-3">
                                    <asp:LinkButton ID="lnkSaveDelivery" runat="server" CommandName="SaveDelivery" CommandArgument='<%# Eval("IDDonHang") %>'
                                        CssClass="text-green-600 hover:text-green-800" ToolTip="Lưu">
                                        <i class="fas fa-check text-base"></i>
                                    </asp:LinkButton>
                                    <asp:LinkButton ID="lnkCancelDelivery" runat="server" CommandName="CancelDelivery" CausesValidation="false"
                                        CssClass="text-red-500 hover:text-red-700" ToolTip="Hủy">
                                        <i class="fas fa-times text-base"></i>
                                    </asp:LinkButton>
                                </div>
                            </EditItemTemplate>
                        </asp:TemplateField>
                    </Columns>
                </asp:GridView>
            </div>
        </div>
    </div>
</asp:Content>
