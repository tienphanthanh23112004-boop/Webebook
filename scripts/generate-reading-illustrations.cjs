// Reuse this project's original vector artwork as illustrated reading pages.
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const { execFileSync } = require('child_process');
const root = path.resolve(__dirname, '..');
const books = JSON.parse(fs.readFileSync(path.join(root, 'data/library-samples.json'), 'utf8')).books;
const slugs = ['ben-kia-deo-gio', 'ngon-hai-dang-cuoi-vinh', 'chu-cao-va-chiec-chuong-gio'];
const escape = value => String(value).normalize('NFC').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const output = path.join(root, 'output/reading-illustrations');
fs.mkdirSync(output, { recursive: true });
for (const slug of slugs) {
    const book = books.find(b => b.slug === slug);
    const cover = fs.readFileSync(path.join(root, 'Webebook/Webebook/Images/Library', slug + '.svg'), 'utf8');
    const start = cover.indexOf('</g>', cover.indexOf('font-family="Georgia')) + 4;
    const end = cover.indexOf('<path d="M54 748');
    if (start < 4 || end < start) throw new Error('Cover artwork missing: ' + slug);
    const art = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 310 640 400">${cover.slice(start, end)}</svg>`;
    book.chapters.forEach((chapter, index) => {
        const html = `<!doctype html><html lang="vi"><meta charset="utf-8"><style>
        *{box-sizing:border-box}body{margin:0;width:900px;height:1200px;background:#faf6eb;color:#243b3d;font-family:Arial,sans-serif;padding:50px 64px}
        header{font:15px Arial;letter-spacing:3px;color:#657976}h1{font-size:32px;margin:18px 0 6px}h2{font-size:24px;font-weight:normal;margin:0 0 22px}
        .art{height:450px;border-radius:20px;background:${book.color};overflow:hidden;margin-bottom:28px}.art svg{width:100%;height:100%}
        p{font-size:23px;line-height:1.65;margin:0 0 18px}footer{font:14px Arial;color:#657976;position:absolute;bottom:34px}
        </style><header>WEBEBOOK · TRANG MINH HỌA ${index + 1}/2</header><h1>${escape(book.title)}</h1><h2>${escape(chapter.title)}</h2>
        <div class="art">${art}</div>${chapter.text.split(/\n\s*\n/).map(p => `<p>${escape(p)}</p>`).join('')}
        <footer>Webebook Studio · Nội dung và hình vẽ từ bộ sưu tập mẫu</footer></html>`;
        const htmlPath = path.join(output, `${slug}-${index + 1}.html`);
        fs.writeFileSync(htmlPath, html, 'utf8');
        execFileSync(process.execPath, [path.join(__dirname, 'preview-ui.cjs'), pathToFileURL(htmlPath).href,
            path.join(output, `${slug}-${index + 1}.png`), '900', '1200'], { stdio: 'inherit', windowsHide: true });
    });
}
