// Точные графики функций: формулу разбираем сами и строим SVG по вычисленным точкам (ИИ координаты не придумывает).
// Формат блока от ИИ или команды /plot:
//   ```plot
//   y = x^2 - 4x + 3
//   y = 2x - 1
//   x: -2..6
//   ```

const FUNCS = {
  sin: Math.sin, cos: Math.cos, tan: Math.tan, tg: Math.tan,
  ctg: (x) => 1 / Math.tan(x), cot: (x) => 1 / Math.tan(x),
  arcsin: Math.asin, arccos: Math.acos, arctan: Math.atan, arctg: Math.atan, arcctg: (x) => Math.PI / 2 - Math.atan(x),
  asin: Math.asin, acos: Math.acos, atan: Math.atan,
  sinh: Math.sinh, cosh: Math.cosh, tanh: Math.tanh, sh: Math.sinh, ch: Math.cosh, th: Math.tanh,
  sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, exp: Math.exp,
  ln: Math.log, lg: Math.log10, log: Math.log10, log2: Math.log2,
  floor: Math.floor, ceil: Math.ceil, round: Math.round, sign: Math.sign, sgn: Math.sign,
};
const CONSTS = { pi: Math.PI, e: Math.E };
const NAMES = [...Object.keys(FUNCS), ...Object.keys(CONSTS), "x"].sort((a, b) => b.length - a.length);

function normalize(s) {
  return String(s)
    .toLowerCase()
    .replace(/[−–—]/g, "-")
    .replace(/[·×∙⋅]/g, "*")
    .replace(/÷/g, "/")
    .replace(/²/g, "^2").replace(/³/g, "^3").replace(/⁴/g, "^4")
    .replace(/√/g, "sqrt").replace(/∛/g, "cbrt").replace(/π/g, "pi")
    .replace(/\*\*/g, "^")
    .replace(/(\d),(\d)/g, "$1.$2")
    .replace(/\s+/g, " ")
    .trim();
}

function tokenize(src) {
  const s = normalize(src);
  const out = [];
  let i = 0;
  while (i < s.length) {
    const c = s[i];
    if (c === " ") { i++; continue; }
    if (/[0-9.]/.test(c)) {
      const m = s.slice(i).match(/^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/);
      out.push({ t: "num", v: parseFloat(m[0]) });
      i += m[0].length;
      continue;
    }
    if (/[a-z]/.test(c)) {
      const name = NAMES.find((n) => s.startsWith(n, i));
      if (!name) throw new Error(`unknown name at «${s.slice(i, i + 8)}»`);
      out.push(name === "x" ? { t: "x" } : CONSTS[name] !== undefined ? { t: "num", v: CONSTS[name] } : { t: "fn", v: name });
      i += name.length;
      continue;
    }
    if ("+-*/^()|!".includes(c)) { out.push({ t: c }); i++; continue; }
    if (c === "[" || c === "{") { out.push({ t: "(" }); i++; continue; }
    if (c === "]" || c === "}") { out.push({ t: ")" }); i++; continue; }
    throw new Error(`bad symbol «${c}»`);
  }
  return out;
}

