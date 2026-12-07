(() => {
    const options = document.getElementById('rblPaymentMethod');
    if (!options) return;
    const update = () => {
        const selected = options.querySelector('input:checked');
        document.querySelectorAll('[data-payment]').forEach(panel => {
            panel.hidden = !selected || panel.dataset.payment !== selected.value;
        });
    };
    options.addEventListener('change', update);
    update();
    const wallet = document.getElementById('demoWallet');
    const qr = document.getElementById('walletQr');
    wallet.addEventListener('change', () => {
        qr.src = qr.dataset.qrRoot + 'placeholder-qr-' + wallet.value + '.png';
        qr.alt = 'Mã QR ví ' + wallet.options[wallet.selectedIndex].text;
    });
})();
