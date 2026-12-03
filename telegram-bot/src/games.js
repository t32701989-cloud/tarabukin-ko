// Логика мини-игр. Всё, что нельзя показывать игроку (загаданное число,
// раскладка карт, мины), хранится только в `state` на сервере.
// Клиент получает `pub` и присылает ходы, а сервер их проверяет.

export const rnd = (n) => {
  const a = new Uint32Array(1);
  crypto.getRandomValues(a);
  return a[0] % n;
};

const shuffle = (arr) => {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = rnd(i + 1);
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
};

export class BadInput extends Error {}
const bad = (msg) => { throw new BadInput(msg); };
const isInt = (v, min, max) => Number.isInteger(v) && v >= min && v <= max;

// Описание уровней в порядке сложности.
export const LEVELS = [
  { id: 'guess', title: 'Перехват', desc: 'Найди частоту вражеского передатчика от 1 до 100 МГц. После каждого сканирования узнаешь, выше она или ниже. Есть 10 попыток.' },
  { id: 'cipher', title: 'Дешифровка', desc: 'Перехваченное сообщение зашифровано сдвигом букв. Подбери сдвиг, при котором текст станет читаемым. Есть 3 попытки.' },
  { id: 'math', title: 'Расчёт', desc: 'Реши 10 примеров за 45 секунд без единой ошибки.' },
  { id: 'simon', title: 'Код доступа', desc: 'Кнопки панели загорятся по очереди. Запомни порядок из 7 шагов и повтори его.' },
  { id: 'pairs', title: 'Идентификация', desc: 'Найди все 8 пар улик, сделав не больше 20 ходов.' },
  { id: 'slide', title: 'Схема', desc: 'Восстанови схему: расставь блоки по порядку от 1 до 8.' },
  { id: 'bulls', title: 'Сейф', desc: 'Подбери код из 4 разных цифр за 10 попыток. ● означает, что цифра стоит на своём месте. ○ означает, что цифра есть в коде, но стоит в другом месте.' },
  { id: 'lights', title: 'Сигнализация', desc: 'Нажатие на датчик переключает его и соседние датчики сверху, снизу, слева и справа. Отключи все датчики.' },
  { id: 'mines', title: 'Минное поле', desc: 'Поле 10×10, на нём 16 мин. Открой все безопасные клетки. Одна ошибка, и задание начинается заново.' },
];

// ---------- 1. Угадай число ----------
const guess = {
  start() {
    return { state: { n: rnd(100) + 1, left: 10 }, pub: { max: 100, left: 10 } };
  },
  act(s, input) {
    const n = input?.n;
    if (!isInt(n, 1, 100)) bad('Введите число от 1 до 100');
    s.left--;
    if (n === s.n) return { state: s, res: { hint: 'win', left: s.left }, solved: true };
    const res = { hint: n < s.n ? 'up' : 'down', left: s.left };
    if (s.left <= 0) return { state: s, res: { ...res, answer: s.n }, failed: 'Попытки закончились' };
    return { state: s, res };
  },
};

// ---------- 2. Дешифровка (шифр Цезаря) ----------
export const ALPHABET = 'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ';
const PHRASES = [
  'АГЕНТ ВЫШЕЛ НА СВЯЗЬ', 'ВСТРЕЧА В ПОЛНОЧЬ У МОСТА', 'КЛЮЧ СПРЯТАН ПОД КАМНЕМ', 'ГРУЗ ПРИБУДЕТ НА РАССВЕТЕ',
  'ПАРОЛЬ СМЕНИЛСЯ ВЧЕРА', 'ЦЕЛЬ НАХОДИТСЯ В ПОРТУ', 'ЖДИ СИГНАЛА С БАШНИ', 'КУРЬЕР ОПАЗДЫВАЕТ НА ЧАС',
];
const caesar = (text, shift) => [...text].map((ch) => {
  const k = ALPHABET.indexOf(ch);
  return k < 0 ? ch : ALPHABET[(k + shift + ALPHABET.length) % ALPHABET.length];
}).join('');
const cipher = {
  start() {
    const shift = rnd(ALPHABET.length - 3) + 2; // 2..31
    const text = PHRASES[rnd(PHRASES.length)];
    return { state: { shift, left: 3 }, pub: { cipher: caesar(text, shift), alphabet: ALPHABET, left: 3 } };
  },
  act(s, input) {
    const shift = input?.shift;
    if (!isInt(shift, 0, ALPHABET.length - 1)) bad('Неверный сдвиг');
    s.left--;
    if (shift === s.shift) return { state: s, res: { ok: true, left: s.left }, solved: true };
    if (s.left <= 0) return { state: s, res: { ok: false, left: 0 }, failed: 'Сообщение осталось нерасшифрованным' };
    return { state: s, res: { ok: false, left: s.left } };
  },
};