// Рекурсивный спуск → функция x => y.
export function compile(src) {
  const tk = tokenize(src);
  let p = 0, absDepth = 0;
  const peek = () => tk[p];
  const take = (t) => { if (tk[p]?.t !== t) throw new Error(`expected ${t}`); p++; };

  const startsFactor = (k) => k && (k.t === "num" || k.t === "x" || k.t === "fn" || k.t === "(" || (k.t === "|" && absDepth === 0));

  function expr() {
    let left = term();
    while (peek() && (peek().t === "+" || peek().t === "-")) {
      const op = tk[p++].t, a = left, b = term();
      left = op === "+" ? (x) => a(x) + b(x) : (x) => a(x) - b(x);
    }
    return left;
  }
  function term() {
    let left = unary();
    for (;;) {
      const k = peek();
      if (k && (k.t === "*" || k.t === "/")) {
        p++;
        const a = left, b = unary();
        left = k.t === "*" ? (x) => a(x) * b(x) : (x) => a(x) / b(x);
      } else if (startsFactor(k)) {
        const a = left, b = power(); // неявное умножение: 2x, 3(x+1), x sin x
        left = (x) => a(x) * b(x);
      } else return left;
    }
  }
  function unary() {
    const k = peek();
    if (k?.t === "-") { p++; const a = unary(); return (x) => -a(x); }
    if (k?.t === "+") { p++; return unary(); }
    return power();
  }
  function power() {
    const base = postfix();
    if (peek()?.t === "^") {
      p++;
      const e = unary();
      return (x) => {
        const b = base(x), n = e(x);
        // корень нечётной степени из отрицательного: x^(1/3)
        if (b < 0 && !Number.isInteger(n)) {
          const inv = 1 / n;
          if (Math.abs(inv - Math.round(inv)) < 1e-9 && Math.round(inv) % 2) return -Math.pow(-b, n);
        }
        return Math.pow(b, n);
      };
    }
    return base;
  }
  function postfix() {
    let a = primary();
    while (peek()?.t === "!") {
      p++;
      const f = a;
      a = (x) => { const n = Math.round(f(x)); if (n < 0 || n > 170) return NaN; let r = 1; for (let i = 2; i <= n; i++) r *= i; return r; };
    }
    return a;
  }
  function primary() {
    const k = tk[p++];
    if (!k) throw new Error("unexpected end");
    if (k.t === "num") { const v = k.v; return () => v; }
    if (k.t === "x") return (x) => x;
    if (k.t === "(") { const a = expr(); take(")"); return a; }
    if (k.t === "|") { absDepth++; const a = expr(); take("|"); absDepth--; return (x) => Math.abs(a(x)); }
    if (k.t === "fn") {
      const f = FUNCS[k.v];
      // sin^2 x
      let pw = null;
      if (peek()?.t === "^") { p++; pw = primary(); }
      const arg = peek()?.t === "(" ? primary() : power();
      return pw ? (x) => Math.pow(f(arg(x)), pw(x)) : (x) => f(arg(x));
    }
    throw new Error(`unexpected ${k.t}`);
  }
  const fn = expr();
  if (p < tk.length) throw new Error(`unexpected ${tk[p].t}`);
  return fn;
}

// ---------- разбор блока ----------

const RANGE = /^([xy])\s*(?::|∈|=|from|от|від)?\s*[[(]?\s*(.+?)\s*(?:\.\.\.?|…|;|\s+to\s+|\s+до\s+)\s*(.+?)\s*[\])]?\s*$/i;
const num = (s) => { try { return compile(s)(0); } catch { return NaN; } };

// Подпись в легенде: x^2 → x², * → ·, sqrt → √.
const SUP = { "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻" };
const pretty = (s) => s
  .replace(/\^\(?(-?\d+)\)?(?![\d.])/g, (_, n) => [...n].map((c) => SUP[c]).join(""))
  .replace(/\*\*/g, "^").replace(/\*/g, "·").replace(/sqrt/g, "√").replace(/\bpi\b/g, "π").replace(/(\S)-(\S)/g, "$1 − $2").replace(/ - /g, " − ");

export function parseSpec(text) {
  const spec = { fns: [], x: null, y: null };
  const lines = String(text).split(/\n|;\s*(?=[a-zа-я]|$)|,\s+(?=(?:y|f|g|h|x)\b)/i).map((l) => l.trim()).filter(Boolean);
  for (const line of lines) {
    const r = line.replace(/[,.]$/, "").match(RANGE);
    if (r) {
      const a = num(r[2]), b = num(r[3]);
      if (Number.isFinite(a) && Number.isFinite(b) && a !== b) { spec[r[1].toLowerCase()] = [Math.min(a, b), Math.max(a, b)]; continue; }
    }
    const m = line.match(/^(?:(?:y|[fgh]\s*\(\s*x\s*\))\s*=\s*)?(.+)$/i);
    const exprSrc = m[1].trim();
    if (!exprSrc) continue;
    spec.fns.push({ label: pretty(line.includes("=") ? line : `y = ${line}`), f: compile(exprSrc) });
  }
  if (!spec.fns.length) throw new Error("no functions");
  if (!spec.x || !(spec.x[1] > spec.x[0])) spec.x = [-10, 10];
  return spec;
}

