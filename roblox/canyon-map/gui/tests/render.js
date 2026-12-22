// Draws the dumps of run.py over pictures of the map and checks texts and overlaps.
// node render.js <dump dir> <out dir> <font dir> <background dir>
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [,, dumps, out, fonts, backs] = process.argv;
fs.mkdirSync(out, { recursive: true });
const cache = {};
const font = w => ['cyrillic', 'latin'].map((s, i) => `@font-face{font-family:G;font-weight:${w};src:url(data:font/woff2;base64,${fs.readFileSync(`${fonts}/montserrat-${s}-${w}-normal.woff2`).toString('base64')}) format('woff2');${i ? '' : 'unicode-range:U+0400-04FF;'}}`).join('');
const italic = ['cyrillic', 'latin'].map((s, i) => `@font-face{font-family:G;font-style:italic;font-weight:900;src:url(data:font/woff2;base64,${fs.readFileSync(`${fonts}/montserrat-${s}-900-italic.woff2`).toString('base64')}) format('woff2');${i ? '' : 'unicode-range:U+0400-04FF;'}}`).join('');
// what is behind the interface: the first rule that fits the name of the picture
const BACK = [[/_shop_ropes|_shop$|shopempty/, 'shops'], [/_shop/, 'baits'], [/aim_perfect|_fly/, 'fly'], [/aim/, 'aim'], [/_wait/, 'wait'], [/_reel/, 'reel'], [/_edge|caught|worlddone|_done|_quest/, 'edge'], [/_pad|_train|_level/, 'gym'], [/pets|index/, 'pens'], [/^(fullhd|window|tablet)/, 'spawn'], [/./, 'spawn2']];
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader'] });
  const view = await require('./view3d.js').open(b, path.resolve(fonts, '../../..'));
  let bad = 0;
  const queue = fs.readdirSync(dumps).filter(f => f.endsWith('.json') && new RegExp('^(' + (process.env.ONLY || '') + ')').test(f)).sort();
  const draw = async f => {
    const name = f.slice(0, -5), d = JSON.parse(fs.readFileSync(path.join(dumps, f)));
    const page = await b.newPage({ viewport: { width: d.w, height: d.h }, deviceScaleFactor: 2 });
    const back = BACK.find(([rule]) => rule.test(name))[1];
    const bg = fs.existsSync(`${backs}/${back}.png`) ? `background:url(data:image/png;base64,${fs.readFileSync(`${backs}/${back}.png`).toString('base64')}) center/cover` : 'background:#8bc';
    const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
    let html = '';
    for (const i of d.items) {
      let st = `left:${i.x}px;top:${i.y}px;width:${i.w}px;height:${i.h}px;background:rgba(${i.bg},${1 - i.bt});border-radius:${i.r || 0}px;transform:rotate(${i.rot}deg);`;
      if (i.grad && !i.text) st += `background:linear-gradient(rgba(${i.grad[0]},${1 - i.bt}),rgba(${i.grad[1]},${1 - i.bt}));`;
      if (i.stroke) st += `box-shadow:0 0 0 ${i.stroke[2]}px rgba(${i.stroke[0]},${1 - i.stroke[1]});`;
      if (i.clip) {
        const [cx, cy, cw, ch] = i.clip, m = 0;
        st += `clip-path:inset(${Math.max(-9, cy - i.y)}px ${Math.max(-9, i.x + i.w - cx - cw)}px ${Math.max(-9, i.y + i.h - cy - ch)}px ${Math.max(-9, cx - i.x)}px);`;
      }
      let inner = '';
      if (i.text) {
        const ja = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }, ya = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' };
        inner = `<div class="t" data-n="${esc(i.n)}" style="align-items:${ya[i.ya]};justify-content:${ja[i.xa]};color:rgba(${i.tc},${1 - i.tt});font-size:${i.ts * 0.94}px;font-weight:${{ GothamBold: 700, GothamBlack: 900, Italic: 900 }[i.font] || 500};${i.font === 'Italic' ? 'font-style:italic;' : ''}${i.ink ? `-webkit-text-stroke:${i.ink[1] * 2}px rgba(${i.ink[0]},${1 - i.ink[2]});paint-order:stroke fill;` : ''}"><span style="${i.cut ? (i.wrap ? `display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:${Math.max(1, Math.floor((i.h + 3) / (i.ts * 1.1)))};overflow:hidden;` : 'overflow:hidden;text-overflow:ellipsis;') : ''}max-width:100%;white-space:${i.wrap ? 'pre-line' : 'nowrap'};text-align:${i.xa.toLowerCase()}">${esc(i.text)}</span></div>`;
      }
      if (i.text && i.grad) inner += inner.replace('class="t"', 'class="t2"').replace(/-webkit-text-stroke:[^;]*;paint-order:[^;]*;/, '').replace('<span style="', `<span style="background:linear-gradient(rgb(${i.grad[0]}) 20%,rgb(${i.grad[1]}) 80%);-webkit-background-clip:text;color:transparent;padding-right:8px;margin-right:-8px;`);
      if (i.view) {
        const px = Math.round(i.w * 2), k = px + JSON.stringify(i.view);
        cache[k] = cache[k] || (await view.shot({ ...i.view, w: px * 2, h: px * 2 })).toString('base64');
        inner = `<img src="data:image/png;base64,${cache[k]}" style="position:absolute;inset:0;width:100%;height:100%;filter:brightness(${i.dim ?? 1})">`;
      }
      if (i.image) inner = `<svg viewBox="0 0 46 46" style="position:absolute;inset:0;border-radius:50%"><rect width="46" height="46" fill="#5b6b8c"/><circle cx="23" cy="18" r="8" fill="#f2c79a"/><rect x="9" y="29" width="28" height="22" rx="8" fill="#e9eef8"/></svg>`;
      html += `<div class="o" style="${st}">${inner}</div>`;
    }
    // the parts of the screen that belong to Roblox itself
    let own = [[16, 44, 'R'], [68, 96, '≡ чат']].map(([x, w, t]) => `<div class="own" style="left:${x}px;top:12px;width:${w}px;height:44px;border-radius:22px;background:rgba(18,18,21,.92);border:0">${t}</div>`).join('');
    if (d.touch) {
      const small = Math.min(d.w, d.h) <= 500, s = small ? 70 : 120;
      const jx = small ? d.w - s * 1.5 + 10 : d.w - s * 1.5 + 10, jy = small ? d.h - s - 20 : d.h - s * 1.75;
      own += `<div class="own" data-c="jump" style="left:${jx}px;top:${jy}px;width:${s}px;height:${s}px;border-radius:50%">прыжок</div>`;
      own += `<div class="own" data-c="stick" style="left:${small ? 34 : 60}px;top:${d.h - (small ? 118 : 200)}px;width:${small ? 90 : 130}px;height:${small ? 90 : 130}px;border-radius:50%">ходьба</div>`;
    }
    await page.setContent(`<style>${font(500)}${font(700)}${font(900)}${italic}body{margin:0;overflow:hidden;font-family:G,sans-serif;${bg}}.o{position:absolute}
      .t,.t2{position:absolute;inset:0;display:flex;line-height:1.17;overflow:visible}.own{position:absolute;box-sizing:border-box;border:2px dashed rgba(255,255,255,.55);background:rgba(0,0,0,.25);color:rgba(255,255,255,.8);font-size:11px;display:flex;align-items:center;justify-content:center}</style>${own}${html}`);
    await page.evaluate(() => document.fonts.ready);
    const long = await page.evaluate(() => [...document.querySelectorAll('.t')].filter(t => { const s = t.firstChild, p = t.getBoundingClientRect(); return s.scrollWidth > Math.ceil(p.width) + 1 || s.scrollHeight > s.clientHeight + 3 || s.scrollHeight > p.height + 3 }).map(t => t.dataset.n + ' «' + t.textContent + '»'));
    const over = await page.evaluate(() => {
      const t = [...document.querySelectorAll('.t')].filter(e => /^Game(Windows|Hud\.(Play|Side|Stats))/.test(e.dataset.n) && !e.dataset.n.includes('.Toast') && !e.dataset.n.includes('.List.')).map(e => [e.textContent, e.firstChild.getBoundingClientRect(), e.dataset.n.split('.')[0]]);
      const out = [];
      t.forEach(([a, p, g], i) => t.slice(i + 1).forEach(([b, q, h]) => { if (g === h && Math.min(p.right, q.right) - Math.max(p.left, q.left) > 2 && Math.min(p.bottom, q.bottom) - Math.max(p.top, q.top) > 2) out.push(a + ' / ' + b); }));
      return out;
    });
    over.forEach(t => { bad++; console.log(`${name}: texts overlap: ${t}`); });
    long.forEach(t => console.log(`${name}: text is cut: ${t}`));
    const get = n => d.items.find(i => i.n === n);
    const hit = (p, q) => p && q && p.x < q.x + q.w - 0.5 && q.x < p.x + p.w - 0.5 && p.y < q.y + q.h - 0.5 && q.y < p.y + p.h - 0.5;
    const main = ['GameTopBar.TopBar', 'GameHud.Stats.Strength.IconBox', 'GameHud.Stats.Strength.Line.Value', 'GameHud.Stats.Strength.Line.Extra', 'GameHud.Stats.Money.IconBox', 'GameHud.Stats.Money.Line.Value', 'GameHud.Stats.Money.Line.Extra', 'GameHud.Hotbar', 'GameHud.Play', 'GameHud.Side', 'GameHud.Right'].map(n => [n, get(n)]).filter(x => x[1]);
    for (const j of ['jump', 'stick']) { const r = await page.evaluate(j => { const e = document.querySelector(`[data-c=${j}]`); if (!e) return null; const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, w: r.width, h: r.height } }, j); if (r) main.push(['Roblox ' + j, r]); }
    for (let x = 0; x < main.length; x++) {
      const [n, p] = main[x];
      if (p.x < -0.5 || p.y < -0.5 || p.x + p.w > d.w + 0.5 || p.y + p.h > d.h + 0.5) { bad++; console.log(`${name}: ${n} leaves the screen`); }
      for (let y = x + 1; y < main.length; y++) if (hit(p, main[y][1]) && !(n === 'GameHud.Hotbar' && main[y][0].startsWith(n))) { bad++; console.log(`${name}: ${n} overlaps ${main[y][0]}`); }
    }
    if (d.touch) for (const i of d.items) if (/Button$|Switch$|Slider$|Option\d$/.test(i.n) && !/Details\.Slots|PlusFace/.test(i.n) && Math.min(i.w, i.h) < 38) console.log(`${name}: small touch target ${i.n} ${i.w.toFixed(0)}x${i.h.toFixed(0)}`);
    await page.screenshot({ path: path.join(out, name + '.png') });
    await page.close();
  };
  await Promise.all([1, 2, 3, 4, 5, 6].map(async () => { while (queue.length) await draw(queue.shift()); }));       // six pages at once: more do not fit into the memory
  await b.close();
  console.log('overlaps and edges:', bad);
})();
