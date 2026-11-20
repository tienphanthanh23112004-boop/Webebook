<%@ Page Title="Sửa Nội Dung Chương" Language="C#" MasterPageFile="~/WebForm/Admin/Admin.Master" AutoEventWireup="true" CodeBehind="SuaNoiDungChuong.aspx.cs" Inherits="Webebook.WebForm.Admin.SuaNoiDungChuong" %>
<%@ OutputCache Duration="1" VaryByParam="none" Location="None" NoStore="true" %>

<asp:Content ID="Content1" ContentPlaceHolderID="head" runat="server">
    <%-- Dropzone CSS --%>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/dropzone/5.9.3/min/dropzone.min.css" />
    <%-- SortableJS --%>
    <script src="https://cdnjs.cloudflare.com/ajax/libs/Sortable/1.15.0/Sortable.min.js"></script>
    <%-- Dropzone JS (defer) --%>
    <script src="https://cdnjs.cloudflare.com/ajax/libs/dropzone/5.9.3/min/dropzone.min.js" defer></script>
    <%-- Font Awesome for Icons --%>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0/css/all.min.css" /> <%-- Added Font Awesome --%>

    <style>
/* --- CSS Cơ bản --- */

.message-panel {
  margin-bottom: 1rem;
  display: flex;
  align-items: center;
  border-radius: 0.5rem;
  padding: 0.75rem;
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.message-success {
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(74 222 128 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(220 252 231 / var(--tw-bg-opacity, 1));
  --tw-text-opacity: 1;
  color: rgb(21 128 61 / var(--tw-text-opacity, 1));
}

.message-error {
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(248 113 113 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(254 226 226 / var(--tw-bg-opacity, 1));
  --tw-text-opacity: 1;
  color: rgb(185 28 28 / var(--tw-text-opacity, 1));
}

.message-panel i {
  margin-right: 0.5rem;
}

.validation-error {
  margin-top: 0.25rem;
  display: block;
  font-size: 0.75rem;
  line-height: 1rem;
  --tw-text-opacity: 1;
  color: rgb(220 38 38 / var(--tw-text-opacity, 1));
}

.form-label {
  margin-bottom: 0.25rem;
  display: block;
  font-size: 0.875rem;
  line-height: 1.25rem;
  font-weight: 500;
  --tw-text-opacity: 1;
  color: rgb(55 65 81 / var(--tw-text-opacity, 1));
}

.form-control {
  width: 100%;
  border-radius: 0.375rem;
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(209 213 219 / var(--tw-border-opacity, 1));
  padding: 0.5rem;
  transition-property: color, background-color, border-color, text-decoration-color, fill, stroke;
  transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1);
  transition-duration: 150ms;
}

.form-control:focus {
  --tw-border-opacity: 1;
  border-color: rgb(59 130 246 / var(--tw-border-opacity, 1));
  --tw-ring-offset-shadow: var(--tw-ring-inset) 0 0 0 var(--tw-ring-offset-width) var(--tw-ring-offset-color);
  --tw-ring-shadow: var(--tw-ring-inset) 0 0 0 calc(2px + var(--tw-ring-offset-width)) var(--tw-ring-color);
  box-shadow: var(--tw-ring-offset-shadow), var(--tw-ring-shadow), var(--tw-shadow, 0 0 #0000);
  --tw-ring-opacity: 1;
  --tw-ring-color: rgb(59 130 246 / var(--tw-ring-opacity, 1));
}

.form-control[disabled], .form-control[readonly] {
  cursor: not-allowed;
  --tw-bg-opacity: 1;
  background-color: rgb(243 244 246 / var(--tw-bg-opacity, 1));
  opacity: 0.7;
}

textarea.form-control {
  min-height: 400px;
  resize: vertical;
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Liberation Mono", "Courier New", monospace;
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.file-input-styled {
  width: 100%;
  cursor: pointer;
  border-radius: 0.375rem;
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(209 213 219 / var(--tw-border-opacity, 1));
  padding: 0.5rem;
  font-size: 0.875rem;
  line-height: 1.25rem;
  --tw-text-opacity: 1;
  color: rgb(107 114 128 / var(--tw-text-opacity, 1));
}

.file-input-styled::file-selector-button {
  margin-right: 1rem;
  border-radius: 0.375rem;
  border-width: 0px;
  --tw-bg-opacity: 1;
  background-color: rgb(99 102 241 / var(--tw-bg-opacity, 1));
  padding-top: 0.5rem;
  padding-bottom: 0.5rem;
  padding-left: 1rem;
  padding-right: 1rem;
  --tw-text-opacity: 1;
  color: rgb(255 255 255 / var(--tw-text-opacity, 1));
}

.file-input-styled:hover::file-selector-button {
  --tw-bg-opacity: 1;
  background-color: rgb(79 70 229 / var(--tw-bg-opacity, 1));
}

.btn-action {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 0.375rem;
  border-width: 1px;
  border-color: transparent;
  padding-left: 1rem;
  padding-right: 1rem;
  padding-top: 0.5rem;
  padding-bottom: 0.5rem;
  font-size: 0.875rem;
  line-height: 1.25rem;
  font-weight: 500;
  --tw-shadow: 0 1px 2px 0 rgb(0 0 0 / 0.05);
  --tw-shadow-colored: 0 1px 2px 0 var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
  transition-property: color, background-color, border-color, text-decoration-color, fill, stroke;
  transition-duration: 150ms;
  transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1);
}

.btn-action:focus {
  outline: 2px solid transparent;
  outline-offset: 2px;
  --tw-ring-offset-shadow: var(--tw-ring-inset) 0 0 0 var(--tw-ring-offset-width) var(--tw-ring-offset-color);
  --tw-ring-shadow: var(--tw-ring-inset) 0 0 0 calc(2px + var(--tw-ring-offset-width)) var(--tw-ring-color);
  box-shadow: var(--tw-ring-offset-shadow), var(--tw-ring-shadow), var(--tw-shadow, 0 0 #0000);
  --tw-ring-offset-width: 2px;
}

.btn-action:disabled {
  cursor: not-allowed;
  opacity: 0.5;
}

/* --- Cập nhật màu nút --- */

.btn-primary {
  --tw-bg-opacity: 1;
  background-color: rgb(37 99 235 / var(--tw-bg-opacity, 1));
  --tw-text-opacity: 1;
  color: rgb(255 255 255 / var(--tw-text-opacity, 1));
}

.btn-primary:hover {
  --tw-bg-opacity: 1;
  background-color: rgb(29 78 216 / var(--tw-bg-opacity, 1));
}

.btn-primary:focus {
  --tw-ring-opacity: 1;
  --tw-ring-color: rgb(59 130 246 / var(--tw-ring-opacity, 1));
}

/* Lưu Nội Dung */

.btn-secondary {
  --tw-bg-opacity: 1;
  background-color: rgb(107 114 128 / var(--tw-bg-opacity, 1));
  --tw-text-opacity: 1;
  color: rgb(255 255 255 / var(--tw-text-opacity, 1));
}

.btn-secondary:hover {
  --tw-bg-opacity: 1;
  background-color: rgb(75 85 99 / var(--tw-bg-opacity, 1));
}

.btn-secondary:focus {
  --tw-ring-opacity: 1;
  --tw-ring-color: rgb(107 114 128 / var(--tw-ring-opacity, 1));
}

/* Hủy, Quay lại */

.btn-success {
  --tw-bg-opacity: 1;
  background-color: rgb(22 163 74 / var(--tw-bg-opacity, 1));
  --tw-text-opacity: 1;
  color: rgb(255 255 255 / var(--tw-text-opacity, 1));
}

.btn-success:hover {
  --tw-bg-opacity: 1;
  background-color: rgb(21 128 61 / var(--tw-bg-opacity, 1));
}

.btn-success:focus {
  --tw-ring-opacity: 1;
  --tw-ring-color: rgb(34 197 94 / var(--tw-ring-opacity, 1));
}

/* Lưu Tên */

.btn-sm {
  padding-left: 0.75rem;
  padding-right: 0.75rem;
  padding-top: 0.375rem;
  padding-bottom: 0.375rem;
  font-size: 0.75rem;
  line-height: 1rem;
}

/* Nút nhỏ */

.loading-spinner::after {
  content: '';
  margin-left: 0.5rem;
  display: inline-block;
  height: 1rem;
  width: 1rem;
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}

.loading-spinner::after {
  animation: spin 1s linear infinite;
  border-radius: 9999px;
  border-width: 2px;
  --tw-border-opacity: 1;
  border-color: rgb(255 255 255 / var(--tw-border-opacity, 1));
  border-top-color: transparent;
}

/* --- CSS Dropzone và Edit Comic --- */

#comicUploaderWrapper {
  margin-bottom: 1rem;
}

#comicUploader.dropzone {
  display: flex;
  min-height: 80px;
  cursor: pointer;
  align-items: center;
  justify-content: center;
  border-radius: 0.5rem;
  border-width: 2px;
  border-style: dashed;
  --tw-border-opacity: 1;
  border-color: rgb(96 165 250 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(239 246 255 / var(--tw-bg-opacity, 1));
  padding: 1rem;
  text-align: center;
  transition-property: color, background-color, border-color, text-decoration-color, fill, stroke;
  transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1);
  transition-duration: 150ms;
}

#comicUploader.dropzone:hover {
  --tw-bg-opacity: 1;
  background-color: rgb(219 234 254 / var(--tw-bg-opacity, 1));
}

#comicUploader.dropzone .dz-message {
  font-size: 0.875rem;
  line-height: 1.25rem;
  font-weight: 500;
  --tw-text-opacity: 1;
  color: rgb(29 78 216 / var(--tw-text-opacity, 1));
}

