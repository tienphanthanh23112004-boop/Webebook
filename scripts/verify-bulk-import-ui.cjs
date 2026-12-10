// Run against the isolated fixture site created by reading-security.ps1 -Visual.
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn } = require('child_process');
const [url, output, widthText = '1440', heightText = '1000'] = process.argv.slice(2);
if (!url || !output) throw new Error('Usage: node scripts/verify-bulk-import-ui.cjs FIXTURE_URL OUTPUT_DIRECTORY');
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
        await navigate('/WebForm/Admin/NhapTruyen.aspx?sachId=201');
        async function until(expression) {
            for (let i=0;i<160;i++) { if(await evaluate(expression))return; await pause(250); }
            throw new Error('UI timed out: '+expression+' / '+await evaluate('document.body.innerText.slice(-1000)'));
        }
        await until("document.getElementById('importBook').textContent.includes('Bản thảo')");
        const {root: dom}=await command('DOM.getDocument',{},sessionId);
        const {nodeId}=await command('DOM.querySelector',{nodeId:dom.nodeId,selector:'#importFile'},sessionId);
        await command('DOM.setFileInputFiles',{nodeId,files:[path.resolve(output,'..','plain.txt')]},sessionId);
        await evaluate("document.getElementById('analyzeImport').click()");
        await until("document.querySelectorAll('#chapterRows tr').length===1 && !document.getElementById('publishImport').disabled");
        await evaluate(`(() => {const row=document.querySelector('#chapterRows tr');const number=row.querySelector('input[type=number]');number.value=250;number.dispatchEvent(new Event('input'));const title=row.querySelector('input[type=text]');title.value='Chương 250 - Bản thảo đã kiểm tra';title.dispatchEvent(new Event('input'));document.getElementById('saveImportDraft').click();})()`);
        await until("document.getElementById('importMessage').textContent.includes('Đã lưu danh sách') && !document.getElementById('saveImportDraft').disabled");
        const savedUrl=await evaluate('location.pathname+location.search');
        await navigate(savedUrl);
        await until("document.querySelector('#chapterRows input[type=number]')?.value==='250'");
        fs.mkdirSync(output,{recursive:true});
        for(const size of [1440,1024,768,390]) {
            await command('Emulation.setDeviceMetricsOverride',{width:size,height:1000,deviceScaleFactor:1,mobile:size<768},sessionId);await pause(350);
            const state=await evaluate(`(() => {const main=document.getElementById('bulkImport');const table=document.querySelector('.import-table-wrap');return {width:innerWidth,documentWidth:document.documentElement.scrollWidth,mainWidth:main.getBoundingClientRect().width,tableWidth:table.getBoundingClientRect().width,hasOcr:/\bOCR\b/.test(main.innerText)};})()`);
            if(state.documentWidth>size+1 || state.hasOcr)throw new Error('Responsive import check failed: '+JSON.stringify(state));
            console.log(JSON.stringify(state));const shot=await command('Page.captureScreenshot',{format:'png',captureBeyondViewport:true},sessionId);fs.writeFileSync(path.join(output,'bulk-import-'+size+'.png'),Buffer.from(shot.data,'base64'));
        }
        await evaluate("document.querySelector('#chapterRows button').click()");
        await until("document.getElementById('chapterPreview').open");
        if(!(await evaluate("document.getElementById('previewText').textContent.includes('Một đoạn dài')")))throw new Error('Chapter preview lost author text');
        await evaluate("document.getElementById('closePreview').click();window.confirm=()=>true;document.getElementById('publishImport').click()");
        await until("document.getElementById('jobState').textContent==='Đã hoàn tất'");
        console.log('PASS: upload, review edit, draft recovery, chapter preview, confirmation and publish in browser');
        await command('Browser.close');
    } finally {
        if(socket) socket.close();
        if(browser.exitCode===null)browser.kill();
    }
})().catch(error=>{console.error(error.message);process.exitCode=1;});
