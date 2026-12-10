// Чертежи: ИИ присылает SVG в блоке ```svg ... ```, здесь мы его достаём и превращаем в PNG.
import { initWasm, Resvg } from "@resvg/resvg-wasm";
import resvgWasm from "@resvg/resvg-wasm/index_bg.wasm";
import fontData from "../fonts/DejaVuSans.ttf";

let ready = null;
const font = new Uint8Array(fontData);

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

// Убираем то, что не нужно для картинки (скрипты, внешние ссылки), и задаём шрифт с кириллицей.
function sanitize(svg) {
  let s = svg
    .replace(/<script[\s\S]*?<\/script>/gi, "")
    .replace(/<foreignObject[\s\S]*?<\/foreignObject>/gi, "")
    .replace(/\s(?:xlink:)?href="(?:https?:)?\/\/[^"]*"/gi, "");
  if (!/xmlns=/.test(s)) s = s.replace(/<svg/i, '<svg xmlns="http://www.w3.org/2000/svg"');
  return s;
}

export async function svgToPng(svg) {
  if (!ready) ready = initWasm(resvgWasm);
  await ready;
  const resvg = new Resvg(sanitize(svg), {
    background: "#ffffff",
    fitTo: { mode: "width", value: 1600 },
    font: { fontBuffers: [font], defaultFontFamily: "DejaVu Sans", sansSerifFamily: "DejaVu Sans", loadSystemFonts: false },
  });
  const png = resvg.render().asPng();
  return png;
}
