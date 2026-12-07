(() => {
    const widget = document.createElement('aside');
    widget.className = 'support-chat';
    if (document.getElementById('readerContentContainer')) widget.classList.add('support-chat-reader');
    widget.setAttribute('aria-label', 'Hỗ trợ khách hàng Webebook');
    widget.innerHTML = `<section id="supportWindow" class="support-window" aria-labelledby="supportTitle" hidden>
        <header class="support-heading"><div><h2 id="supportTitle">Webebook hỗ trợ</h2><p>Hỗ trợ thanh toán và đọc sách</p></div><button type="button" class="support-close" aria-label="Đóng khung chat">×</button></header>
        <div class="support-messages" role="log" aria-live="polite" aria-relevant="additions" aria-label="Tin nhắn hỗ trợ"></div>
        <div class="support-topics"><button type="button">Thanh toán</button><button type="button">Đọc sách</button><button type="button">Đơn hàng</button></div>
        <div class="support-compose"><input type="text" maxlength="500" aria-label="Tin nhắn của bạn" placeholder="Nhập tin nhắn…" autocomplete="off" /><button type="button" class="support-send">Gửi</button></div>
        </section><button type="button" class="support-launcher" aria-controls="supportWindow" aria-expanded="false"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><path d="M21 11.5a9 9 0 0 1-9 9H4l-3 2v-11a10 10 0 0 1 20 0Z"/><path d="M6 10h10M6 14h6"/></svg><span>Chat hỗ trợ</span></button>`;
    document.body.appendChild(widget);
    const panel = widget.querySelector('.support-window');
    const launcher = widget.querySelector('.support-launcher');
    launcher.setAttribute('aria-label', 'Mở chat hỗ trợ');
    launcher.setAttribute('title', 'Chat hỗ trợ');
    const input = widget.querySelector('input');
    const log = widget.querySelector('.support-messages');
    function message(text, user) {
        const bubble = document.createElement('p');
        bubble.className = 'support-message' + (user ? ' user' : '');
        bubble.textContent = text;
        log.appendChild(bubble);
        // Bound the local conversation without storing personal messages.
        while (log.children.length > 40) log.firstElementChild.remove();
        log.scrollTop = log.scrollHeight;
    }
    function toggle(open) {
        panel.hidden = !open;
        launcher.setAttribute('aria-expanded', String(open));
        (open ? input : launcher).focus();
        log.scrollTop = log.scrollHeight;
    }
    function send(text) {
        text = text.trim().slice(0, 500);
        if (!text) return;
        message(text, true);
        input.value = '';
        const key = text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').toLowerCase();
        let reply = 'Bạn cần hỗ trợ về vấn đề nào? Hãy chọn Thanh toán, Đọc sách hoặc Đơn hàng để xem hướng dẫn.';
        if (/thanh toan|qr|chuyen khoan|vi dien tu|the ngan hang/.test(key)) reply = 'Tại trang thanh toán, chọn phương thức chuyển khoản, thẻ hoặc ví điện tử, kiểm tra thông tin đơn hàng rồi bấm “Thanh toán & nhận sách”. Bạn có thể nhập mã ưu đãi trước khi xác nhận.';
        else if (/doc|tu sach|mua sach/.test(key)) reply = 'Sau khi thanh toán thành công, mở “Tủ sách của tôi”, chọn sách và chương để bắt đầu đọc. Bạn cũng có thể dùng “Tiếp tục đọc” để quay lại sách đang đọc.';
        else if (/don hang|lich su|giao dich/.test(key)) reply = 'Mở mục “Đơn hàng” trên thanh menu để xem lịch sử mua và chi tiết giao dịch của bạn.';
        else if (/chao|hello|hi\b/.test(key)) reply = 'Chào bạn! Webebook có thể giúp bạn tìm hiểu về thanh toán, đọc sách và đơn hàng. Bạn cần hỗ trợ nội dung nào?';
        message(reply, false);
        input.focus();
    }
    message('Chào mừng bạn đến với Webebook! Bạn cần hỗ trợ thanh toán, đọc sách hay kiểm tra đơn hàng?', false);
    launcher.addEventListener('click', () => toggle(panel.hidden));
    widget.querySelector('.support-close').addEventListener('click', () => toggle(false));
    widget.querySelector('.support-send').addEventListener('click', () => send(input.value));
    widget.querySelectorAll('.support-topics button').forEach(button => button.addEventListener('click', () => send(button.textContent)));
    input.addEventListener('keydown', event => { if (event.key === 'Enter' && !event.isComposing) { event.preventDefault(); send(input.value); } });
    widget.addEventListener('keydown', event => { if (event.key === 'Escape') { event.stopPropagation(); toggle(false); } });
})();
