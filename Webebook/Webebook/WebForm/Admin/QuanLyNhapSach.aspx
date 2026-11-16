<%@ Page Title="Quản Lý Nhập Sách" Language="C#" MasterPageFile="~/WebForm/Admin/Admin.Master" AutoEventWireup="true" CodeBehind="QuanLyNhapSach.aspx.cs" Inherits="Webebook.WebForm.Admin.QuanLyNhapSach" %>

<asp:Content ID="Content1" ContentPlaceHolderID="head" runat="server">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" />
    <style>
        .gridview-footer td { border-top: 1px solid #e5e7eb; }
    </style>
</asp:Content>

<asp:Content ID="Content2" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="container mx-auto px-4 sm:px-6 lg:px-8 py-8">

        <div class="flex flex-col sm:flex-row justify-between sm:items-center mb-8 gap-4">
            <h1 class="text-3xl font-bold text-gray-900">
                <i class="fas fa-truck-loading text-indigo-600 mr-2"></i>
                Quản Lý Nhập Sách
            </h1>
        </div>

        <asp:Label ID="lblMessage" runat="server" EnableViewState="false" Visible="false"></asp:Label>

        <%-- Form tạo phiếu nhập --%>
        <div class="bg-white p-6 rounded-lg shadow-md border border-gray-200 mb-8">
            <h2 class="text-xl font-semibold text-gray-800 mb-4 pb-2 border-b border-gray-200">
                <i class="fas fa-plus-circle text-emerald-500 mr-2"></i>
                Tạo Phiếu Nhập Mới
            </h2>
            <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div>
                    <label for="<%= ddlSach.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Sách <span class="text-red-500">*</span></label>
                    <asp:DropDownList ID="ddlSach" runat="server" CssClass="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm bg-white"></asp:DropDownList>
                    <asp:RequiredFieldValidator ID="rfvSach" runat="server" ControlToValidate="ddlSach"
                        InitialValue="" ErrorMessage="Vui lòng chọn sách" ValidationGroup="NhapSachGroup"
                        CssClass="text-xs text-red-600 mt-1" Display="Dynamic" />
                </div>
                <div>
                    <label for="<%= txtSoLuong.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Số lượng nhập <span class="text-red-500">*</span></label>
                    <asp:TextBox ID="txtSoLuong" runat="server" TextMode="Number" min="1" CssClass="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></asp:TextBox>
                    <asp:RequiredFieldValidator ID="rfvSoLuong" runat="server" ControlToValidate="txtSoLuong"
                        ErrorMessage="Nhập số lượng" ValidationGroup="NhapSachGroup"
                        CssClass="text-xs text-red-600 mt-1" Display="Dynamic" />
                    <asp:RangeValidator ID="rvSoLuong" runat="server" ControlToValidate="txtSoLuong"
                        Type="Integer" MinimumValue="1" MaximumValue="100000"
                        ErrorMessage="Số lượng phải từ 1 đến 100.000" ValidationGroup="NhapSachGroup"
                        CssClass="text-xs text-red-600 mt-1" Display="Dynamic" />
                </div>
                <div>
                    <label for="<%= txtDonGia.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Đơn giá nhập (VNĐ)</label>
                    <asp:TextBox ID="txtDonGia" runat="server" TextMode="Number" min="0" Text="0" CssClass="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></asp:TextBox>
                </div>
                <div>
                    <label for="<%= txtNhaCungCap.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Nhà cung cấp</label>
                    <asp:TextBox ID="txtNhaCungCap" runat="server" MaxLength="200" CssClass="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></asp:TextBox>
                </div>
                <div class="md:col-span-2">
                    <label for="<%= txtGhiChu.ClientID %>" class="block text-sm font-medium text-gray-700 mb-1">Ghi chú</label>
                    <asp:TextBox ID="txtGhiChu" runat="server" TextMode="MultiLine" Rows="2" MaxLength="500" CssClass="block w-full px-3 py-2 border border-gray-300 rounded-md shadow-sm focus:outline-none focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"></asp:TextBox>
                </div>
            </div>
            <div class="mt-6 flex justify-end gap-3">
                <asp:Button ID="btnLamMoi" runat="server" Text="Làm mới" CausesValidation="false"
                    CssClass="inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md shadow-sm text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition"
                    OnClick="btnLamMoi_Click" />
                <asp:Button ID="btnNhap" runat="server" Text="Lưu phiếu nhập" ValidationGroup="NhapSachGroup"
                    CssClass="inline-flex items-center justify-center px-5 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-emerald-600 hover:bg-emerald-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-emerald-500 transition"
                    OnClick="btnNhap_Click" />
            </div>
        </div>

        <%-- Lịch sử nhập --%>
        <div class="bg-white shadow-md rounded-lg border border-gray-200 overflow-hidden">
            <div class="p-4 border-b border-gray-200 flex items-center justify-between">
                <h2 class="text-lg font-semibold text-gray-800">
                    <i class="fas fa-history text-gray-500 mr-2"></i>
                    Lịch sử phiếu nhập
                </h2>
                <span class="text-xs text-gray-500">Trigger sẽ tự cập nhật tồn kho</span>
            </div>
            <div class="overflow-x-auto">
                <asp:GridView ID="GridViewNhap" runat="server" AutoGenerateColumns="False"
                    DataKeyNames="IDPhieuNhap" CssClass="min-w-full divide-y divide-gray-200"
                    AllowPaging="True" PageSize="10" OnPageIndexChanging="GridViewNhap_PageIndexChanging"
                    EmptyDataText=" ">
                    <HeaderStyle CssClass="bg-gray-50" />
                    <RowStyle CssClass="bg-white hover:bg-gray-100 transition" />
                    <AlternatingRowStyle CssClass="bg-gray-50 hover:bg-gray-100 transition" />
                    <PagerStyle CssClass="bg-white px-4 py-3 sm:px-6 border-t border-gray-200 text-sm gridview-footer" HorizontalAlign="Right" />

                    <Columns>
                        <asp:BoundField DataField="IDPhieuNhap" HeaderText="#">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase w-16" />
                            <ItemStyle CssClass="px-4 py-3 text-sm font-mono text-gray-500 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="NgayNhap" HeaderText="Ngày nhập" DataFormatString="{0:dd/MM/yyyy HH:mm}">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-gray-700 align-middle whitespace-nowrap" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TenSach" HeaderText="Sách">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm font-semibold text-gray-900 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="SoLuong" HeaderText="SL nhập">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-emerald-700 font-semibold text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                        <asp:BoundField DataField="DonGiaNhap" HeaderText="Đơn giá" DataFormatString="{0:N0} đ">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-gray-700 text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TongTien" HeaderText="Thành tiền" DataFormatString="{0:N0} đ">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-indigo-700 font-medium text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                        <asp:BoundField DataField="NhaCungCap" HeaderText="Nhà cung cấp">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-gray-600 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TonHienTai" HeaderText="Tồn hiện tại">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm font-bold text-blue-700 text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                    </Columns>

                    <EmptyDataTemplate>
                        <div class="text-center py-16 px-6">
                            <i class="fas fa-box-open fa-4x mb-4 text-gray-300"></i>
                            <p class="text-lg font-semibold text-gray-700 mb-1">Chưa có phiếu nhập nào</p>
                            <p class="text-sm text-gray-500">Hãy tạo phiếu nhập đầu tiên ở phía trên.</p>
                        </div>
                    </EmptyDataTemplate>
                </asp:GridView>
            </div>
        </div>

        <%-- Bảng tồn kho tóm tắt --%>
        <div class="mt-8 bg-white shadow-md rounded-lg border border-gray-200 overflow-hidden">
            <div class="p-4 border-b border-gray-200">
                <h2 class="text-lg font-semibold text-gray-800">
                    <i class="fas fa-boxes text-amber-500 mr-2"></i>
                    Tồn kho theo sách
                </h2>
            </div>
            <div class="overflow-x-auto">
                <asp:GridView ID="GridViewTonKho" runat="server" AutoGenerateColumns="False"
                    DataKeyNames="IDSach" CssClass="min-w-full divide-y divide-gray-200"
                    AllowPaging="True" PageSize="15" OnPageIndexChanging="GridViewTonKho_PageIndexChanging"
                    OnRowDataBound="GridViewTonKho_RowDataBound" EmptyDataText=" ">
                    <HeaderStyle CssClass="bg-gray-50" />
                    <RowStyle CssClass="bg-white hover:bg-gray-100 transition" />
                    <AlternatingRowStyle CssClass="bg-gray-50 hover:bg-gray-100 transition" />
                    <PagerStyle CssClass="bg-white px-4 py-3 sm:px-6 border-t border-gray-200 text-sm gridview-footer" HorizontalAlign="Right" />

                    <Columns>
                        <asp:BoundField DataField="IDSach" HeaderText="ID">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase w-16" />
                            <ItemStyle CssClass="px-4 py-3 text-sm font-mono text-gray-500 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TenSach" HeaderText="Tên sách">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm font-semibold text-gray-900 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TacGia" HeaderText="Tác giả">
                            <HeaderStyle CssClass="px-4 py-3 text-left text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-gray-700 align-middle" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TongDaNhap" HeaderText="Đã nhập">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-emerald-700 text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                        <asp:BoundField DataField="TongDaBan" HeaderText="Đã bán">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-red-700 text-right align-middle" HorizontalAlign="Right" />
                        </asp:BoundField>
                        <asp:TemplateField HeaderText="Tồn hiện tại">
                            <HeaderStyle CssClass="px-4 py-3 text-right text-xs font-medium text-gray-500 uppercase" />
                            <ItemStyle CssClass="px-4 py-3 text-sm text-right align-middle" HorizontalAlign="Right" />
                            <ItemTemplate>
                                <asp:Label ID="lblTonHienTai" runat="server" Text='<%# Eval("TonHienTai") %>'></asp:Label>
                            </ItemTemplate>
                        </asp:TemplateField>
                    </Columns>

                    <EmptyDataTemplate>
                        <div class="text-center py-12 px-6 text-gray-500">Chưa có dữ liệu sách.</div>
                    </EmptyDataTemplate>
                </asp:GridView>
            </div>
        </div>
    </div>
</asp:Content>
