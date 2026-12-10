// Markdown от ИИ -> HTML для Telegram (жирный, курсив, код, заголовки, списки).
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

export function mdToHtml(md) {
  const blocks = [];
  // блоки кода прячем, чтобы внутри ничего не форматировать
  let s = md.replace(/```[a-zA-Z0-9]*\n?([\s\S]*?)```/g, (_, code) => {
    blocks.push(`<pre>${esc(code.trimEnd())}</pre>`);
    return `\u0000${blocks.length - 1}\u0000`;
  });
  s = esc(s);
  s = s
    .replace(/^[ \t]*#{1,6}[ \t]+(.+?)[ \t]*#*[ \t]*$/gm, "<b>$1</b>")
    .replace(/^[ \t]*[-*][ \t]+/gm, "• ")
    .replace(/^[ \t]*---+[ \t]*$/gm, "")
    .replace(/\*\*(.+?)\*\*/g, "<b>$1</b>")
    .replace(/__(.+?)__/g, "<b>$1</b>")
    .replace(/(^|[^*\w])\*(?!\s)([^*\n]+?)\*(?!\w)/g, "$1<i>$2</i>")
    .replace(/`([^`\n]+)`/g, "<code>$1</code>")
    .replace(/\|\|(.+?)\|\|/g, "<tg-spoiler>$1</tg-spoiler>")
    .replace(/\\\(|\\\)|\\\[|\\\]/g, "")
    .replace(/\n{3,}/g, "\n\n");
  return s.replace(/\u0000(\d+)\u0000/g, (_, i) => blocks[i]).trim();
}

// Запасной вариант, если Telegram не принял HTML.
export function mdToPlain(md) {
  return md
    .replace(/```[a-zA-Z0-9]*\n?/g, "")
    .replace(/^[ \t]*#{1,6}[ \t]+/gm, "")
    .replace(/\*\*(.+?)\*\*/g, "$1")
    .replace(/__(.+?)__/g, "$1")
    .replace(/`([^`\n]+)`/g, "$1")
    .replace(/\|\|(.+?)\|\|/g, "$1")
    .replace(/^[ \t]*[-*][ \t]+/gm, "• ");
}