#comicUploader.dropzone .dz-message i {
  margin-right: 0.5rem;
}

#editComicImagesContainer {
  margin-top: 0.25rem;
  display: grid;
  max-height: 60vh;
  min-height: 150px;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 0.75rem;
  overflow-y: auto;
  border-radius: 0.5rem;
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(229 231 235 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(255 255 255 / var(--tw-bg-opacity, 1));
  padding: 0.75rem;
  --tw-shadow: inset 0 2px 4px 0 rgb(0 0 0 / 0.05);
  --tw-shadow-colored: inset 0 2px 4px 0 var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
}

@media (min-width: 640px) {
  #editComicImagesContainer {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }
}

@media (min-width: 768px) {
  #editComicImagesContainer {
    grid-template-columns: repeat(5, minmax(0, 1fr));
  }
}

@media (min-width: 1024px) {
  #editComicImagesContainer {
    grid-template-columns: repeat(6, minmax(0, 1fr));
  }
}

/* Border thường */

#editComicImagesContainer:empty::before {
  content: 'Chưa có ảnh nào.';
  display: block;
  width: 100%;
  padding-top: 2.5rem;
  padding-bottom: 2.5rem;
  text-align: center;
  font-size: 0.875rem;
  line-height: 1.25rem;
  font-style: italic;
  --tw-text-opacity: 1;
  color: rgb(107 114 128 / var(--tw-text-opacity, 1));
}

/* Item ảnh */

.edit-comic-image-item {
  display: flex;
  width: 100%;
  cursor: grab;
  flex-direction: column;
  align-items: center;
  border-radius: 0.5rem;
  border-width: 1px;
  --tw-bg-opacity: 1;
  background-color: rgb(255 255 255 / var(--tw-bg-opacity, 1));
  padding: 0.5rem;
  --tw-shadow: 0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1);
  --tw-shadow-colored: 0 1px 3px 0 var(--tw-shadow-color), 0 1px 2px -1px var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
}

.edit-comic-image-item:hover {
  --tw-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1);
  --tw-shadow-colored: 0 4px 6px -1px var(--tw-shadow-color), 0 2px 4px -2px var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
}

.edit-comic-image-item {
  position: relative;
  transition: box-shadow 0.2s ease;
  aspect-ratio: 3 / 5;
}

/* Tăng chiều cao để chứa nút rõ hơn */

.edit-comic-image-item .edit-image-thumb {
  display: flex;
  height: 100%;
  width: 100%;
  flex: 1 1 0%;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  border-top-left-radius: 0.25rem;
  border-top-right-radius: 0.25rem;
  border-bottom-width: 1px;
  --tw-bg-opacity: 1;
  background-color: rgb(243 244 246 / var(--tw-bg-opacity, 1));
}

/* Ảnh chiếm phần lớn */

.edit-comic-image-item .edit-image-thumb img {
  max-height: 100%;
  max-width: 100%;
  -o-object-fit: contain;
     object-fit: contain;
}

.edit-comic-image-item .file-info-actions {
  width: 100%;
  border-bottom-right-radius: 0.25rem;
  border-bottom-left-radius: 0.25rem;
  --tw-bg-opacity: 1;
  background-color: rgb(249 250 251 / var(--tw-bg-opacity, 1));
  padding: 0.375rem;
}

/* Phần chứa tên và nút */

.edit-comic-image-item .file-name-display {
  height: 1.5rem;
  width: 100%;
  overflow: hidden;
  word-break: break-all;
  text-align: center;
  font-size: 10px;
  line-height: 1.25;
  --tw-text-opacity: 1;
  color: rgb(75 85 99 / var(--tw-text-opacity, 1));
}

/* 2 dòng tên file */

.item-status-new .file-name-display::before {
  content: '\f058';
  /* Icon check */
  font-family: 'Font Awesome 6 Free';
  margin-right: 0.25rem;
  font-size: 0.75rem;
  line-height: 1rem;
  font-weight: 900;
  --tw-text-opacity: 1;
  color: rgb(34 197 94 / var(--tw-text-opacity, 1));
}

.item-status-replaced .file-name-display::before {
  content: '\f044';
  /* Icon edit */
  font-family: 'Font Awesome 6 Free';
  margin-right: 0.25rem;
  font-size: 0.75rem;
  line-height: 1rem;
  font-weight: 900;
  --tw-text-opacity: 1;
  color: rgb(234 179 8 / var(--tw-text-opacity, 1));
}

.edit-comic-image-item .image-actions {
  display: flex;
  width: 100%;
  justify-content: center;
}

.edit-comic-image-item .image-actions > :not([hidden]) ~ :not([hidden]) {
  --tw-space-x-reverse: 0;
  margin-right: calc(1rem * var(--tw-space-x-reverse));
  margin-left: calc(1rem * calc(1 - var(--tw-space-x-reverse)));
}

.edit-comic-image-item .image-actions {
  padding-top: 0.25rem;
}

/* Nút luôn hiện */

.edit-comic-image-item .action-btn {
  cursor: pointer;
  border-width: 0px;
  background-color: transparent;
  padding: 0.125rem;
  font-size: 1rem;
  line-height: 1.5rem;
  --tw-text-opacity: 1;
  color: rgb(107 114 128 / var(--tw-text-opacity, 1));
  transition-property: color, background-color, border-color, text-decoration-color, fill, stroke;
  transition-timing-function: cubic-bezier(0.4, 0, 0.2, 1);
  transition-duration: 150ms;
}

.edit-comic-image-item .action-btn:hover {
  --tw-text-opacity: 1;
  color: rgb(37 99 235 / var(--tw-text-opacity, 1));
}

.edit-comic-image-item .delete-btn {
  --tw-text-opacity: 1;
  color: rgb(239 68 68 / var(--tw-text-opacity, 1));
}

.edit-comic-image-item .delete-btn:hover {
  --tw-text-opacity: 1;
  color: rgb(220 38 38 / var(--tw-text-opacity, 1));
}

