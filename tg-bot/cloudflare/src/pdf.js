// Конспект/ответ в PDF: заголовки, жирный текст, списки, чертежи картинками. Шрифт DejaVu Sans (кириллица, математические символы).
import { PDFDocument, rgb } from "pdf-lib";
import fontkit from "@pdf-lib/fontkit";
import regularData from "../fonts/DejaVuSans.ttf";
import boldData from "../fonts/DejaVuSans-Bold.ttf";

const A4 = [595.28, 841.89];
const M = 50; // поля
const SIZE = 11.5, LEAD = 1.45;

// Разбиваем строку на куски обычного и **жирного** текста.
function runs(line, boldAll = false) {
  const out = [];
  const re = /\*\*(.+?)\*\*|__(.+?)__/g;
  let last = 0, m;
  while ((m = re.exec(line))) {
    if (m.index > last) out.push({ text: line.slice(last, m.index), bold: boldAll });
    out.push({ text: m[1] ?? m[2], bold: true });
    last = re.lastIndex;
  }
  if (last < line.length) out.push({ text: line.slice(last), bold: boldAll });
  return out.map((r) => ({ ...r, text: r.text.replace(/`([^`]+)`/g, "$1").replace(/\|\|(.+?)\|\|/g, "$1").replace(/(^|[^*])\*([^*]+)\*/g, "$1$2") }));
}

export async function makePdf({ title, subtitle = "", text, images = [] }) {
  const doc = await PDFDocument.create();
  doc.registerFontkit(fontkit);
  const reg = await doc.embedFont(new Uint8Array(regularData), { subset: true });
  const bold = await doc.embedFont(new Uint8Array(boldData), { subset: true });
  const supported = new Set(reg.getCharacterSet());
  // символы, которых нет в шрифте (эмодзи и т.п.), убираем, чтобы не было «квадратиков»
  const clean = (s) => [...s].filter((ch) => supported.has(ch.codePointAt(0)) || ch === " ").join("");
  doc.setTitle(title);
  doc.setProducer("qarek_bot");

  let page, y;
  const width = A4[0] - 2 * M;
  const newPage = () => { page = doc.addPage(A4); y = A4[1] - M; };
  const need = (h) => { if (y - h < M + 20) newPage(); };
  newPage();

  // Перенос по словам с учётом жирных кусков.
  function paragraph(rs, { size = SIZE, indent = 0, color = rgb(0.1, 0.1, 0.12), gap = 4 } = {}) {
    const words = [];
    for (const r of rs) for (const w of clean(r.text).split(/(\s+)/)) if (w) words.push({ w, bold: r.bold });
    let line = [], lineW = 0;
    const flush = () => {
      need(size * LEAD);
      let x = M + indent;
      for (const it of line) {
        const f = it.bold ? bold : reg;
        page.drawText(it.w, { x, y: y - size, size, font: f, color });
        x += f.widthOfTextAtSize(it.w, size);
      }
      y -= size * LEAD;
      line = []; lineW = 0;
    };
    for (const it of words) {
      const f = it.bold ? bold : reg;
      let ww = f.widthOfTextAtSize(it.w, size);
      if (/^\s+$/.test(it.w)) { if (line.length) { line.push(it); lineW += ww; } continue; }
      // слишком длинное слово режем
      while (ww > width - indent) {
        let cut = it.w.length - 1;
        while (cut > 1 && f.widthOfTextAtSize(it.w.slice(0, cut), size) > width - indent - lineW) cut--;
        line.push({ w: it.w.slice(0, cut), bold: it.bold }); flush();
        it.w = it.w.slice(cut); ww = f.widthOfTextAtSize(it.w, size);
      }
      if (lineW + ww > width - indent && line.length) {
        while (line.length && /^\s+$/.test(line[line.length - 1].w)) line.pop();
        flush();
      }
      line.push(it); lineW += ww;
    }
    if (line.length) flush();
    y -= gap;
  }

  async function image(png) {
    const img = await doc.embedPng(png);
    const k = Math.min(width / img.width, 420 / img.height, 1);
    const w = img.width * k, h = img.height * k;
    need(h + 10);
    page.drawImage(img, { x: M + (width - w) / 2, y: y - h, width: w, height: h });
    y -= h + 12;
  }

  // шапка
  paragraph([{ text: title, bold: true }], { size: 18, gap: 2 });
  if (subtitle) paragraph([{ text: subtitle, bold: false }], { size: 9.5, color: rgb(0.45, 0.47, 0.5), gap: 6 });
  page.drawLine({ start: { x: M, y }, end: { x: A4[0] - M, y }, thickness: 0.8, color: rgb(0.8, 0.82, 0.86) });
  y -= 12;

  let imgIdx = 0;
  const body = String(text).replace(/```(?:svg|plot)[\s\S]*?```/gi, "").replace(/```[a-z]*\n?/gi, "");
  for (const raw of body.split("\n")) {
    const line = raw.replace(/\s+$/, "");
    if (/📐/.test(line) && imgIdx < images.length) { await image(images[imgIdx++]); continue; }
    if (!line.trim()) { y -= SIZE * 0.5; continue; }
    if (/^\s*-{3,}\s*$/.test(line)) continue;
    const h = line.match(/^\s*#{1,6}\s+(.*)$/);
    if (h) { y -= 4; paragraph(runs(h[1], true), { size: 13.5, gap: 3 }); continue; }
    const b = line.match(/^(\s*)(?:[-*•]|\d+[.)])\s+(.*)$/);
    if (b) {
      const marker = /^\s*\d+[.)]/.test(line) ? line.trim().match(/^\d+[.)]/)[0] + " " : "•  ";
      paragraph([{ text: marker, bold: false }, ...runs(b[2])], { indent: 10 + Math.min(b[1].length, 8) * 4, gap: 2 });
      continue;
    }
    paragraph(runs(line), { gap: 3 });
  }
  while (imgIdx < images.length) await image(images[imgIdx++]);

  // номера страниц
  const pages = doc.getPages();
  pages.forEach((p, i) => p.drawText(`${i + 1} / ${pages.length}  ·  @qarek_bot`, { x: M, y: 25, size: 8.5, font: reg, color: rgb(0.6, 0.62, 0.66) }));
  return doc.save();
}