// ---------- построение ----------

function niceStep(span, target = 8) {
  const raw = span / target, p = Math.pow(10, Math.floor(Math.log10(raw))), m = raw / p;
  return (m < 1.5 ? 1 : m < 3 ? 2 : m < 7 ? 5 : 10) * p;
}
const fmt = (v) => {
  if (Math.abs(v) < 1e-9) return "0";
  const r = Math.abs(v) >= 1000 ? Math.round(v) : Math.round(v * 100) / 100;
  return String(r).replace("-", "−");
};
const escXml = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

function findRoots(g, x0, x1, n = 1200) {
  const roots = [];
  let px = x0, py = g(x0);
  for (let i = 1; i <= n; i++) {
    const x = x0 + ((x1 - x0) * i) / n, y = g(x);
    if (Number.isFinite(py) && Number.isFinite(y)) {
      if (py === 0) roots.push(px);
      else if (py * y < 0) {
        let a = px, b = x, fa = py;
        for (let k = 0; k < 60; k++) {
          const m = (a + b) / 2, fm = g(m);
          if (!Number.isFinite(fm)) break;
          if (fa * fm <= 0) b = m; else { a = m; fa = fm; }
        }
        const r = (a + b) / 2, v = g(r);
        if (Number.isFinite(v) && Math.abs(v) < 1e-6 * Math.max(1, Math.abs(py) + Math.abs(y))) roots.push(r); // не асимптота
      }
    }
    px = x; py = y;
  }
  return roots.filter((r, i) => i === 0 || Math.abs(r - roots[i - 1]) > (x1 - x0) / 500).slice(0, 8);
}

