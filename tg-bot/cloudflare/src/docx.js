// Простой генератор .docx (Word) без библиотек: ZIP без сжатия + document.xml.
// Понимает заголовки (#), списки (-, *, 1.), **жирный**, *курсив*, ||спойлер|| (как обычный текст), таблицы Markdown — строками.

const enc = new TextEncoder();
const xml = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
  // символы, недопустимые в XML 1.0
  .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, "");

let CRC_TABLE = null;
function crc32(bytes) {
  if (!CRC_TABLE) {
    CRC_TABLE = new Uint32Array(256);
    for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; CRC_TABLE[n] = c >>> 0; }
  }
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) c = CRC_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

// ZIP (метод STORE) из [{ name, data: Uint8Array }].
export function zip(files) {
  const parts = [], central = [];
  let offset = 0;
  for (const f of files) {
    const name = enc.encode(f.name), data = f.data, crc = crc32(data);
    const h = new DataView(new ArrayBuffer(30));
    h.setUint32(0, 0x04034b50, true); h.setUint16(4, 20, true); h.setUint16(6, 0x0800, true); h.setUint16(8, 0, true);
    h.setUint16(10, 0, true); h.setUint16(12, 0x21, true); h.setUint32(14, crc, true);
    h.setUint32(18, data.length, true); h.setUint32(22, data.length, true); h.setUint16(26, name.length, true); h.setUint16(28, 0, true);
    parts.push(new Uint8Array(h.buffer), name, data);
    const c = new DataView(new ArrayBuffer(46));
    c.setUint32(0, 0x02014b50, true); c.setUint16(4, 20, true); c.setUint16(6, 20, true); c.setUint16(8, 0x0800, true); c.setUint16(10, 0, true);
    c.setUint16(12, 0, true); c.setUint16(14, 0x21, true); c.setUint32(16, crc, true); c.setUint32(20, data.length, true); c.setUint32(24, data.length, true);
    c.setUint16(28, name.length, true); c.setUint32(42, offset, true);
    central.push(new Uint8Array(c.buffer), name);
    offset += 30 + name.length + data.length;
  }
  const csize = central.reduce((a, b) => a + b.length, 0);
  const e = new DataView(new ArrayBuffer(22));
  e.setUint32(0, 0x06054b50, true); e.setUint16(8, files.length, true); e.setUint16(10, files.length, true);
  e.setUint32(12, csize, true); e.setUint32(16, offset, true);
  const all = [...parts, ...central, new Uint8Array(e.buffer)];
  const out = new Uint8Array(all.reduce((a, b) => a + b.length, 0));
  let p = 0; for (const b of all) { out.set(b, p); p += b.length; }
  return out;
}

// **жирный** и *курсив* → набор <w:r>.
function runs(text, base = {}) {
  const out = [];
  const re = /\*\*(.+?)\*\*|__(.+?)__|(?<![*\w])\*([^*\n]+)\*(?!\*)/g;
  let last = 0, m;
  const push = (s, st) => {
    if (!s) return;
    const pr = [st.b ? "<w:b/>" : "", st.i ? "<w:i/>" : "", st.size ? `<w:sz w:val="${st.size}"/>` : ""].join("");
    out.push(`<w:r>${pr ? `<w:rPr>${pr}</w:rPr>` : ""}<w:t xml:space="preserve">${xml(s)}</w:t></w:r>`);
  };
  const clean = String(text).replace(/\|\|/g, "").replace(/`/g, "");
  while ((m = re.exec(clean))) {
    push(clean.slice(last, m.index), base);
    if (m[1] || m[2]) push(m[1] || m[2], { ...base, b: true }); else push(m[3], { ...base, i: true });
    last = re.lastIndex;
  }
  push(clean.slice(last), base);
  return out.join("");
}

const para = (inner, { style = "", indent = 0, spacing = 120 } = {}) =>
  `<w:p><w:pPr>${style}${indent ? `<w:ind w:left="${indent}" w:hanging="280"/>` : ""}<w:spacing w:after="${spacing}"/></w:pPr>${inner}</w:p>`;

export function makeDocx({ title, subtitle = "", text }) {
  const body = [];
  if (title) body.push(para(runs(title, { b: true, size: 34 }), { spacing: 60 }));
  if (subtitle) body.push(para(`<w:r><w:rPr><w:color w:val="777777"/><w:sz w:val="20"/></w:rPr><w:t xml:space="preserve">${xml(subtitle)}</w:t></w:r>`, { spacing: 240 }));
  const lines = String(text).replace(/<svg[\s\S]*?<\/svg>/gi, "").replace(/```[a-z]*\n?/g, "").split("\n");
  for (const raw of lines) {
    const line = raw.replace(/\s+$/, "");
    if (!line.trim()) continue;
    if (/^\s*\|?\s*:?-{3,}/.test(line)) continue; // разделитель таблицы
    const h = line.match(/^\s*#{1,6}\s+(.+)/);
    if (h) { body.push(para(runs(h[1], { b: true, size: 28 }), { spacing: 100 })); continue; }
    const li = line.match(/^\s*(?:[-*•]|(\d+)[.)])\s+(.+)/);
    if (li) { body.push(para(runs(`${li[1] ? li[1] + "." : "•"} ${li[2]}`), { indent: 560, spacing: 60 })); continue; }
    if (/^\s*\|.*\|\s*$/.test(line)) {
      const cells = line.trim().replace(/^\||\|$/g, "").split("|").map((c) => c.trim());
      body.push(para(runs(cells.join("   —   ")), { spacing: 60 }));
      continue;
    }
    body.push(para(runs(line.trim())));
  }
  const doc = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>${body.join("")}<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="850" w:bottom="1134" w:left="1418" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>`;
  const styles = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" w:cs="Times New Roman" w:eastAsia="Times New Roman"/><w:sz w:val="26"/><w:szCs w:val="26"/><w:lang w:val="ru-RU"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:line="300" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults></w:styles>`;
  const types = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/></Types>`;
  const rels = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>`;
  const docRels = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>`;
  return zip([
    { name: "[Content_Types].xml", data: enc.encode(types) },
    { name: "_rels/.rels", data: enc.encode(rels) },
    { name: "word/document.xml", data: enc.encode(doc) },
    { name: "word/styles.xml", data: enc.encode(styles) },
    { name: "word/_rels/document.xml.rels", data: enc.encode(docRels) },
  ]);
}