// ---------- 3. Математический спринт ----------
const MATH_SECONDS = 45;
const math = {
  start(now) {
    const problems = [];
    const answers = [];
    for (let i = 0; i < 10; i++) {
      const t = i < 4 ? i % 2 : rnd(3);
      let a, b, op, ans;
      if (t === 0) { a = rnd(80) + 10; b = rnd(80) + 10; op = '+'; ans = a + b; }
      else if (t === 1) { a = rnd(80) + 20; b = rnd(a - 5) + 3; op = '−'; ans = a - b; }
      else { a = rnd(11) + 2; b = rnd(11) + 2; op = '×'; ans = a * b; }
      problems.push(`${a} ${op} ${b}`);
      answers.push(ans);
    }
    return { state: { answers, t0: now }, pub: { problems, seconds: MATH_SECONDS } };
  },
  act(s, input, now) {
    const ans = input?.answers;
    if (!Array.isArray(ans) || ans.length !== s.answers.length) bad('Нужно ответить на все примеры');
    const wrong = [];
    s.answers.forEach((v, i) => { if (Number(ans[i]) !== v) wrong.push(i); });
    const late = now - s.t0 > (MATH_SECONDS + 3) * 1000;
    if (late) return { state: s, res: { wrong, late }, failed: 'Время вышло' };
    if (wrong.length) return { state: s, res: { wrong }, failed: `Ошибок: ${wrong.length}` };
    return { state: s, res: { wrong }, solved: true };
  },
};

// ---------- 3. Запомни последовательность ----------
const SIMON_LEN = 7;
const SIMON_STEP_MS = 650;
const simon = {
  start(now) {
    const seq = [];
    while (seq.length < SIMON_LEN) {
      const c = rnd(9);
      if (c !== seq[seq.length - 1]) seq.push(c);
    }
    return { state: { seq, t0: now }, pub: { seq, size: 9, stepMs: SIMON_STEP_MS } };
  },
  act(s, input, now) {
    const seq = input?.seq;
    if (!Array.isArray(seq) || seq.length > SIMON_LEN || !seq.every((c) => isInt(c, 0, 8))) bad('Неверный ход');
    const ok = seq.length === SIMON_LEN && seq.every((c, i) => c === s.seq[i]);
    // Нельзя ответить быстрее, чем последовательность была показана.
    const tooFast = now - s.t0 < SIMON_LEN * SIMON_STEP_MS;
    if (!ok) return { state: s, res: { ok: false, seq: s.seq }, failed: 'Последовательность не совпала' };
    if (tooFast) return { state: s, res: { ok: false }, failed: 'Слишком быстро' };
    return { state: s, res: { ok: true }, solved: true };
  },
};

// ---------- 4. Найди пары ----------
const PAIR_ICONS = ['📡', '🔑', '💣', '🕶️', '🛰️', '🧬', '💼', '🔒'];
const PAIRS_MAX_MOVES = 20;
const pairs = {
  start() {
    const cards = shuffle([...PAIR_ICONS, ...PAIR_ICONS]);
    return {
      state: { cards, matched: cards.map(() => false), open: null, moves: 0 },
      pub: { n: cards.length, maxMoves: PAIRS_MAX_MOVES },
    };
  },
  act(s, input) {
    const i = input?.i;
    if (!isInt(i, 0, s.cards.length - 1) || s.matched[i] || s.open === i) bad('Эту карточку нельзя открыть');
    if (s.open === null) {
      s.open = i;
      return { state: s, res: { i, v: s.cards[i], moves: s.moves } };
    }
    const j = s.open;
    s.open = null;
    s.moves++;
    const match = s.cards[i] === s.cards[j];
    if (match) s.matched[i] = s.matched[j] = true;
    const res = { i, v: s.cards[i], j, vj: s.cards[j], match, moves: s.moves };
    if (s.matched.every(Boolean)) return { state: s, res, solved: true };
    if (s.moves >= PAIRS_MAX_MOVES) return { state: s, res, failed: 'Ходы закончились' };
    return { state: s, res };
  },
};

// ---------- 5. Быки и коровы ----------
const bulls = {
  start() {
    const secret = shuffle([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]).slice(0, 4).join('');
    return { state: { secret, left: 10 }, pub: { len: 4, left: 10 } };
  },
  act(s, input) {
    const g = String(input?.g ?? '');
    if (!/^\d{4}$/.test(g) || new Set(g).size !== 4) bad('Нужно 4 разные цифры');
    s.left--;
    let b = 0, c = 0;
    for (let k = 0; k < 4; k++) {
      if (g[k] === s.secret[k]) b++;
      else if (s.secret.includes(g[k])) c++;
    }
    const res = { g, bulls: b, cows: c, left: s.left };
    if (b === 4) return { state: s, res, solved: true };
    if (s.left <= 0) return { state: s, res: { ...res, answer: s.secret }, failed: 'Попытки закончились' };
    return { state: s, res };
  },
};

