// Run against the isolated fixture site created by reading-security.ps1 -Visual.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn } = require('child_process');
const [url, output, widthText = '1440', heightText = '1000'] = process.argv.slice(2);
if (!url || !output) throw new Error('Usage: node scripts/verify-reader-ui.cjs FIXTURE_URL OUTPUT_DIRECTORY');
const width = Number(widthText), height = Number(heightText);
const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'webebook-ui-'));
const browser = spawn('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', [
    '--headless', '--disable-gpu', '--no-first-run', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'
], { windowsHide: true, stdio: 'ignore' });
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
const pending = new Map();
let socket, counter = 0;
function command(method, params = {}, sessionId) {
    return new Promise((resolve, reject) => {
        const id = ++counter;
        const timeout = setTimeout(() => { pending.delete(id); reject(new Error('CDP timeout: ' + method)); }, 30000);
        pending.set(id, { resolve: value => { clearTimeout(timeout); resolve(value); }, reject });
        socket.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
    });
}
(async () => {
    try {
        const portFile = path.join(profile, 'DevToolsActivePort');
        for (let i = 0; !fs.existsSync(portFile) && i < 100; i++) await pause(100);
        const [port, endpoint] = fs.readFileSync(portFile, 'utf8').trim().split(/\r?\n/);
        socket = new WebSocket('ws://127.0.0.1:' + port + endpoint);
        await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject; });
        socket.onmessage = event => {
            const message = JSON.parse(event.data);
            const request = pending.get(message.id);
            if (!request) return;
            pending.delete(message.id);
            if (message.error) request.reject(new Error(message.error.message)); else request.resolve(message.result);
        };
        const { targetId } = await command('Target.createTarget', { url: 'about:blank' });
        const { sessionId } = await command('Target.attachToTarget', { targetId, flatten: true });
        await command('Page.enable', {}, sessionId);
        await command('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: width < 768 }, sessionId);
        const evaluate = async expression => (await command('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true }, sessionId)).result.value;
        async function navigate(route) {
            await command('Page.navigate', { url: url + route }, sessionId);
            await pause(1200);
            for (let i = 0; i < 60; i++) {
                if (await evaluate("document.readyState === 'complete'")) return;
                await pause(200);
            }
            throw new Error('Page did not load: ' + route);
        }
        await navigate('/WebForm/VangLai/dangnhap.aspx');
        await evaluate(`(() => {
            document.querySelector('input[id$="txtLoginUsername"]').value = 'fixture_admin';
            document.querySelector('input[id$="txtLoginPassword"]').value = 'TestOnly_5w!2026';
            document.querySelector('input[id$="btnLogin"]').click();
        })()`);
        await pause(1500);
        await navigate('/WebForm/Admin/SuaNoiDungChuong.aspx?id=408');
        for (let i = 0; i < 100; i++) {
            const ready = await command('Runtime.evaluate', { expression: "document.readyState === 'complete'" }, sessionId);
            if (ready.result.value) break;
            await pause(100);
        }
        await command('Runtime.evaluate', { expression: 'document.fonts.ready', awaitPromise: true }, sessionId);
        await pause(700);
        fs.mkdirSync(output, { recursive: true });
        for (const size of [1440, 390]) {
            await command('Emulation.setDeviceMetricsOverride', { width: size, height: 1000, deviceScaleFactor: 1, mobile: size < 768 }, sessionId);
            await pause(700);
            const state = await evaluate(`(() => {
                const button = document.querySelector('input[id$="btnSaveNoiDung"]');
                const css = getComputedStyle(button);
                const image = document.querySelector('.edit-image-thumb img');
                return { width: innerWidth, documentWidth: document.documentElement.scrollWidth,
                    background: css.backgroundColor, color: css.color,
                    buttonVisible: button.offsetWidth > 0 && css.color !== css.backgroundColor && css.backgroundColor !== 'rgba(0, 0, 0, 0)',
                    imageLoaded: !!image && image.complete && image.naturalWidth > 0,
                    imageWidth: image && image.getBoundingClientRect().width };
            })()`);
            console.log(JSON.stringify(state));
            if (!state.buttonVisible || !state.imageLoaded || state.documentWidth > size + 1 || state.imageWidth > 400) throw new Error('Comic editor visual check failed');
            const shot = await command('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true }, sessionId);
            fs.writeFileSync(path.join(output, 'comic-editor-' + size + '.png'), Buffer.from(shot.data, 'base64'));
        }
        await navigate('/WebForm/Admin/QuanLyDonHang.aspx');
        const orderCheck = await evaluate(`(() => { const el = document.querySelector('.btn-primary'); const s = getComputedStyle(el); return { background: s.backgroundColor, color: s.color }; })()`);
        if (orderCheck.background === 'rgba(0, 0, 0, 0)' || orderCheck.background === orderCheck.color) throw new Error('Order buttons are unreadable');
        console.log(JSON.stringify({ orderButtons: orderCheck }));
        await command('Network.clearBrowserCookies', {}, sessionId);
        await navigate('/WebForm/VangLai/dangnhap.aspx');
        await evaluate(`(() => {
            document.querySelector('input[id$="txtLoginUsername"]').value = 'fixture_buyer';
            document.querySelector('input[id$="txtLoginPassword"]').value = 'TestOnly_5w!2026';
            document.querySelector('input[id$="btnLogin"]').click();
        })()`);
        await pause(1500);
        await navigate('/WebForm/User/docsach.aspx?IDSach=202&SoChuong=1');
        for (const size of [1440, 390, 320]) {
            await command('Emulation.setDeviceMetricsOverride', { width: size, height: 740, deviceScaleFactor: 1, mobile: size < 768 }, sessionId);
            await pause(400);
            const readerChat = await evaluate(`(() => {
                const nav = document.querySelector('.reader-nav');
                const launcher = document.querySelector('.support-launcher');
                const panel = document.querySelector('.support-window');
                const overlaps = (a, b) => a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top;
                const navBounds = nav.getBoundingClientRect();
                const closedClear = !overlaps(launcher.getBoundingClientRect(), navBounds);
                launcher.click();
                const bounds = panel.getBoundingClientRect();
                const openClear = !overlaps(bounds, navBounds);
                const fits = bounds.left >= 0 && bounds.right <= innerWidth && bounds.top >= 0 && bounds.bottom <= innerHeight;
                return { closedClear, openClear, fits, modalAboveChat: Number(getComputedStyle(document.querySelector('.chapter-popup')).zIndex) > Number(getComputedStyle(document.querySelector('.support-chat')).zIndex) };
            })()`);
            if (Object.values(readerChat).some(value => !value)) throw new Error('Reader chat overlaps controls: ' + JSON.stringify(readerChat));
            const shot = await command('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false }, sessionId);
            fs.writeFileSync(path.join(output, 'reader-chat-' + size + '.png'), Buffer.from(shot.data, 'base64'));
            console.log(JSON.stringify({ readerChat, width: size }));
            await evaluate("document.querySelector('.support-close').click()");
        }
        await command('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1000, deviceScaleFactor: 1, mobile: false }, sessionId);
        for (const route of ['/WebForm/User/danhsachsach_user.aspx', '/WebForm/User/thanhvien.aspx?id=101']) {
            await navigate(route);
            for (const size of [1440, 390]) {
                await command('Emulation.setDeviceMetricsOverride', { width: size, height: 1000, deviceScaleFactor: 1, mobile: size < 768 }, sessionId);
                await pause(300);
                if (await evaluate('document.documentElement.scrollWidth > innerWidth + 1')) throw new Error('Library feature overflows: ' + route);
                const shot = await command('Page.captureScreenshot', {format:'png',captureBeyondViewport:true},sessionId);
                fs.writeFileSync(path.join(output, (route.includes('thanhvien') ? 'member-' : 'catalog-') + size + '.png'),Buffer.from(shot.data,'base64'));
            }
        }
        await command('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1000, deviceScaleFactor: 1, mobile: false }, sessionId);
        await command('Network.clearBrowserCookies', {}, sessionId);
        await navigate('/WebForm/VangLai/dangnhap.aspx');
        await evaluate(`(() => {
            document.querySelector('input[id$="txtLoginUsername"]').value = 'fixture_stranger';
            document.querySelector('input[id$="txtLoginPassword"]').value = 'TestOnly_5w!2026';
            document.querySelector('input[id$="btnLogin"]').click();
        })()`);
        await pause(1500);
        await navigate('/WebForm/User/thanhtoan.aspx?buyNowId=201');
        for (const size of [1440, 390]) {
            await command('Emulation.setDeviceMetricsOverride', { width: size, height: 1000, deviceScaleFactor: 1, mobile: size < 768 }, sessionId);
            await pause(400);
            const payment = await evaluate(`(() => { const el = document.querySelector('input[id$="btnXacNhan"]'); const s = getComputedStyle(el); return { width: innerWidth, documentWidth: document.documentElement.scrollWidth, label: el.value, buttonWidth: el.offsetWidth, background: s.backgroundColor, color: s.color }; })()`);
            console.log(JSON.stringify({ payment }));
            if (payment.documentWidth > size + 1 || payment.label.includes('mô phỏng') || payment.color === payment.background) throw new Error('Payment visual check failed');
            const shot = await command('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true }, sessionId);
            fs.writeFileSync(path.join(output, 'payment-' + size + '.png'), Buffer.from(shot.data, 'base64'));
            const interactions = await evaluate(`(() => {
                const options = document.getElementById('rblPaymentMethod');
                const methods = ['Bank', 'Card', 'EWallet'].map(value => {
                    const input = options.querySelector('input[value="' + value + '"]');
                    input.click();
                    const visible = [...document.querySelectorAll('[data-payment]')].filter(p => !p.hidden);
                    return visible.length === 1 && visible[0].dataset.payment === value;
                });
                const wallet = document.getElementById('demoWallet');
                wallet.value = 'vnpay'; wallet.dispatchEvent(new Event('change'));
                const walletChanged = document.getElementById('walletQr').src.includes('placeholder-qr-vnpay.png');
                options.querySelector('input[value="Bank"]').click();
                document.querySelector('.support-launcher').click();
                document.querySelector('.support-topics button').click();
                const reply = document.querySelector('.support-messages').lastElementChild.textContent;
                const input = document.querySelector('.support-compose input');
                input.value = '<img src=x onerror=alert(1)>';
                input.dispatchEvent(new KeyboardEvent('keydown', {key:'Enter', bubbles:true, cancelable:true}));
                const chatSafe = !document.querySelector('.support-messages img');
                const bounds = document.querySelector('.support-window').getBoundingClientRect();
                return { methods: methods.every(Boolean), walletChanged, chatSafe, reply,
                    chatFits: bounds.left >= 0 && bounds.right <= innerWidth && bounds.top >= 0 && bounds.bottom <= innerHeight };
            })()`);
            if (!interactions.methods || !interactions.walletChanged || !interactions.chatSafe || !interactions.chatFits || !interactions.reply.includes('Thanh toán & nhận sách')) throw new Error('Payment methods or support chat interaction failed: ' + JSON.stringify(interactions));
            console.log(JSON.stringify({ interactions }));
            const chatShot = await command('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false }, sessionId);
            fs.writeFileSync(path.join(output, 'support-chat-' + size + '.png'), Buffer.from(chatShot.data, 'base64'));
            await evaluate("document.querySelector('.support-close').click()");
        }
        await command('Browser.close');
    } finally {
        if(socket) socket.close();
        // Only this newly created, task-owned browser process is eligible for teardown.
        if(browser.exitCode === null) browser.kill();
    }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
