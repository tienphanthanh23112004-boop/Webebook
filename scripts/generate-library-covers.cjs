// Original vector covers for the locally authored sample collection. No external assets.
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'data/library-samples.json'), 'utf8'));
const output = path.join(root, 'Webebook/Webebook/Images/Library');
fs.mkdirSync(output, { recursive: true });
const escape = text => String(text).replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[ch]));
function artwork(type, accent) {
    const ink = escape(accent);
    const shapes = {
        mountain: `<circle cx="410" cy="396" r="57" fill="${ink}"/><path d="M40 655 238 384 448 655Z" fill="${ink}" opacity=".58"/><path d="m196 655 196-211 208 211" fill="${ink}" opacity=".26"/><path d="m198 439 40-55 45 58-45-16Z" fill="#fff" opacity=".6"/>`,
        sea: `<circle cx="430" cy="400" r="65" fill="${ink}"/><path d="M0 570q80-45 160 0t160 0 160 0 160 0v150H0Z" fill="${ink}" opacity=".25"/><path d="M0 630q80-40 160 0t160 0 160 0 160 0" fill="none" stroke="${ink}" stroke-width="3"/><path d="m240 574 40-178h48l40 178Z" fill="${ink}"/><path d="M270 386h66v-30h-66Zm-17 8 50-36 50 36" fill="${ink}"/><path d="m322 405 185 62-179-4" fill="${ink}" opacity=".14"/>`,
        moon: `<circle cx="320" cy="500" r="155" fill="none" stroke="${ink}" stroke-width="2" opacity=".45"/><circle cx="320" cy="500" r="122" fill="none" stroke="${ink}" stroke-width="1" opacity=".3"/><path d="M340 375a124 124 0 1 0 85 180 105 105 0 0 1-85-180" fill="${ink}" opacity=".7"/><path d="M320 377v18m123 105h-18M320 623v-18m-123-105h18" stroke="${ink}" stroke-width="5"/><path d="M320 500v-80m0 80 67 39" stroke="${ink}" stroke-width="6" stroke-linecap="round"/>`,
        space: `<ellipse cx="320" cy="500" rx="240" ry="70" transform="rotate(-25 320 500)" fill="none" stroke="${ink}" stroke-width="3" opacity=".6"/><circle cx="320" cy="500" r="110" fill="${ink}" opacity=".8"/><path d="M220 500q100-70 200 0" fill="none" stroke="#fff" stroke-width="2" opacity=".3"/><g fill="${ink}"><circle cx="127" cy="377" r="4"/><circle cx="490" cy="370" r="6"/><circle cx="460" cy="641" r="4"/><circle cx="148" cy="600" r="5"/><path d="m465 430 5 12 13 5-13 5-5 13-5-13-13-5 13-5Z"/></g>`,
        city: `<circle cx="426" cy="408" r="76" fill="${ink}" opacity=".8"/><g fill="${ink}"><path d="M65 657V480h80v177Zm110 0V423h90v234Zm120 0V510h70v147Zm100 0V457h90v200Zm120 0V535h70v122Z" opacity=".5"/><path d="M40 670h560v4H40Z"/></g><g stroke="#fff" opacity=".4" stroke-width="7"><path d="M193 455h53m-53 26h53m-53 26h53m167-10h50m-50 26h50m-50 26h50"/></g>`,
        leaves: `<path d="M320 674V408m0 170q-150-5-160-124 142 0 160 124Zm0-65q138-5 145-115-130 0-145 115Zm0 135q140 5 157-98-140-13-157 98Z" fill="${ink}" opacity=".7"/><path d="M320 675V421m0 159-120-95m120 26 108-88m-108 224 120-69" fill="none" stroke="#fff" stroke-width="2" opacity=".4"/><circle cx="191" cy="389" r="9" fill="${ink}" opacity=".5"/>`,
        rain: `<path d="M170 442a70 70 0 0 1 120-52 92 92 0 0 1 171 38 49 49 0 0 1-6 98H180a43 43 0 0 1-10-84" fill="${ink}" opacity=".7"/><g stroke="${ink}" stroke-width="6" stroke-linecap="round"><path d="m201 571-19 42m91-42-19 42m91-42-19 42m91-42-19 42m-126 23-13 29m102-29-13 29"/></g>`,
        window: `<path d="M185 665V459a135 135 0 0 1 270 0v206Z" fill="${ink}" opacity=".3"/><path d="M185 665V459a135 135 0 0 1 270 0v206ZM320 325v340M185 481h270" fill="none" stroke="${ink}" stroke-width="5"/><circle cx="380" cy="424" r="34" fill="${ink}"/><path d="M200 650q70-145 124-26 72-167 119 26" fill="${ink}" opacity=".7"/>`,
        fox: `<path d="m177 407 143 76 143-76-30 196-113 75-113-75Z" fill="${ink}"/><path d="m177 407 60 37-69-101Zm286 0-60 37 69-101Z" fill="${ink}"/><path d="m207 520 113 111 113-111-19 85-94 73-94-73Z" fill="#fff" opacity=".75"/><path d="m302 617 18 14 18-14Z" fill="#473a34"/><g fill="#473a34"><circle cx="259" cy="526" r="7"/><circle cx="381" cy="526" r="7"/></g>`
    };
    return shapes[type] || shapes.window;
}
for (const book of manifest.books) {
    const target = path.join(output, book.slug + '.svg');
    const lines = book.coverLines.map((line, index) => `<text x="54" y="${171 + index * 63}" font-size="${line.length > 16 ? 39 : 45}" font-weight="600">${escape(line)}</text>`).join('');
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="640" height="900" viewBox="0 0 640 900" role="img" aria-labelledby="title desc">
<title id="title">${escape(book.title)}</title><desc id="desc">Bìa truyện mẫu do Webebook tự thiết kế.</desc>
<rect width="640" height="900" rx="8" fill="${escape(book.color)}"/>
<rect x="14" width="4" height="900" fill="#fff" opacity=".12"/>
<rect x="35" y="35" width="570" height="830" rx="2" fill="none" stroke="${escape(book.accent)}" opacity=".35"/>
<g fill="${escape(book.accent)}" font-family="Arial, sans-serif"><text x="54" y="83" font-size="15" letter-spacing="4">WEBEBOOK ORIGINALS</text></g>
<g fill="#fff7e8" font-family="Georgia, 'Times New Roman', serif">${lines}</g>
${artwork(book.art, book.accent)}
<path d="M54 748h532" stroke="${escape(book.accent)}" opacity=".45"/>
<g font-family="Arial, sans-serif" fill="${escape(book.accent)}"><text x="54" y="788" font-size="20">${escape(book.genre)}</text><text x="54" y="826" font-size="13" letter-spacing="1.2">BỘ SƯU TẬP MẪU · WEBEBOOK STUDIO</text></g></svg>`;
    fs.writeFileSync(target, svg, 'utf8');
}
console.log(`Generated ${manifest.books.length} original SVG covers in Images/Library.`);
