<%@ Page Title="Đăng nhập" Language="C#" MasterPageFile="~/WebForm/VangLai/Site.Master" AutoEventWireup="true" CodeBehind="dangnhap.aspx.cs" Inherits="Webebook.WebForm.VangLai.dangnhap" %>
<asp:Content ID="Content1" ContentPlaceHolderID="HeadContent" runat="server" />
<asp:Content ID="Content2" ContentPlaceHolderID="MainContent" runat="server">
    <section class="auth-layout" aria-labelledby="login-title">
        <aside class="auth-story">
            <span class="auth-eyebrow">KHÔNG GIAN ĐỌC CỦA BẠN</span>
            <h2>Mở tủ sách.<br />Tiếp câu chuyện.</h2>
            <p>Một khoảng lặng cho chính mình, một hành trình mới qua từng trang sách.</p>
            <div class="auth-art" aria-hidden="true">
                <div class="auth-orbit"></div>
                <div class="auth-book auth-book-back"><span>WEBEBOOK</span><strong>Những<br />chân trời<br />mới</strong><i class="fas fa-sun"></i></div>
                <div class="auth-book auth-book-front"><span>MỖI NGÀY MỘT TRANG SÁCH</span><strong>Đi tìm<br />câu chuyện<br />của bạn</strong><i class="fas fa-compass"></i></div>
            </div>
            <span class="auth-story-note"><i class="fas fa-bookmark" aria-hidden="true"></i> Cuốn sách yêu thích luôn ở đây, chờ bạn.</span>
        </aside>
        <div class="auth-card">
            <div class="auth-heading">
                <span class="auth-eyebrow">CHÀO MỪNG TRỞ LẠI</span>
                <h1 id="login-title">Đăng nhập</h1>
                <p>Trở về với tủ sách và những trang còn dang dở.</p>
            </div>
            <asp:Panel ID="pnlMessageContainer" runat="server" Visible="false" CssClass="mb-4 p-3 rounded-lg text-sm border flex items-center" role="status">
                <i id="iconMessage" runat="server" class="fas mr-2 flex-shrink-0" aria-hidden="true"></i>
                <asp:Label ID="lblLoginMessage" runat="server"></asp:Label>
            </asp:Panel>
            <asp:Label ID="lblLoginError" runat="server" Visible="false" CssClass="auth-error" role="alert"></asp:Label>
            <asp:Panel runat="server" CssClass="auth-fields" DefaultButton="btnLogin">
                <div class="auth-field">
                    <label for="<%= txtLoginUsername.ClientID %>">Tên đăng nhập, email hoặc số điện thoại</label>
                    <asp:TextBox ID="txtLoginUsername" runat="server" CssClass="auth-input" placeholder="Nhập tài khoản của bạn" autocomplete="username" autocapitalize="none" spellcheck="false"></asp:TextBox>
                    <asp:RequiredFieldValidator ID="rfvLoginUsername" runat="server" ControlToValidate="txtLoginUsername" ErrorMessage="Vui lòng nhập tài khoản." Display="Dynamic" CssClass="auth-validation"></asp:RequiredFieldValidator>
                </div>
                <div class="auth-field">
                    <div class="auth-label-row">
                        <label for="<%= txtLoginPassword.ClientID %>">Mật khẩu</label>
                        <a href="<%: ResolveUrl("~/WebForm/VangLai/quenmatkhau.aspx") %>">Quên mật khẩu?</a>
                    </div>
                    <div class="auth-password">
                        <asp:TextBox ID="txtLoginPassword" runat="server" CssClass="auth-input" TextMode="Password" placeholder="Nhập mật khẩu" autocomplete="current-password"></asp:TextBox>
                        <button type="button" class="auth-password-toggle" id="togglePassword" aria-label="Hiện mật khẩu" aria-pressed="false" aria-controls="<%= txtLoginPassword.ClientID %>"><i class="fas fa-eye" aria-hidden="true"></i></button>
                    </div>
                    <asp:RequiredFieldValidator ID="rfvLoginPassword" runat="server" ControlToValidate="txtLoginPassword" ErrorMessage="Vui lòng nhập mật khẩu." Display="Dynamic" CssClass="auth-validation"></asp:RequiredFieldValidator>
                </div>
                <asp:Button ID="btnLogin" runat="server" Text="Đăng nhập" CssClass="auth-submit" OnClick="btnLogin_Click" />
            </asp:Panel>
            <p class="auth-register">Chưa có tài khoản? <a href="<%: ResolveUrl("~/WebForm/VangLai/dangky.aspx") %>">Tạo tài khoản mới <i class="fas fa-arrow-right" aria-hidden="true"></i></a></p>
            <a class="auth-back" href="<%: ResolveUrl("~/WebForm/VangLai/danhsachsach.aspx") %>"><i class="fas fa-arrow-left" aria-hidden="true"></i> Tiếp tục khám phá sách</a>
        </div>
    </section>
    <script>
        document.addEventListener('DOMContentLoaded', function () {
            const toggle = document.getElementById('togglePassword');
            const input = document.getElementById('<%= txtLoginPassword.ClientID %>');
            if (!toggle || !input) return;
            toggle.addEventListener('click', function () {
                const visible = input.type === 'password';
                input.type = visible ? 'text' : 'password';
                toggle.setAttribute('aria-pressed', String(visible));
                toggle.setAttribute('aria-label', visible ? 'Ẩn mật khẩu' : 'Hiện mật khẩu');
                toggle.querySelector('i').className = visible ? 'fas fa-eye-slash' : 'fas fa-eye';
            });
        });
    </script>
</asp:Content>
