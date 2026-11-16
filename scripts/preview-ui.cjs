// Local visual QA with an exact CSS viewport (headless window sizes can be clamped).
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn } = require('child_process');
const [url, output, widthText = '1440', heightText = '1000'] = process.argv.slice(2);
if (!url || !output) throw new Error('Usage: node scripts/preview-ui.cjs URL output.png [width] [height]');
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
        await command('Page.navigate', { url }, sessionId);
        for (let i = 0; i < 100; i++) {
            const ready = await command('Runtime.evaluate', { expression: "document.readyState === 'complete'" }, sessionId);
            if (ready.result.value) break;
            await pause(100);
        }
        await command('Runtime.evaluate', { expression: 'document.fonts.ready', awaitPromise: true }, sessionId);
        await pause(700);
        const check = await command('Runtime.evaluate', { expression: `(() => {
            const input = document.querySelector('.auth-password input');
            const toggle = document.getElementById('togglePassword');
            let toggleWorks = null;
            if(input && toggle) { toggle.click(); toggleWorks = input.type === 'text' && toggle.getAttribute('aria-pressed') === 'true'; toggle.click(); toggleWorks = toggleWorks && input.type === 'password'; }
            return { viewport: innerWidth, documentWidth: document.documentElement.scrollWidth, overflow: document.documentElement.scrollWidth > innerWidth, passwordToggleWorks: toggleWorks };
        })()`, returnByValue: true }, sessionId);
        console.log(JSON.stringify(check.result.value));
        const screenshot = await command('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false }, sessionId);
        fs.writeFileSync(path.resolve(output), Buffer.from(screenshot.data, 'base64'));
        console.log('Saved ' + path.resolve(output));
        await command('Browser.close');
    } finally {
        if(socket) socket.close();
        // Only this newly created, task-owned browser process is eligible for teardown.
        if(browser.exitCode === null) browser.kill();
    }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
