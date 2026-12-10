// Two small author-owned fixtures for the bulk import screen.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { pathToFileURL } = require('url');
const root = path.resolve(__dirname, '..');
const output = path.join(root, 'output/import-samples');
const scratch = path.join(root, 'tmp/import-samples');
fs.mkdirSync(output, { recursive: true });
fs.mkdirSync(scratch, { recursive: true });
const pages = [
    { folder: '001 - Con duong nho', cover: 'ben-kia-deo-gio', title: 'Chương 1 — Con đường nhỏ', text: 'Sáng sớm, An mang chiếc ba lô đi theo con đường qua núi. Cậu muốn tìm ngọn hải đăng mà ông thường kể.', speech: 'Qua con đèo này, mình sẽ nhìn thấy biển!', color: '#254e55' },
    { folder: '002 - Anh den ben bien', cover: 'ngon-hai-dang-cuoi-vinh', title: 'Chương 2 — Ánh đèn bên biển', text: 'Chiều xuống, An đến bờ biển. Ánh sáng trên ngọn hải đăng vừa bật lên. Cậu ngồi lại, viết một tấm thiệp gửi về nhà.', speech: 'Ông ơi, cháu đã đến nơi rồi!', color: '#274e64' }
];
for (let index = 0; index < pages.length; index++) {
    const page = pages[index];
    const svg = fs.readFileSync(path.join(root, 'Webebook/Webebook/Images/Library', page.cover + '.svg'), 'utf8');
    const start = svg.indexOf('</g>', svg.indexOf('font-family="Georgia')) + 4;
    const end = svg.indexOf('<path d="M54 748');
    if (start < 4 || end < start) throw new Error('Cannot locate original artwork.');
    const html = `<!doctype html><html lang="vi"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><style>
    *{box-sizing:border-box}body{width:640px;height:800px;margin:0;padding:34px;background:#faf6eb;color:#183746;font:21px/1.7 Arial,sans-serif}
    header{font-size:13px;letter-spacing:2px;color:#62757c}h1{font-size:27px;line-height:1.4;margin:14px 0 22px}.panel{height:350px;background:${page.color};border-radius:12px;overflow:hidden}.panel svg{width:100%;height:100%}.speech{border:2px solid #b9c9c8;border-radius:16px;background:white;padding:14px 20px;margin:22px 0 14px;font-weight:bold}p{margin:10px 0}footer{position:absolute;bottom:28px;font-size:13px;color:#62757c}
    </style><header>WEBEBOOK · DỮ LIỆU KIỂM THỬ</header><h1>${page.title}</h1><div class="panel"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 310 640 400">${svg.slice(start, end)}</svg></div><div class="speech">${page.speech}</div><p>${page.text}</p><footer>Chuyến đi nhỏ · Trang ${index + 1}/2 · Nội dung tự soạn</footer></html>`;
    const htmlPath = path.join(scratch, `page-${index + 1}.html`);
    fs.writeFileSync(htmlPath, html, 'utf8');
    const destination = path.join(scratch, 'comic', page.folder);
    fs.mkdirSync(destination, { recursive: true });
    execFileSync(process.execPath, [path.join(__dirname, 'preview-ui.cjs'), pathToFileURL(htmlPath).href, path.join(destination, '001.png'), '640', '800'], { stdio: 'inherit', windowsHide: true });
}
const novel = path.join(scratch, 'novel');
fs.mkdirSync(novel, { recursive: true });
fs.writeFileSync(path.join(novel, '001 - Buu thiep dau tien.txt'), 'Chương 1 - Bưu thiếp đầu tiên\n\nBuổi sáng, Mai tìm thấy một tấm bưu thiếp trong ngăn bàn cũ. Trên mặt trước là hình một ngọn hải đăng. Mặt sau chỉ có một dòng chữ: Khi nào rảnh, hãy đi ngắm biển.\n\nMai đặt tấm thiếp vào cuốn sổ nhỏ. Cô đã dành nhiều ngày cho những công việc chưa xong và gần như quên mất lần cuối mình đi xa. Cuối tuần này, cô quyết định lên chuyến xe sớm nhất.\n\nTrước khi rời nhà, Mai tưới chậu cây bên cửa sổ. Chiếc lá mới vừa mở, xanh và nhỏ như một lời chào.', 'utf8');
fs.writeFileSync(path.join(novel, '002 - Chuyen xe som.txt'), 'Chương 2 - Chuyến xe sớm\n\nChuyến xe đến biển chạy qua những cánh đồng còn phủ sương. Mai ngồi cạnh cửa sổ, mở cuốn sổ và viết điều đầu tiên cô muốn làm: đi bộ chậm một đoạn đường.\n\nKhi đến nơi, cô tìm thấy một cửa hàng bán bưu thiếp ngay gần bến xe. Mai chọn tấm có hình ngọn hải đăng giống tấm thiếp cũ. Cô viết thêm một dòng: Mình đã đến đây, và mọi việc có thể chờ thêm một buổi sáng.\n\nCô gửi tấm thiếp về chính địa chỉ nhà mình. Rồi Mai bước ra bờ biển, nơi tiếng sóng đang nối tiếp nhau rất đều.', 'utf8');
console.log('Prepared fixtures in ' + scratch);
