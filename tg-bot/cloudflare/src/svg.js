// Чертежи: ИИ присылает SVG в блоке ```svg ... ```, здесь мы его достаём и превращаем в PNG.
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import resvgWasm from "@resvg/resvg-wasm/index_bg.wasm";
import fontData from "../fonts/DejaVuSans.ttf";
import boldData from "../fonts/DejaVuSans-Bold.ttf";

let ready = null;
const fonts = [new Uint8Array(fontData), new Uint8Array(boldData)];

const SVG_BLOCK = /```(?:svg|xml|html)?\s*(<svg[\s\S]*?<\/svg>)\s*```|(<svg[\s\S]*?<\/svg>)/gi;

// Возвращает текст без SVG-кода и список найденных SVG.
export function extractSvgs(text) {
  const svgs = [];
  const clean = text.replace(SVG_BLOCK, (_, a, b) => {
    svgs.push(a || b);
    return "📐 [чертёж ниже]";
  });
  return { text: clean.replace(/\n{3,}/g, "\n\n").trim(), svgs };
}

// Чистим SVG: комментарии (ИИ иногда пишет в них «--», что ломает XML), скрипты, внешние ссылки.
export function sanitize(svg) {
  let s = svg
    .replace(/<!--[\s\S]*?-->/g, "")
    .replace(/<\?xml[\s\S]*?\?>/gi, "")
    .replace(/<!DOCTYPE[\s\S]*?>/gi, "")
    .replace(/<script[\s\S]*?<\/script>/gi, "")
    .replace(/<foreignObject[\s\S]*?<\/foreignObject>/gi, "")
    .replace(/\s(?:xlink:)?href="(?:https?:)?\/\/[^"]*"/gi, "");
  if (!/xmlns=/.test(s)) s = s.replace(/<svg/i, '<svg xmlns="http://www.w3.org/2000/svg"');
  // Без width/height некоторые просмотрщики (iOS, Telegram) показывают пустой лист.
  const vb = s.match(/viewBox\s*=\s*["']\s*[-\d.]+[\s,]+[-\d.]+[\s,]+([\d.]+)[\s,]+([\d.]+)/i);
  const head = s.match(/<svg[^>]*>/i)?.[0] || "";
  if (vb && !/\swidth=/.test(head)) s = s.replace(/<svg/i, `<svg width="${vb[1]}" height="${vb[2]}"`);
  return `<?xml version="1.0" encoding="UTF-8"?>\n${s.trim()}`;
}

export async function svgToPng(svg) {
  svg = sanitize(svg).replace(/^<\?xml[^>]*>\s*/, "");
  if (!ready) ready = initWasm(resvgWasm);
  await ready;
  const resvg = new Resvg(svg, {
    background: "#ffffff",
    fitTo: { mode: "width", value: 1600 },
    font: { fontBuffers: fonts, defaultFontFamily: "DejaVu Sans", sansSerifFamily: "DejaVu Sans", loadSystemFonts: false },
  });
  const png = resvg.render().asPng();
  return png;
}

// ---------- SVG -> DXF (R12, открывается в AutoCAD, Компас, LibreCAD) ----------
// Поддерживаются line, rect, circle, ellipse, polyline, polygon, path (кривые аппроксимируются), text.

function attrs(str) {
  const a = {};
  for (const m of str.matchAll(/([\w:-]+)\s*=\s*("([^"]*)"|'([^']*)')/g)) a[m[1]] = m[3] ?? m[4];
  if (a.style) for (const part of a.style.split(";")) {
    const [k, v] = part.split(":").map((x) => x && x.trim());
    if (k && v && a[k] === undefined) a[k] = v;
  }
  return a;
}
const num = (v, d = 0) => (v === undefined || v === "" || isNaN(parseFloat(v)) ? d : parseFloat(v));

function layerOf(a) {
  const dash = (a["stroke-dasharray"] || "").trim();
  if (dash && dash !== "none") return dash.split(/[\s,]+/).length >= 3 ? "OSEVAYA" : "SHTRIHOVAYA";
  return num(a["stroke-width"], 1) >= 2 ? "OSNOVNAYA" : "TONKAYA";
}
const colorOf = (a) => {
  const s = (a.stroke || a.fill || "").toLowerCase();
  if (s.includes("red") || s === "#f00" || s.startsWith("#ff0000")) return 1;
  if (s.includes("blue") || s.startsWith("#00f") || s.startsWith("#0000ff")) return 5;
  if (s.includes("green")) return 3;
  return 7;
};

function translateOf(a) {
  const m = (a.transform || "").match(/translate\(\s*([-\d.]+)[\s,]*([-\d.]+)?\s*\)/);
  return m ? [parseFloat(m[1]), parseFloat(m[2] || 0)] : [0, 0];
}

function pathPoints(d) {
  const polys = [];
  let cur = [], x = 0, y = 0, sx = 0, sy = 0, closed = false;
  const tokens = d.match(/[a-zA-Z]|-?\d*\.?\d+(?:e[-+]?\d+)?/gi) || [];
  let i = 0, cmd = "";
  const n = () => parseFloat(tokens[i++]);
  const flush = () => { if (cur.length > 1) polys.push({ pts: cur, closed }); cur = []; closed = false; };
  const bez = (pts, steps = 8) => {
    for (let k = 1; k <= steps; k++) {
      const t = k / steps, mt = 1 - t;
      if (pts.length === 3) cur.push([mt * mt * pts[0][0] + 2 * mt * t * pts[1][0] + t * t * pts[2][0], mt * mt * pts[0][1] + 2 * mt * t * pts[1][1] + t * t * pts[2][1]]);
      else cur.push([mt ** 3 * pts[0][0] + 3 * mt * mt * t * pts[1][0] + 3 * mt * t * t * pts[2][0] + t ** 3 * pts[3][0],
        mt ** 3 * pts[0][1] + 3 * mt * mt * t * pts[1][1] + 3 * mt * t * t * pts[2][1] + t ** 3 * pts[3][1]]);
    }
  };
  while (i < tokens.length) {
    if (/[a-z]/i.test(tokens[i])) cmd = tokens[i++];
    const rel = cmd === cmd.toLowerCase();
    const ox = rel ? x : 0, oy = rel ? y : 0;
    switch (cmd.toUpperCase()) {
      case "M": flush(); x = ox + n(); y = oy + n(); sx = x; sy = y; cur.push([x, y]); cmd = rel ? "l" : "L"; break;
      case "L": x = ox + n(); y = oy + n(); cur.push([x, y]); break;
      case "H": x = (rel ? x : 0) + n(); cur.push([x, y]); break;
      case "V": y = (rel ? y : 0) + n(); cur.push([x, y]); break;
      case "C": { const p1 = [ox + n(), oy + n()], p2 = [ox + n(), oy + n()], p3 = [ox + n(), oy + n()]; bez([[x, y], p1, p2, p3]); [x, y] = p3; break; }
      case "S": { const p2 = [ox + n(), oy + n()], p3 = [ox + n(), oy + n()]; bez([[x, y], [x, y], p2, p3]); [x, y] = p3; break; }
      case "Q": { const p1 = [ox + n(), oy + n()], p2 = [ox + n(), oy + n()]; bez([[x, y], p1, p2]); [x, y] = p2; break; }
      case "T": { const p2 = [ox + n(), oy + n()]; cur.push(p2); [x, y] = p2; break; }
      case "A": { i += 5; x = ox + n(); y = oy + n(); cur.push([x, y]); break; }
      case "Z": closed = true; x = sx; y = sy; flush(); cmd = ""; break;
      default: i++;
    }
  }
  flush();
  return polys;
}

const dxfText = (s) => [...s].map((c) => (c.charCodeAt(0) > 126 ? `\\U+${c.charCodeAt(0).toString(16).toUpperCase().padStart(4, "0")}` : c)).join("");

export function svgToDxf(svgRaw) {
  const svg = sanitize(svgRaw);
  const vb = (svg.match(/viewBox\s*=\s*["']([^"']+)["']/i)?.[1] || "0 0 1000 1000").split(/[\s,]+/).map(Number);
  const H = vb[1] + vb[3];
  const out = ["0", "SECTION", "2", "HEADER", "9", "$ACADVER", "1", "AC1009", "9", "$INSUNITS", "70", "4", "0", "ENDSEC", "0", "SECTION", "2", "ENTITIES"];
  const P = (x, y) => [x.toFixed(3), (H - y).toFixed(3)];
  const ent = (type, a, fields) => out.push("0", type, "8", layerOf(a), "62", String(colorOf(a)), ...fields);
  const poly = (pts, closed, a) => {
    ent("POLYLINE", a, ["66", "1", "70", closed ? "1" : "0", "10", "0", "20", "0", "30", "0"]);
    for (const [x, y] of pts) { const [X, Y] = P(x, y); out.push("0", "VERTEX", "8", layerOf(a), "10", X, "20", Y, "30", "0"); }
    out.push("0", "SEQEND", "8", layerOf(a));
  };

  const items = [];
  for (const m of svg.matchAll(/<text\b([^>]*)>([\s\S]*?)<\/text>/gi)) items.push({ tag: "text", a: m[1], body: m[2] });
  const noText = svg.replace(/<text\b[\s\S]*?<\/text>/gi, "");
  for (const m of noText.matchAll(/<(line|rect|circle|ellipse|polyline|polygon|path)\b([^>]*?)\/?>/gi)) items.push({ tag: m[1].toLowerCase(), a: m[2] });

  for (const it of items) {
    const tag = it.tag, a = attrs(it.a);
    if (tag === "rect" && (a.width === "100%" || (a.fill || "").toLowerCase() === "white" && !a.stroke)) continue; // фон
    const [tx, ty] = translateOf(a);
    if (tag === "line") {
      const [x1, y1] = P(num(a.x1) + tx, num(a.y1) + ty), [x2, y2] = P(num(a.x2) + tx, num(a.y2) + ty);
      ent("LINE", a, ["10", x1, "20", y1, "30", "0", "11", x2, "21", y2, "31", "0"]);
    } else if (tag === "rect") {
      const x = num(a.x) + tx, y = num(a.y) + ty, w = num(a.width), h = num(a.height);
      poly([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], true, a);
    } else if (tag === "circle") {
      const [cx, cy] = P(num(a.cx) + tx, num(a.cy) + ty);
      ent("CIRCLE", a, ["10", cx, "20", cy, "30", "0", "40", num(a.r).toFixed(3)]);
    } else if (tag === "ellipse") {
      const cx = num(a.cx) + tx, cy = num(a.cy) + ty, rx = num(a.rx), ry = num(a.ry), pts = [];
      for (let k = 0; k < 48; k++) pts.push([cx + rx * Math.cos((k / 48) * 2 * Math.PI), cy + ry * Math.sin((k / 48) * 2 * Math.PI)]);
      poly(pts, true, a);
    } else if (tag === "polyline" || tag === "polygon") {
      const v = (a.points || "").trim().split(/[\s,]+/).map(Number), pts = [];
      for (let k = 0; k + 1 < v.length; k += 2) pts.push([v[k] + tx, v[k + 1] + ty]);
      if (pts.length > 1) poly(pts, tag === "polygon", a);
    } else if (tag === "path" && a.d) {
      for (const p of pathPoints(a.d)) poly(p.pts.map(([x, y]) => [x + tx, y + ty]), p.closed, a);
    } else if (tag === "text") {
      const txt = (it.body || "").replace(/<[^>]+>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").trim();
      if (!txt) continue;
      const [x, y] = P(num(a.x) + tx, num(a.y) + ty), size = (num(a["font-size"], 14) * 0.75).toFixed(2);
      const just = { middle: "1", end: "2" }[a["text-anchor"]] || "0";
      const f = ["10", x, "20", y, "30", "0", "40", size, "1", dxfText(txt)];
      if (just !== "0") f.push("72", just, "11", x, "21", y, "31", "0");
      out.push("0", "TEXT", "8", "TEKST", "62", "7", ...f);
    }
  }
  out.push("0", "ENDSEC", "0", "EOF");
  return out.join("\r\n");
}

// Тёмная версия картинки: белый фон → тёмный, чёрные линии и текст → светлые, сетка → приглушённая. Цветные линии не трогаем.
export function darkSvg(svg) {
  const map = [
    [/(["':\s])(?:white|#fff|#ffffff)(?=["';\s)])/gi, "$1#17212b"],
    [/(["':\s])(?:black|#000|#000000|#111|#111111|#222|#222222|#333|#333333)(?=["';\s)])/gi, "$1#e8eaed"],
    [/(["':\s])(?:#555|#555555|#666|#666666)(?=["';\s)])/gi, "$1#aab3bf"],
    [/(["':\s])(?:#e3e6ec|#ccd|#ccc|#cccccc|#ddd|#dddddd|#eee|#eeeeee)(?=["';\s)])/gi, "$1#2e3a47"],
    [/#1a5fc4/gi, "#5aa0ff"],
  ];
  let out = svg;
  for (const [re, to] of map) out = out.replace(re, to);
  // текст без цвета по умолчанию чёрный — делаем светлым
  return out.replace(/<text\b(?![^>]*\bfill=)/gi, '<text fill="#e8eaed"');
}