export function plotSvg(spec, { sep = ";" } = {}) {
  const W = 800, H = 600, L = 60, R = 30, T = 30, B = 50;
  const [x0, x1] = spec.x;
  const N = 1000;
  const samples = spec.fns.map(({ f }) => {
    const pts = [];
    for (let i = 0; i <= N; i++) { const x = x0 + ((x1 - x0) * i) / N; let y; try { y = f(x); } catch { y = NaN; } pts.push([x, y]); }
    return pts;
  });

  let [y0, y1] = spec.y || [NaN, NaN];
  if (!spec.y) {
    const ys = samples.flat().map((p) => p[1]).filter((y) => Number.isFinite(y) && Math.abs(y) < 1e7).sort((a, b) => a - b);
    if (!ys.length) throw new Error("function is not defined on this range");
    y0 = ys[Math.floor(ys.length * 0.02)]; y1 = ys[Math.ceil(ys.length * 0.98) - 1];
    if (y1 - y0 < 1e-9) { y0 -= 1; y1 += 1; }
    const span = y1 - y0;
    if (y0 > 0 && y0 < span * 0.6) y0 = 0;
    if (y1 < 0 && -y1 < span * 0.6) y1 = 0;
    const pad = (y1 - y0) * 0.08; y0 -= pad; y1 += pad;
  }
  const sx = (x) => L + ((x - x0) / (x1 - x0)) * (W - L - R);
  const sy = (y) => T + ((y1 - y) / (y1 - y0)) * (H - T - B);
  const ySpan = y1 - y0;

  const parts = [`<rect width="100%" height="100%" fill="white"/>`];
  // сетка и подписи делений
  const xs = niceStep(x1 - x0), ysStep = niceStep(ySpan);
  const axX = y0 <= 0 && y1 >= 0 ? sy(0) : sy(y0); // где проходит ось x
  const axY = x0 <= 0 && x1 >= 0 ? sx(0) : sx(x0);
  for (let v = Math.ceil(x0 / xs) * xs; v <= x1 + 1e-9; v += xs) {
    const X = sx(v).toFixed(1);
    parts.push(`<line x1="${X}" y1="${T}" x2="${X}" y2="${H - B}" stroke="#e3e6ec" stroke-width="1"/>`);
    if (Math.abs(v) > xs / 2 || axY !== sx(0)) parts.push(`<text x="${X}" y="${Math.min(axX + 18, H - B + 18).toFixed(1)}" font-size="14" text-anchor="middle" fill="#555">${fmt(v)}</text>`);
  }
  for (let v = Math.ceil(y0 / ysStep) * ysStep; v <= y1 + 1e-9; v += ysStep) {
    const Y = sy(v).toFixed(1);
    parts.push(`<line x1="${L}" y1="${Y}" x2="${W - R}" y2="${Y}" stroke="#e3e6ec" stroke-width="1"/>`);
    if (Math.abs(v) > ysStep / 2 || axX !== sy(0)) parts.push(`<text x="${(Math.max(axY - 6, L - 6)).toFixed(1)}" y="${(+Y + 5).toFixed(1)}" font-size="14" text-anchor="end" fill="#555">${fmt(v)}</text>`);
  }
  if (axX === sy(0) && axY === sx(0)) parts.push(`<text x="${(axY - 6).toFixed(1)}" y="${(axX + 18).toFixed(1)}" font-size="14" text-anchor="end" fill="#555">0</text>`);
  // оси со стрелками
  parts.push(`<line x1="${L}" y1="${axX.toFixed(1)}" x2="${W - R + 12}" y2="${axX.toFixed(1)}" stroke="black" stroke-width="1.6"/>`);
  parts.push(`<polygon points="${W - R + 18},${axX.toFixed(1)} ${W - R + 6},${(axX - 5).toFixed(1)} ${W - R + 6},${(axX + 5).toFixed(1)}" fill="black"/>`);
  parts.push(`<text x="${W - R + 4}" y="${(axX - 10).toFixed(1)}" font-size="18" font-style="italic">x</text>`);
  parts.push(`<line x1="${axY.toFixed(1)}" y1="${H - B}" x2="${axY.toFixed(1)}" y2="${T - 12}" stroke="black" stroke-width="1.6"/>`);
  parts.push(`<polygon points="${axY.toFixed(1)},${T - 18} ${(axY - 5).toFixed(1)},${T - 6} ${(axY + 5).toFixed(1)},${T - 6}" fill="black"/>`);
  parts.push(`<text x="${(axY + 10).toFixed(1)}" y="${T - 4}" font-size="18" font-style="italic">y</text>`);

  // кривые (разрываем на асимптотах и там, где функция не определена)
  const COLORS = ["#1a5fc4", "#d64545", "#1f9d55", "#8e44ad", "#e67e22"];
  parts.push(`<clipPath id="area"><rect x="${L}" y="${T}" width="${W - L - R}" height="${H - T - B}"/></clipPath>`);
  samples.forEach((pts, k) => {
    let d = "", pen = false, prev = null;
    const lim = (y) => Math.max(y0 - ySpan * 3, Math.min(y1 + ySpan * 3, y));
    for (const [x, y] of pts) {
      const ok = Number.isFinite(y);
      const jump = ok && prev !== null && Math.abs(y - prev) > ySpan * 1.5 && (y > y1 || y < y0 || prev > y1 || prev < y0);
      if (!ok || jump) pen = false;
      if (ok) { d += `${pen ? "L" : "M"}${sx(x).toFixed(1)} ${sy(lim(y)).toFixed(1)}`; pen = true; }
      prev = ok ? y : null;
    }
    parts.push(`<path d="${d}" fill="none" stroke="${COLORS[k % COLORS.length]}" stroke-width="2.6" stroke-linejoin="round" clip-path="url(#area)"/>`);
  });

  // ключевые точки: нули, пересечение с осью y, точки пересечения графиков
  const marks = [];
  const inView = (x, y) => x >= x0 && x <= x1 && y >= y0 && y <= y1;
  const fns = spec.fns.map((s) => s.f);
  if (fns.length <= 2) {
    fns.forEach((f) => {
      findRoots(f, x0, x1).forEach((r) => marks.push([r, 0]));
      if (x0 <= 0 && x1 >= 0) { const v = f(0); if (Number.isFinite(v)) marks.push([0, v]); }
    });
    if (fns.length === 2) findRoots((x) => fns[0](x) - fns[1](x), x0, x1).forEach((r) => marks.push([r, fns[0](r)]));
  }
  const seen = [], boxes = [];
  const overlaps = (b) => boxes.some((o) => b.x < o.x + o.w && b.x + b.w > o.x && b.y < o.y + o.h && b.y + b.h > o.y);
  for (const [x, y] of marks) {
    if (!inView(x, y) || seen.some(([a, b]) => Math.abs(a - x) < (x1 - x0) / 100 && Math.abs(b - y) < ySpan / 100)) continue;
    seen.push([x, y]);
    if (seen.length > 10) break;
    const X = sx(x), Y = sy(y);
    parts.push(`<circle cx="${X.toFixed(1)}" cy="${Y.toFixed(1)}" r="4.5" fill="black"/>`);
    const label = `(${fmt(x)}${sep} ${fmt(y)})`, w = label.length * 8 + 4, h = 16;
    // пробуем 4 места вокруг точки; если все заняты — точка без подписи
    const spots = [[X + 8, Y - 8 - h], [X + 8, Y + 8], [X - 8 - w, Y - 8 - h], [X - 8 - w, Y + 8]]
      .map(([bx, by]) => ({ x: bx, y: by, w, h }))
      .filter((b) => b.x > L && b.x + b.w < W - R && b.y > T && b.y + b.h < H - B);
    const spot = spots.find((b) => !overlaps(b));
    if (!spot) continue;
    boxes.push(spot);
    parts.push(`<text x="${spot.x.toFixed(1)}" y="${(spot.y + 13).toFixed(1)}" font-size="14" fill="#222" stroke="white" stroke-width="3" paint-order="stroke">${label}</text>`);
  }

  // легенда
  const lw = Math.min(360, 30 + Math.max(...spec.fns.map((s) => s.label.length)) * 8.5);
  parts.push(`<rect x="${L + 8}" y="${T + 6}" width="${lw}" height="${10 + spec.fns.length * 24}" fill="white" fill-opacity="0.9" stroke="#ccd" rx="6"/>`);
  spec.fns.forEach((s, k) => {
    const Y = T + 26 + k * 24;
    parts.push(`<line x1="${L + 16}" y1="${Y - 5}" x2="${L + 40}" y2="${Y - 5}" stroke="${COLORS[k % COLORS.length]}" stroke-width="3"/>`);
    parts.push(`<text x="${L + 48}" y="${Y}" font-size="15">${escXml(s.label.slice(0, 40))}</text>`);
  });

  return `<svg xmlns="http://www.w3.org/2000/svg" data-plot="1" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" font-family="sans-serif">${parts.join("")}</svg>`;
}

// Заменяет блоки ```plot ...``` на готовые ```svg ...```. Если формулу разобрать не удалось — убирает блок.
export function expandPlots(text, lang = "ru") {
  return String(text).replace(/```plot[^\n]*\n([\s\S]*?)```/gi, (_, body) => {
    try {
      return "```svg\n" + plotSvg(parseSpec(body), { sep: lang === "en" ? "," : ";" }) + "\n```";
    } catch (e) {
      console.error("plot failed", e?.message, body.slice(0, 200));
      return "";
    }
  });
}