// ---------- 6. Пятнашки 3×3 ----------
const SLIDE_N = 3;
const neighbors = (i, w, h) => {
  const x = i % w, y = Math.floor(i / w), out = [];
  if (y > 0) out.push(i - w);
  if (y < h - 1) out.push(i + w);
  if (x > 0) out.push(i - 1);
  if (x < w - 1) out.push(i + 1);
  return out;
};
const slideSolved = (b) => b.every((v, i) => v === (i === b.length - 1 ? 0 : i + 1));
const slide = {
  start() {
    const size = SLIDE_N * SLIDE_N;
    let b;
    do {
      b = [...Array(size - 1).keys()].map((k) => k + 1).concat(0);
      let empty = size - 1, prev = -1;
      for (let k = 0; k < 300; k++) {
        const opts = neighbors(empty, SLIDE_N, SLIDE_N).filter((p) => p !== prev);
        const p = opts[rnd(opts.length)];
        [b[empty], b[p]] = [b[p], b[empty]];
        prev = empty;
        empty = p;
      }
    } while (slideSolved(b));
    return { state: { b }, pub: { n: SLIDE_N, board: b } };
  },
  act(s, input) {
    const moves = input?.moves;
    if (!Array.isArray(moves) || moves.length > 10000) bad('Неверные ходы');
    const b = [...s.b];
    for (const tile of moves) {
      const p = b.indexOf(tile), e = b.indexOf(0);
      if (!isInt(tile, 1, b.length - 1) || !neighbors(e, SLIDE_N, SLIDE_N).includes(p)) bad('Неверный ход');
      [b[e], b[p]] = [b[p], b[e]];
    }
    if (!slideSolved(b)) bad('Плитки ещё не на местах');
    return { state: s, res: { moves: moves.length }, solved: true };
  },
};

// ---------- 7. Выключи свет 5×5 ----------
const LN = 5;
const press = (b, i) => {
  b[i] ^= 1;
  for (const k of neighbors(i, LN, LN)) b[k] ^= 1;
};
const lights = {
  start() {
    let b;
    do {
      b = Array(LN * LN).fill(0);
      for (let k = 0; k < 10; k++) press(b, rnd(LN * LN));
    } while (b.every((v) => v === 0));
    return { state: { b }, pub: { n: LN, board: b } };
  },
  act(s, input) {
    const presses = input?.presses;
    if (!Array.isArray(presses) || presses.length > 5000) bad('Неверные ходы');
    const b = [...s.b];
    for (const i of presses) {
      if (!isInt(i, 0, LN * LN - 1)) bad('Неверный ход');
      press(b, i);
    }
    if (!b.every((v) => v === 0)) bad('Ещё горят огни');
    return { state: s, res: { presses: presses.length }, solved: true };
  },
};

// ---------- 8. Сапёр 10×10, 16 мин ----------
const MW = 10, MH = 10, MM = 16;
const around = (i) => {
  const x = i % MW, y = Math.floor(i / MW), out = [];
  for (let dy = -1; dy <= 1; dy++)
    for (let dx = -1; dx <= 1; dx++) {
      if (!dx && !dy) continue;
      const nx = x + dx, ny = y + dy;
      if (nx >= 0 && nx < MW && ny >= 0 && ny < MH) out.push(ny * MW + nx);
    }
  return out;
};
const mines = {
  start() {
    return { state: { mines: null, open: Array(MW * MH).fill(0) }, pub: { w: MW, h: MH, m: MM } };
  },
  act(s, input) {
    const i = input?.i;
    if (!isInt(i, 0, MW * MH - 1)) bad('Неверная клетка');
    if (!s.mines) {
      // Первый клик всегда безопасен: мины не ставятся рядом с ним.
      const safe = new Set([i, ...around(i)]);
      const cells = shuffle([...Array(MW * MH).keys()].filter((k) => !safe.has(k)));
      s.mines = Array(MW * MH).fill(0);
      for (const k of cells.slice(0, MM)) s.mines[k] = 1;
    }
    if (s.open[i]) return { state: s, res: { open: [] } };
    if (s.mines[i]) {
      const all = s.mines.flatMap((v, k) => (v ? [k] : []));
      return { state: s, res: { boom: i, mines: all, open: [] }, failed: 'Подорвался на мине' };
    }
    const opened = [];
    const stack = [i];
    while (stack.length) {
      const k = stack.pop();
      if (s.open[k] || s.mines[k]) continue;
      s.open[k] = 1;
      const c = around(k).reduce((acc, q) => acc + s.mines[q], 0);
      opened.push([k, c]);
      if (c === 0) stack.push(...around(k));
    }
    const openCount = s.open.reduce((a, v) => a + v, 0);
    if (openCount === MW * MH - MM) return { state: s, res: { open: opened }, solved: true };
    return { state: s, res: { open: opened } };
  },
};

export const GAMES = { guess, cipher, math, simon, pairs, bulls, slide, lights, mines };