.sortable-ghost {
  --tw-border-opacity: 1;
  border-color: rgb(147 197 253 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(219 234 254 / var(--tw-bg-opacity, 1));
  opacity: 0.4;
}

.sortable-chosen {
  --tw-shadow: 0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1);
  --tw-shadow-colored: 0 10px 15px -3px var(--tw-shadow-color), 0 4px 6px -4px var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
  --tw-ring-offset-shadow: var(--tw-ring-inset) 0 0 0 var(--tw-ring-offset-width) var(--tw-ring-offset-color);
  --tw-ring-shadow: var(--tw-ring-inset) 0 0 0 calc(2px + var(--tw-ring-offset-width)) var(--tw-ring-color);
  box-shadow: var(--tw-ring-offset-shadow), var(--tw-ring-shadow), var(--tw-shadow, 0 0 #0000);
  --tw-ring-opacity: 1;
  --tw-ring-color: rgb(59 130 246 / var(--tw-ring-opacity, 1));
  --tw-ring-offset-width: 1px;
}

.hidden {
  display: none !important;
}

/* Style cho khu vực text truyện chữ */

#pnlNovelContent .novel-content-wrapper > :not([hidden]) ~ :not([hidden]) {
  --tw-space-y-reverse: 0;
  margin-top: calc(1.25rem * calc(1 - var(--tw-space-y-reverse)));
  margin-bottom: calc(1.25rem * var(--tw-space-y-reverse));
}

#pnlNovelContent .novel-content-wrapper {
  border-radius: 0.375rem;
  border-width: 1px;
  --tw-bg-opacity: 1;
  background-color: rgb(249 250 251 / var(--tw-bg-opacity, 1));
  padding: 1.25rem;
}

/* Tăng padding, spacing */

#pnlExistingNovelFile {
  border-radius: 0.25rem;
  border-width: 1px;
  --tw-border-opacity: 1;
  border-color: rgb(209 213 219 / var(--tw-border-opacity, 1));
  --tw-bg-opacity: 1;
  background-color: rgb(255 255 255 / var(--tw-bg-opacity, 1));
  padding: 0.75rem;
  --tw-shadow: 0 1px 2px 0 rgb(0 0 0 / 0.05);
  --tw-shadow-colored: 0 1px 2px 0 var(--tw-shadow-color);
  box-shadow: var(--tw-ring-offset-shadow, 0 0 #0000), var(--tw-ring-shadow, 0 0 #0000), var(--tw-shadow);
}

#pnlExistingNovelFile .existing-file-link {
  flex: 1 1 0%;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Liberation Mono", "Courier New", monospace;
  font-size: 0.875rem;
  line-height: 1.25rem;
  --tw-text-opacity: 1;
  color: rgb(37 99 235 / var(--tw-text-opacity, 1));
}

#pnlExistingNovelFile .existing-file-link:hover {
  --tw-text-opacity: 1;
  color: rgb(30 64 175 / var(--tw-text-opacity, 1));
  text-decoration-line: underline;
}

    </style>
</asp:Content>

<asp:Content ID="Content2" ContentPlaceHolderID="ContentPlaceHolder1" runat="server">
    <div class="container mx-auto px-4 py-6 max-w-4xl">
        <div class="bg-white p-4 rounded-lg shadow mb-6 border border-gray-100">
             <h2 class="text-xl font-semibold text-gray-800 mb-2"><asp:Label ID="lblPageModeTitle" runat="server" Text="Sửa Nội Dung Chương"></asp:Label></h2>
             <p class="text-sm text-gray-600"><strong>Sách:</strong> <asp:Label ID="lblBookTitleContext" runat="server" Text="[Sách]" CssClass="font-medium text-gray-800"></asp:Label> (ID: <asp:Label ID="lblSachIDContext" runat="server" CssClass="font-mono"></asp:Label>) - <strong>Loại:</strong> <asp:Label ID="lblLoaiSachContext" runat="server" Text="[Loại]" CssClass="font-medium text-gray-800"></asp:Label></p>
             <asp:HyperLink ID="hlBackToList" runat="server" CssClass="mt-2 inline-block text-sm text-blue-600 hover:text-blue-800 hover:underline transition-colors"><i class="fas fa-arrow-left mr-1"></i> Quay lại Danh sách chương</asp:HyperLink>
        </div>

        <asp:Panel ID="pnlMessage" runat="server" Visible="false" CssClass="message-panel" EnableViewState="false"><asp:Label ID="lblFormMessage" runat="server"></asp:Label></asp:Panel>
        <asp:ValidationSummary ID="vsChapterForm" runat="server" CssClass="bg-red-50 border border-red-200 p-3 rounded-md mb-4 text-sm text-red-700" HeaderText="Vui lòng sửa các lỗi sau:" ValidationGroup="ChapterValidation" DisplayMode="BulletList" ShowSummary="true" style="display: none;" />

        <div class="bg-white p-6 rounded-lg shadow-md">
            <%-- Hidden fields --%>
            <asp:HiddenField ID="hfSachID" runat="server" />
            <asp:HiddenField ID="hfIDNoiDung" runat="server" />
            <asp:HiddenField ID="hfLoaiSach" runat="server" />
            <asp:HiddenField ID="hfCurrentDuongDan" runat="server" />
            <asp:HiddenField ID="hfComicImageOrder" runat="server" />
            <asp:HiddenField ID="hfComicImagesToDelete" runat="server" />
            <asp:HiddenField ID="hfComicNewFiles" runat="server" />
            <asp:HiddenField ID="hfComicImagesToReplace" runat="server" />
            <asp:HiddenField ID="hfOriginalNovelText" runat="server" />
            <asp:HiddenField ID="hfOriginalTenChuong" runat="server" />

            <div class="mb-6 pb-6 border-b border-gray-200">
                 <h4 class="text-lg font-semibold text-gray-800 mb-4">Thông Tin Cơ Bản</h4> <%-- Tăng mb --%>
                 <div class="grid grid-cols-1 md:grid-cols-3 gap-4 items-baseline">
                     <div>
                         <label class="form-label">Số Chương</label>
                         <asp:TextBox ID="txtSoChuong" runat="server" TextMode="Number" CssClass="form-control" ReadOnly="true" Enabled="false"></asp:TextBox>
                     </div>
                     <div class="md:col-span-2">
                         <label for="<%=txtTenChuong.ClientID %>" class="form-label">Tên Chương (Tùy chọn)</label>
                         <div class="flex items-center gap-2">
                             <asp:TextBox ID="txtTenChuong" runat="server" CssClass="form-control flex-grow" MaxLength="255"></asp:TextBox>
                             <asp:Button ID="btnSaveTenChuong" runat="server" Text="Lưu Tên" ToolTip="Chỉ lưu lại tên chương" CssClass="btn-action btn-success btn-sm flex-shrink-0" OnClick="btnSaveTenChuong_Click" CausesValidation="false" />
                         </div>
                     </div>
                 </div>
            </div>

            <%-- ==================== Panel Truyện Chữ ==================== --%>
            <asp:Panel ID="pnlNovelContent" runat="server" Visible="false">
                 <h4 class="text-lg font-semibold text-gray-800 mb-4">Cập Nhật Nội Dung Truyện Chữ</h4>
                 <div class="novel-content-wrapper space-y-5">
                     <%-- Panel hiển thị file cũ --%>
                     <asp:Panel ID="pnlExistingNovelFile" runat="server" Visible="false" CssClass="p-3 bg-white border border-gray-300 rounded shadow-sm">
                        <p class="text-sm font-medium text-gray-700 mb-1">File nội dung hiện tại:</p>
                        <div class="flex items-center">
                            <i class="fas fa-file-alt text-gray-500 mr-2 text-lg"></i>
                            <%-- **** ĐÂY LÀ DÒNG ĐÃ ĐƯỢC THÊM VÀO **** --%>
                            <asp:HyperLink ID="hlCurrentNovelFile" runat="server" Target="_blank" CssClass="existing-file-link text-blue-600 hover:text-blue-800 hover:underline text-sm font-mono flex-1 truncate"></asp:HyperLink>
                            <%-- ****************************************** --%>
                        </div>
                        <p class="text-xs text-gray-500 mt-1.5">Tải file mới hoặc sửa nội dung bên dưới sẽ thay thế file này.</p>
                     </asp:Panel>

                     <%-- Các control upload và textbox khác --%>
                     <div>
                         <label for="<%=fuFileTieuThuyet.ClientID %>" class="form-label">Tùy chọn 1: Tải văn bản mới thay thế (TXT)</label>
                         <asp:FileUpload ID="fuFileTieuThuyet" runat="server" CssClass="file-input-styled" />
                         <asp:RegularExpressionValidator ID="revFileTieuThuyet" runat="server" ControlToValidate="fuFileTieuThuyet"
                            ErrorMessage="Vui lòng chuyển nội dung sang TXT trước khi tải lên."
                            ValidationExpression="^.*\.(txt|TXT)$" Display="Dynamic"
                            CssClass="validation-error" ValidationGroup="ChapterValidation" Enabled="false"></asp:RegularExpressionValidator>
                     </div>
                     <div>
                         <label for="<%=txtNoiDungChu.ClientID %>" class="form-label">Tùy chọn 2: Nhập/Sửa Nội Dung Trực Tiếp</label>
                         <%-- Tăng Rows và min-height --%>
                         <asp:Label ID="lblNovelFileReadError" runat="server" CssClass="validation-error" Visible="false" EnableViewState="false"></asp:Label>
                         <asp:TextBox ID="txtNoiDungChu" runat="server" CssClass="form-control min-h-[500px]" Rows="30" TextMode="MultiLine" Width="852px"></asp:TextBox>
                     </div>
                     <asp:CustomValidator ID="cvNovelContentRequired" runat="server"
                        ErrorMessage="Không thể xóa hết nội dung. Phải có nội dung chữ hoặc tải file mới."
                        Display="Dynamic" CssClass="validation-error" ValidationGroup="ChapterValidation"
                        OnServerValidate="cvNovelContentRequired_ServerValidate" ClientValidationFunction="validateNovelContent_Client_Edit" Enabled="false"/>
                 </div>
            </asp:Panel>

            <%-- ==================== Panel Truyện Tranh ==================== --%>
            <asp:Panel ID="pnlComicContent" runat="server" Visible="false">
                <h4 class="text-lg font-semibold text-gray-800 mb-4">Cập Nhật Nội Dung Truyện Tranh</h4>
                <div class="mb-4 p-4 border rounded-md bg-gray-50">
                    <label class="form-label mb-2 text-sm">Thêm ảnh mới vào cuối danh sách:</label>
                    <div id="comicUploaderWrapper">
                        <%-- Dropzone làm nút chính --%>
                        <div id="comicUploader" class="dropzone"></div>
                    </div>
                </div>
                <label class="form-label mt-4">Ảnh Hiện Tại & Ảnh Mới (Kéo thả sắp xếp, <i class="fas fa-sync-alt text-blue-600"></i> thay thế, <i class="fas fa-trash text-red-600"></i> xóa):</label>
                <div id="editComicImagesContainer" class="dropzone-previews"></div> <%-- Preview container --%>
                <asp:CustomValidator ID="cvAnhTruyenRequired" runat="server" ErrorMessage="Phải còn lại ít nhất một ảnh." CssClass="validation-error" Display="Dynamic" ValidationGroup="ChapterValidation" ClientValidationFunction="validateEditComicImageRequired" OnServerValidate="cvAnhTruyenRequired_ServerValidate" Enabled="false"/>
                <input type="file" id="fuEditComicImageReplace" class="hidden" accept="image/*" onchange="handleComicImageReplaceUpload(event)">
            </asp:Panel>

            <%-- ==================== Nút Actions ==================== --%>
            <div class="mt-8 flex flex-col sm:flex-row sm:justify-between items-center border-t border-gray-200 pt-6 gap-4">
                 <asp:Button ID="btnCancel" runat="server" Text="Hủy Bỏ" CssClass="btn-action btn-secondary w-full sm:w-auto order-3 sm:order-1" OnClick="btnCancel_Click" CausesValidation="false" />
                 <div class="flex flex-col sm:flex-row gap-2 w-full sm:w-auto order-1 sm:order-2">
                    <%-- Nút này trùng chức năng với nút trên phần Tên Chương, có thể xem xét bỏ đi --%>
                    <asp:Button ID="Button1" runat="server" Text="Lưu Chỉ Tên Chương" ToolTip="Chỉ lưu lại tên chương đã sửa" CssClass="btn-action btn-success btn-sm w-full sm:w-auto" OnClick="btnSaveTenChuong_Click" CausesValidation="false" />
                    <asp:Button ID="btnSaveNoiDung" runat="server" Text="Lưu Thay Đổi Nội Dung" ToolTip="Lưu tất cả thay đổi về nội dung (ảnh hoặc text)" CssClass="btn-action btn-primary w-full sm:w-auto" OnClick="btnSaveNoiDung_Click" ValidationGroup="ChapterValidation" OnClientClick="return prepareSubmitData_Edit();" />
                 </div>
            </div>
        </div>
    </div>

    <%-- ==================== JavaScript ==================== --%>
    <script type="text/javascript">
        // --- Configuration ---
        const comicUploadPanel = document.getElementById('<%= pnlComicContent.ClientID %>');
        const imageOrderHiddenField = document.getElementById('<%= hfComicImageOrder.ClientID %>');
        const imagesToDeleteHiddenField = document.getElementById('<%= hfComicImagesToDelete.ClientID %>');
        const imagesToReplaceHiddenField = document.getElementById('<%= hfComicImagesToReplace.ClientID %>');
        const newFilesHiddenField = document.getElementById('<%= hfComicNewFiles.ClientID %>');
        const dropzoneElementSelector = '#comicUploader';
        const editPreviewContainer = document.getElementById('editComicImagesContainer');
        const replaceFileInput = document.getElementById('fuEditComicImageReplace');
        const uploadHandlerUrl = '<%= ResolveUrl("~/Handlers/UploadHandler.ashx") %>';
        const maxFilesizeMB = <%= MaxFileSizePerImageMb %>; // Lấy từ code-behind
        const allowedImageExtensions = ('<%= string.Join(",", AllowedImageExtensions) %>').split('.'); // Sửa lại cách split
        const combinedAcceptedFiles = allowedImageExtensions.map(ext => "." + ext + ",image/" + ext).join(','); // Format cho dropzone
        const maxFileSizeClient = maxFilesizeMB * 1024 * 1024; // Kích thước tối đa tính bằng bytes cho client-side validation

        // --- State ---
        let currentComicImagesState = [];
        let myDropzoneInstanceEdit = null;
        let sortableInstanceEdit = null;
        let replaceTargetInfo = { itemId: null, element: null };

        // --- Initialization ---
        document.addEventListener('DOMContentLoaded', () => {
            const isComicPanelVisible = comicUploadPanel && comicUploadPanel.offsetParent !== null;
            if (isComicPanelVisible) {
                initializeNewFileDropzone();
                initializeEditSortable(); // Gọi Sortable sau khi có thể đã có ảnh ban đầu
            }
            // Ẩn Validation Summary ban đầu
            const validationSummary = document.getElementById('<%= vsChapterForm.ClientID %>');
            if (validationSummary) validationSummary.style.display = 'none';

            // Gọi hàm khởi tạo dữ liệu ảnh ban đầu (nếu có)
            // Chú ý: Cần gọi initializeComicEditor từ code-behind sau khi load dữ liệu
            // Ví dụ: ScriptManager.RegisterStartupScript(this, GetType(), "initComic", $"initializeComicEditor('{jsonString}');", true);
        });

        // --- Dropzone Setup (Chỉ để THÊM file mới) ---
        function initializeNewFileDropzone() {
            if (myDropzoneInstanceEdit) return; // Đã khởi tạo rồi
            Dropzone.autoDiscover = false;
            const dzElement = document.querySelector(dropzoneElementSelector);
            if (!dzElement) {
                console.error('Dropzone element not found for adding new files.');
                return;
            }
            try {
                myDropzoneInstanceEdit = new Dropzone(dzElement, {
                    url: uploadHandlerUrl,
                    paramName: "file",
                    maxFilesize: maxFilesizeMB, // MB
                    acceptedFiles: combinedAcceptedFiles,
                    clickable: true,
                    createImageThumbnails: false, // Không tạo thumbnail tự động trong khu vực này
                    previewsContainer: false, // Không dùng preview của dropzone ở đây
                    dictDefaultMessage: `<i class="fas fa-cloud-upload-alt mr-2"></i> Kéo thả hoặc nhấp vào đây để thêm ảnh mới`,
                    init: function () {
                        const dz = this;
                        this.on("success", function (file, response) {
                            // console.log("Upload success:", file, response);
                            // Phải có response hợp lệ và có fileName được trả về từ handler
                            if (response && response.fileName && !response.error && file.upload && file.upload.uuid) {
                                const newId = `new_${file.upload.uuid}`; // ID duy nhất cho file mới
                                let blobUrl = null;
                                try {
                                    blobUrl = URL.createObjectURL(file); // Tạo URL tạm để hiển thị ảnh
                                } catch (e) { console.warn("Cannot create blob URL for new file", e); }

                                const newItem = {
                                    id: newId,
                                    originalPath: null, // File mới chưa có path gốc
                                    url: blobUrl, // Dùng blob URL để preview
                                    isExisting: false,
                                    tempFileName: response.fileName, // Tên file tạm trên server
                                    displayName: file.name, // Tên gốc của file
                                    newFileBlobUrl: blobUrl // Lưu lại để revoke sau
                                };
                                currentComicImagesState.push(newItem); // Thêm vào cuối danh sách state
                                renderComicEditPreview(); // Vẽ lại toàn bộ preview
                                dz.removeFile(file); // Xóa file khỏi giao diện Dropzone gốc (nếu có)
                            } else {
                                const msg = (response && response.error) ? response.error : "Lỗi không xác định từ server.";
                                alert(`Lỗi tải ảnh mới '${file.name}': ${msg}`);
                                dz.removeFile(file);
                            }
                        });
                        this.on("error", function (file, errorMessage) {
                            // console.error("Upload error:", file, errorMessage);
                            const msg = (typeof errorMessage === "string") ? errorMessage : ((errorMessage && errorMessage.error) ? errorMessage.error : "Lỗi không xác định.");
                            alert(`Lỗi tải ảnh mới '${file.name}': ${msg}`);
                            dz.removeFile(file);
                        });
                    }
                });
                console.log('Dropzone for adding new files initialized.');
            } catch (e) {
                console.error("Error initializing new file Dropzone:", e);
                alert("Không thể khởi tạo khu vực tải ảnh mới. Vui lòng tải lại trang.");
            }
        }

        // --- Sortable Setup ---
        function initializeEditSortable() {
            if (!editPreviewContainer || typeof Sortable === 'undefined') {
                console.warn("Edit preview container or SortableJS not found.");
                return;
            }
            // Hủy instance cũ nếu có để tránh lỗi
            if (sortableInstanceEdit) {
                try { sortableInstanceEdit.destroy(); } catch (e) { console.warn("Could not destroy previous sortable instance", e); }
                sortableInstanceEdit = null;
            }
            // Chỉ khởi tạo Sortable nếu có ít nhất 1 ảnh
            if (currentComicImagesState.length >= 1) {
                try {
                    sortableInstanceEdit = Sortable.create(editPreviewContainer, {
                        animation: 150, // ms, animation speed moving items when sorting, `0` — without animation
                        draggable: ".edit-comic-image-item", // Specifies which items inside the element should be draggable
                        ghostClass: 'sortable-ghost', // Class name for the drop placeholder
                        chosenClass: 'sortable-chosen', // Class name for the chosen item
                        // handle: '.drag-handle', // Nếu muốn dùng handle riêng để kéo
                        onEnd: (evt) => {
                            // Cập nhật lại thứ tự trong state internal dựa trên DOM
                            updateStateOrderFromDOM();
                        }
                    });
                    // console.log("Sortable initialized for edit container.");
                } catch (e) {
                    console.error("Failed to initialize edit Sortable:", e);
                }
            } else {
                // console.log("No items to sort, Sortable not initialized.");
            }
        }

        // --- Edit Logic ---
        // Hàm này được gọi từ code-behind với dữ liệu ảnh hiện có
        function initializeComicEditor(existingImagesJson) {
            // console.log("Initializing comic editor with data:", existingImagesJson);
            currentComicImagesState = []; // Reset state
            resetHiddenFields(); // Reset hidden fields

            if (existingImagesJson && typeof existingImagesJson === 'string' && existingImagesJson !== "null" && existingImagesJson !== "[]") {
                try {
                    const existingImages = JSON.parse(existingImagesJson);
                    if (Array.isArray(existingImages)) {
                        existingImages.forEach((imgData, index) => {
                            if (!imgData || !imgData.path || !imgData.url) {
                                console.warn("Skipping invalid initial image data:", imgData);
                                return;
                            }
                            currentComicImagesState.push({
                                id: `existing_${index}_${Math.random().toString(36).substr(2, 5)}`, // ID duy nhất tạm thời
                                originalPath: imgData.path,
                                url: imgData.url, // URL để hiển thị
                                isExisting: true,
                                tempFileName: null, // Chưa có file thay thế
                                displayName: imgData.name || imgData.path.split('/').pop(), // Tên hiển thị
                                newFileBlobUrl: null // Chưa có blob URL
                            });
                        });
                    }
                } catch (e) {
                    console.error("Error parsing existing image JSON:", e);
                    alert("Lỗi đọc dữ liệu ảnh hiện có.");
                }
            }
            renderComicEditPreview(); // Render lại giao diện dựa trên state đã được khởi tạo
        }

        // Render lại toàn bộ danh sách ảnh trong khu vực edit
        function renderComicEditPreview() {
            if (!editPreviewContainer) return;
            editPreviewContainer.innerHTML = ''; // Xóa hết nội dung cũ

            if (currentComicImagesState.length === 0) {
                editPreviewContainer.classList.remove('has-images'); // Thêm class để style khi rỗng (nếu cần)
                // Hiển thị thông báo rỗng bằng CSS :empty::before
            } else {
                editPreviewContainer.classList.add('has-images');
                currentComicImagesState.forEach(item => {
                    const el = createComicEditItemElement(item);
                    if (el) editPreviewContainer.appendChild(el);
                });
            }
            initializeEditSortable(); // Khởi tạo lại Sortable sau khi render
            updateHiddenFieldsAndValidate(); // Cập nhật hidden fields và validate
        }

        // Tạo HTML cho một item ảnh
        function createComicEditItemElement(item) {
            const div = document.createElement('div');
            div.className = 'edit-comic-image-item';
            div.setAttribute('data-id', item.id);
            if (item.originalPath) div.setAttribute('data-original-path', item.originalPath);
            if (item.tempFileName) div.setAttribute('data-temp-filename', item.tempFileName);

            // Thêm class trạng thái
            let statusClass = '';
            if (!item.isExisting) {
                statusClass = 'item-status-new'; // Ảnh mới thêm
            } else if (item.tempFileName) {
                statusClass = 'item-status-replaced'; // Ảnh cũ bị thay thế
            }
            if (statusClass) div.classList.add(statusClass);

            // Thumbnail container
            const thumbDiv = document.createElement('div');
            thumbDiv.className = 'edit-image-thumb';

            const img = document.createElement('img');
            img.alt = `Ảnh ${item.displayName || '[Ảnh không tên]'}`;
            let imageUrl = item.newFileBlobUrl || item.url || ''; // Ưu tiên blob URL nếu có (ảnh mới/thay thế)
            img.src = imageUrl;
            // Xử lý lỗi load ảnh
            img.onerror = () => {
                img.alt = 'Lỗi tải ảnh';
                thumbDiv.innerHTML = '<i class="fas fa-image text-gray-300 text-2xl"></i>'; // Icon placeholder
                div.classList.add('status-error'); // Thêm class lỗi nếu cần style riêng
            };
            thumbDiv.appendChild(img);

            // Info & Actions container
            const infoActionsDiv = document.createElement('div');
            infoActionsDiv.className = 'file-info-actions';

            // File name display
            const nameDiv = document.createElement('div');
            nameDiv.className = 'file-name-display';
            nameDiv.textContent = item.displayName || (item.originalPath ? item.originalPath.split('/').pop() : '[Ảnh không tên]');
            nameDiv.title = nameDiv.textContent; // Tooltip cho tên dài
            infoActionsDiv.appendChild(nameDiv);

            // Actions (Replace, Delete)
            const actionsDiv = document.createElement('div');
            actionsDiv.className = 'image-actions';

            // Replace Button
            const replaceBtn = document.createElement('button');
            replaceBtn.type = 'button';
            replaceBtn.className = 'action-btn replace-btn';
            replaceBtn.title = 'Thay thế ảnh này';
            replaceBtn.innerHTML = '<i class="fas fa-sync-alt fa-fw"></i>';
            replaceBtn.onclick = (e) => {
                e.stopPropagation(); // Ngăn sự kiện click lan ra item (nếu có)
                triggerComicImageReplace(div, item.id);
            };
            actionsDiv.appendChild(replaceBtn);

            // Delete Button
            const deleteBtn = document.createElement('button');
            deleteBtn.type = 'button';
            deleteBtn.className = 'action-btn delete-btn';
            deleteBtn.title = 'Xóa ảnh này';
            deleteBtn.innerHTML = '<i class="fas fa-trash fa-fw"></i>';
            deleteBtn.onclick = (e) => {
                e.stopPropagation();
                deleteComicEditImage(item.id);
            };
            actionsDiv.appendChild(deleteBtn);
            infoActionsDiv.appendChild(actionsDiv);

            // Append parts to the main div
            div.appendChild(thumbDiv);
            div.appendChild(infoActionsDiv);

            return div;
        }

        // Kích hoạt input file ẩn để chọn file thay thế
        function triggerComicImageReplace(element, itemId) {
            // console.log(`Triggering replace for item ID: ${itemId}`);
            replaceTargetInfo = { itemId: itemId, element: element }; // Lưu thông tin item cần thay thế
            replaceFileInput.value = null; // Reset input để có thể chọn lại cùng file
            replaceFileInput.click();
        }

        // Xử lý sau khi người dùng chọn file thay thế
        function handleComicImageReplaceUpload(event) {
            if (!replaceTargetInfo || !replaceTargetInfo.itemId || !event.target.files || event.target.files.length === 0) {
                resetReplacementState();
                return;
            }

            const file = event.target.files[0];
            const targetItemId = replaceTargetInfo.itemId;
            // console.log(`Replacing item ${targetItemId} with file:`, file.name);

            // === Client-side Validation ===
            const allowedTypes = ['image/jpeg', 'image/png', 'image/gif'];
            if (!allowedTypes.includes(file.type)) {
                alert(`Lỗi: Định dạng file thay thế không hợp lệ (${file.type}). Chỉ chấp nhận JPG, PNG, GIF.`);
                resetReplacementState();
                return;
            }
            if (file.size > maxFileSizeClient) {
                alert(`Lỗi: File thay thế '${file.name}' quá lớn (tối đa ${formatFileSize(maxFileSizeClient)}).`);
                resetReplacementState();
                return;
            }
            // === End Client-side Validation ===

            const itemIndex = currentComicImagesState.findIndex(item => item.id === targetItemId);
            if (itemIndex > -1) {
                const itemToUpdate = currentComicImagesState[itemIndex];
                const formData = new FormData();
                formData.append("file", file); // "file" phải khớp với paramName của handler

                // Hiển thị trạng thái đang tải (tùy chọn)
                if (replaceTargetInfo.element) replaceTargetInfo.element.style.opacity = '0.5';

                // Gọi Upload Handler để tải file thay thế lên và lấy tên tạm
                fetch(uploadHandlerUrl, {
                    method: 'POST',
                    body: formData
                })
                    .then(response => {
                        if (!response.ok) {
                            // Cố gắng đọc lỗi JSON từ server nếu có
                            return response.json().then(err => { throw new Error(err.error || `Lỗi server: ${response.status}`); });
                        }
                        return response.json(); // Parse JSON response
                    })
                    .then(data => {
                        // console.log("Replace upload response:", data);
                        if (data && data.fileName && !data.error) {
                            // --- Cập nhật state của item ---
                            // 1. Giải phóng blob URL cũ nếu có (của lần thay thế trước đó hoặc file mới)
                            if (itemToUpdate.newFileBlobUrl) {
                                try { URL.revokeObjectURL(itemToUpdate.newFileBlobUrl); } catch (e) { console.warn("Could not revoke old blob URL", e); }
                            }
                            // 2. Lưu tên file tạm mới từ server
                            itemToUpdate.tempFileName = data.fileName;
                            // 3. Cập nhật tên hiển thị
                            itemToUpdate.displayName = file.name;
                            // 4. Nếu item này là ảnh gốc (isExisting=true) và đã bị đánh dấu xóa trước đó,
                            //    thì bây giờ nó được thay thế -> hủy việc xóa path gốc.
                            if (itemToUpdate.isExisting && itemToUpdate.originalPath) {
                                removePathFromDeleteList(itemToUpdate.originalPath);
                            }
                            // 5. Tạo blob URL mới cho ảnh vừa tải lên để preview
                            try {
                                itemToUpdate.newFileBlobUrl = URL.createObjectURL(file);
                            } catch (e) {
                                console.error("Cannot create blob URL for replacement file", e);
                                itemToUpdate.newFileBlobUrl = null; // Không có preview nếu lỗi
                            }

                            // Render lại giao diện để hiển thị ảnh mới và trạng thái 'replaced'
                            renderComicEditPreview();
                        } else {
                            // Lỗi từ handler
                            const errorMsg = data.error || "Lỗi không xác định khi tải file thay thế.";
                            alert(`Lỗi tải file thay thế '${file.name}': ${errorMsg}`);
                            if (replaceTargetInfo.element) replaceTargetInfo.element.style.opacity = '1'; // Khôi phục opacity
                        }
                        resetReplacementState(); // Reset trạng thái thay thế
                    })
                    .catch(error => {
                        console.error("Fetch error during replacement upload:", error);
                        alert(`Lỗi mạng hoặc lỗi server khi tải file thay thế '${file.name}': ${error.message}`);
                        if (replaceTargetInfo.element) replaceTargetInfo.element.style.opacity = '1'; // Khôi phục opacity
                        resetReplacementState();
                    });
            } else {
                alert("Lỗi: Không tìm thấy ảnh cần thay thế trong danh sách.");
                resetReplacementState();
            }
        }

        // Xóa một item ảnh khỏi danh sách
        function deleteComicEditImage(itemId) {
            if (!confirm("Bạn chắc chắn muốn xóa ảnh này?")) return;

            const itemIndex = currentComicImagesState.findIndex(item => item.id === itemId);
            if (itemIndex > -1) {
                const deletedItem = currentComicImagesState.splice(itemIndex, 1)[0]; // Xóa khỏi state và lấy item đã xóa

                // Nếu item bị xóa là một ảnh đã tồn tại (isExisting=true)
                // VÀ nó chưa bị thay thế bởi file mới (tempFileName=null)
                // -> thì cần thêm đường dẫn gốc của nó vào danh sách cần xóa trên server.
                if (deletedItem.isExisting && deletedItem.originalPath && !deletedItem.tempFileName) {
                    addPathToDeleteList(deletedItem.originalPath);
                }

                // Nếu item bị xóa có file tạm (là file mới hoặc file thay thế) -> cần xử lý xóa file tạm này (optional, tùy logic handler)
                if (deletedItem.tempFileName) {
                    // console.log(`Need to consider deleting temp file on server (optional): ${deletedItem.tempFileName}`);
                    // Có thể gọi handler để xóa file tạm ngay, hoặc để server tự dọn dẹp sau.
                }

                // Giải phóng blob URL nếu có (của file mới/thay thế)
                if (deletedItem.newFileBlobUrl) {
                    try { URL.revokeObjectURL(deletedItem.newFileBlobUrl); } catch (e) { console.warn("Could not revoke blob URL of deleted item", e); }
                }
                // Cũng giải phóng URL gốc nếu nó là blob (trường hợp hiếm)
                if (deletedItem.url && deletedItem.url.startsWith('blob:')) {
                    try { URL.revokeObjectURL(deletedItem.url); } catch (e) { }
                }


                renderComicEditPreview(); // Vẽ lại giao diện sau khi xóa
            } else {
                // console.warn(`Item ID ${itemId} not found for deletion.`);
            }
        }

        // Cập nhật thứ tự state dựa trên thứ tự các element trong DOM (sau khi kéo thả)
        function updateStateOrderFromDOM() {
            if (!editPreviewContainer) return;
            const newOrderedState = [];
            const previewElements = editPreviewContainer.querySelectorAll('.edit-comic-image-item');

            previewElements.forEach(element => {
                const itemId = element.getAttribute('data-id');
                const foundItem = currentComicImagesState.find(item => item.id === itemId);
                if (foundItem) {
                    newOrderedState.push(foundItem);
                } else {
                    // console.warn(`Item element with ID ${itemId} found in DOM but not in state.`);
                }
            });

            currentComicImagesState = newOrderedState; // Cập nhật state với thứ tự mới
            // console.log("Internal state reordered based on DOM.");
            updateHiddenFieldsAndValidate(); // Cập nhật hidden fields dựa trên state mới
        }

        // --- Hidden Field Management ---
        function updateHiddenFieldsAndValidate() {
            // Đảm bảo các hidden fields tồn tại
            if (!imageOrderHiddenField || !imagesToDeleteHiddenField || !imagesToReplaceHiddenField || !newFilesHiddenField) {
                console.error("One or more hidden fields for comic data are missing!");
                return;
            }

            const finalOrderIdentifiers = []; // Mảng chứa path gốc hoặc tên file tạm theo đúng thứ tự cuối cùng
            const replacements = []; // Mảng chứa các cặp { originalPath, tempFileName }
            const newFileTempNames = []; // Mảng chứa tên file tạm của các ảnh mới được thêm
            // Lấy danh sách path cần xóa hiện tại từ hidden field (để không thêm path đã bị thay thế vào order)
            const pathsToDelete = imagesToDeleteHiddenField.value ? imagesToDeleteHiddenField.value.split(',').map(p => p.trim()).filter(p => p) : [];

            currentComicImagesState.forEach(item => {
                let identifierForOrder = null;

                if (item.tempFileName) {
                    // Nếu có file tạm (ảnh mới hoặc ảnh thay thế)
                    identifierForOrder = item.tempFileName; // Dùng tên file tạm làm định danh thứ tự

                    if (item.isExisting && item.originalPath) {
                        // Nếu là ảnh gốc bị thay thế, thêm vào danh sách replacements
                        replacements.push({ originalPath: item.originalPath, tempFileName: item.tempFileName });
                    } else if (!item.isExisting) {
                        // Nếu là ảnh mới hoàn toàn, thêm tên file tạm vào danh sách new files
                        newFileTempNames.push(item.tempFileName);
                    }
                } else if (item.isExisting && item.originalPath) {
                    // Nếu là ảnh gốc VÀ không bị thay thế VÀ không nằm trong danh sách bị xóa
                    if (!pathsToDelete.includes(item.originalPath)) {
                        identifierForOrder = item.originalPath; // Dùng path gốc làm định danh thứ tự
                    }
                }
                // Chỉ thêm vào danh sách thứ tự nếu có định danh hợp lệ
                if (identifierForOrder) {
                    finalOrderIdentifiers.push(identifierForOrder);
                }
            });

            // Cập nhật giá trị các hidden fields
            const orderString = finalOrderIdentifiers.join(',');
            const replaceString = JSON.stringify(replacements);
            const newFilesString = newFileTempNames.join(',');
            // Chỉ cập nhật nếu giá trị thay đổi để tránh trigger không cần thiết
            if (imageOrderHiddenField.value !== orderString) {
                imageOrderHiddenField.value = orderString;
                // console.log("Updated hfComicImageOrder:", orderString);
            }
            // Danh sách xóa được cập nhật riêng bởi addPathToDeleteList/removePathFromDeleteList
            // nhưng cần đồng bộ lại ở đây nếu state thay đổi cách khác
            const currentDeleteString = imagesToDeleteHiddenField.value; // Giữ nguyên giá trị hiện tại từ các hàm add/remove
            // if (imagesToDeleteHiddenField.value !== currentDeleteString) {
            //    imagesToDeleteHiddenField.value = currentDeleteString;
            //    console.log("Updated hfComicImagesToDelete:", currentDeleteString);
            // }
            if (imagesToReplaceHiddenField.value !== replaceString) {
                imagesToReplaceHiddenField.value = replaceString;
                // console.log("Updated hfComicImagesToReplace:", replaceString);
            }
            if (newFilesHiddenField.value !== newFilesString) {
                newFilesHiddenField.value = newFilesString;
                // console.log("Updated hfComicNewFiles:", newFilesString);
            }

            // Trigger client validation cho trường ảnh truyện
            validateEditComicImageRequired(null, { IsValid: true }); // Gọi hàm validator với args giả để kiểm tra lại
        }

        function addPathToDeleteList(originalPath) {
            if (!imagesToDeleteHiddenField || !originalPath) return;
            let paths = imagesToDeleteHiddenField.value ? imagesToDeleteHiddenField.value.split(',').map(p => p.trim()).filter(p => p) : [];
            if (!paths.includes(originalPath)) {
                paths.push(originalPath);
                imagesToDeleteHiddenField.value = paths.join(',');
                // console.log(`Added to delete list: ${originalPath}. Current list: ${imagesToDeleteHiddenField.value}`);
                updateHiddenFieldsAndValidate(); // Cập nhật lại các field khác nếu cần
            }
        }

        function removePathFromDeleteList(originalPath) {
            if (!imagesToDeleteHiddenField || !originalPath || !imagesToDeleteHiddenField.value) return;
            let paths = imagesToDeleteHiddenField.value.split(',').map(p => p.trim()).filter(p => p);
            const initialLength = paths.length;
            paths = paths.filter(p => p !== originalPath);
            // Chỉ cập nhật nếu thực sự có thay đổi
            if (paths.length < initialLength) {
                imagesToDeleteHiddenField.value = paths.join(',');
                // console.log(`Removed from delete list: ${originalPath}. Current list: ${imagesToDeleteHiddenField.value}`);
                updateHiddenFieldsAndValidate(); // Cập nhật lại các field khác nếu cần
            }
        }

        function resetHiddenFields() {
            if (imageOrderHiddenField) imageOrderHiddenField.value = '';
            if (imagesToDeleteHiddenField) imagesToDeleteHiddenField.value = '';
            if (imagesToReplaceHiddenField) imagesToReplaceHiddenField.value = '[]'; // Mảng JSON rỗng
            if (newFilesHiddenField) newFilesHiddenField.value = '';
        }

        function resetReplacementState() {
            replaceTargetInfo = { itemId: null, element: null };
            if (replaceFileInput) replaceFileInput.value = null; // Reset input file
        }

        // --- Client Validation ---
        function validateEditComicImageRequired(source, args) {
            const isPanelVisible = comicUploadPanel && comicUploadPanel.offsetParent !== null;
            const validator = document.getElementById('<%= cvAnhTruyenRequired.ClientID %>');
            args.IsValid = true; // Mặc định là hợp lệ

            // Chỉ validate nếu panel truyện tranh hiển thị và validator được bật
            if (isPanelVisible && validator && validator.enabled) {
                // Đếm số lượng ảnh cuối cùng sẽ còn lại sau khi lưu
                // Bao gồm: ảnh gốc không bị xóa, ảnh mới, ảnh thay thế
                const finalImageCount = currentComicImagesState.filter(item => {
                    // Nếu là ảnh gốc, nó không được nằm trong danh sách xóa
                    if (item.isExisting && item.originalPath) {
                        return !imagesToDeleteHiddenField.value.split(',').includes(item.originalPath);
                    }
                    // Nếu là ảnh mới hoặc ảnh thay thế (có tempFileName), thì nó luôn được tính
                    return !!item.tempFileName;
                }).length;

                args.IsValid = finalImageCount > 0; // Phải có ít nhất 1 ảnh

                // Cập nhật thông báo lỗi nếu không hợp lệ
                if (!args.IsValid && source) {
                    source.errormessage = "Phải còn lại ít nhất một ảnh trong chương truyện tranh.";
                }
            }
            // console.log(`validateEditComicImageRequired - IsValid: ${args.IsValid}`);
        }

        // Client validation cho nội dung truyện chữ (EDIT MODE)
        function validateNovelContent_Client_Edit(source, args) {
            const fileUpload = document.getElementById('<%= fuFileTieuThuyet.ClientID %>');
            const textBox = document.getElementById('<%= txtNoiDungChu.ClientID %>');
            const originalText = document.getElementById('<%= hfOriginalNovelText.ClientID %>').value;
            const currentDuongDan = document.getElementById('<%= hfCurrentDuongDan.ClientID %>').value; // Đường dẫn file cũ (nếu có)

            const textContent = textBox ? textBox.value.trim() : '';
            const hasNewFile = fileUpload && fileUpload.files && fileUpload.files.length > 0;
            const hasTextChanged = textBox && textContent !== originalText.trim();
            const hadExistingContent = !stringIsNullOrWhiteSpace(originalText) || !stringIsNullOrEmpty(currentDuongDan); // Có nội dung gốc hoặc file gốc

            // Điều kiện hợp lệ:
            // 1. Có tải file mới LÊN.
            // 2. Hoặc, có nội dung trong textbox.
            // 3. Hoặc, KHÔNG tải file mới VÀ KHÔNG thay đổi text VÀ trước đó ĐÃ CÓ nội dung/file cũ.
            //    (Trường hợp này nghĩa là người dùng không làm gì cả -> hợp lệ)
            args.IsValid = hasNewFile || (textContent.length > 0) || (!hasNewFile && !hasTextChanged && hadExistingContent);

            if (!args.IsValid) {
                source.errormessage = "Không thể xóa hết nội dung. Vui lòng nhập nội dung chữ hoặc tải lên file mới.";
            }
            // console.log(`validateNovelContent_Client_Edit - IsValid: ${args.IsValid}`);
        }

        // Helper function
        function stringIsNullOrWhiteSpace(str) {
            return str === null || typeof str !== 'string' || str.match(/^ *$/) !== null;
        }
        function stringIsNullOrEmpty(str) {
            return str === null || typeof str !== 'string' || str.length === 0;
        }

        // --- Form Submission ---
        function prepareSubmitData_Edit() {
            console.log('Chuẩn bị gửi dữ liệu (Edit)...');
            // 1. Cập nhật lần cuối các hidden fields từ state
            updateHiddenFieldsAndValidate();

            // 2. Chạy client validation của ASP.NET
            if (typeof Page_ClientValidate === 'function') {
                if (!Page_ClientValidate('ChapterValidation')) {
                    console.log('Client validation FAILED.');
                    // Hiển thị validation summary nếu có lỗi
                    const vs = document.getElementById('<%= vsChapterForm.ClientID %>');
                    if (vs) vs.style.display = 'block';
                    // Reset trạng thái các nút submit nếu cần
                    const btnSave = document.getElementById('<%= btnSaveNoiDung.ClientID %>');
                    const btnCancel = document.getElementById('<%= btnCancel.ClientID %>');
                    const btnSaveName = document.getElementById('<%= btnSaveTenChuong.ClientID %>'); // Nút lưu tên trên cùng
                    const btnSaveName2 = document.getElementById('<%= Button1.ClientID %>'); // Nút lưu tên dưới cùng
                    if (btnSave) {
                        btnSave.disabled = false;
                        btnSave.classList.remove('loading-spinner');
                        btnSave.value = 'Lưu Thay Đổi Nội Dung';
                    }
                    if (btnCancel) { btnCancel.disabled = false; }
                    if (btnSaveName) { btnSaveName.disabled = false; }
                    if (btnSaveName2) { btnSaveName2.disabled = false; }
                    return false; // Ngăn chặn submit
                } else {
                    console.log('Client validation PASSED.');
                    // Ẩn validation summary nếu không có lỗi
                    const vs = document.getElementById('<%= vsChapterForm.ClientID %>');
                    if (vs) vs.style.display = 'none';
                }
            } else {
                console.warn("Page_ClientValidate function not found. Skipping ASP.NET client validation.");
            }

            // 3. (Quan trọng) Vô hiệu hóa các nút và hiển thị spinner ĐỂ TRÁNH SUBMIT NHIỀU LẦN
            // Dùng setTimeout 0 để đảm bảo nó chạy sau khi luồng hiện tại hoàn tất (bao gồm cả return false ở trên nếu validation fail)
            const btnSave = document.getElementById('<%= btnSaveNoiDung.ClientID %>');
            const btnCancel = document.getElementById('<%= btnCancel.ClientID %>');
            const btnSaveName = document.getElementById('<%= btnSaveTenChuong.ClientID %>');
            const btnSaveName2 = document.getElementById('<%= Button1.ClientID %>');
            setTimeout(() => {
                if (btnSave) {
                    btnSave.disabled = true;
                    btnSave.classList.add('loading-spinner');
                    btnSave.value = 'Đang lưu...'; // Đổi text nút
                }
                if (btnCancel) { btnCancel.disabled = true; }
                if (btnSaveName) { btnSaveName.disabled = true; }
                if (btnSaveName2) { btnSaveName2.disabled = true; }
            }, 0);

            // Log giá trị cuối cùng của hidden fields trước khi submit
            console.log("Final Hidden Fields before submit:",
                `\n Order: ${imageOrderHiddenField ? imageOrderHiddenField.value : 'N/A'}`,
                `\n Delete: ${imagesToDeleteHiddenField ? imagesToDeleteHiddenField.value : 'N/A'}`,
                `\n Replace: ${imagesToReplaceHiddenField ? imagesToReplaceHiddenField.value : 'N/A'}`,
                `\n New: ${newFilesHiddenField ? newFilesHiddenField.value : 'N/A'}`
            );

            return true; // Cho phép form submit
        }

        // Helper Format File Size
        function formatFileSize(bytes) {
            if (bytes < 0) return 'N/A';
            if (bytes === 0) return '0 Bytes';
            const k = 1024;
            const sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB'];
            if (bytes < 1) return '0 Bytes'; // Xử lý trường hợp rất nhỏ
            try {
                // Đảm bảo index không vượt quá kích thước mảng sizes
                const i = Math.max(0, Math.min(Math.floor(Math.log(bytes) / Math.log(k)), sizes.length - 1));
                // Làm tròn đến 1 chữ số thập phân
                return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i];
            } catch (e) {
                // console.error("Error formatting file size:", e);
                return 'N/A'; // Trả về N/A nếu có lỗi (ví dụ: log(0))
            }
        }

    </script>
</asp:Content>
