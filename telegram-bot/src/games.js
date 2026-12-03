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
// lives: сколько попыток даётся на задание. Если потратить все,
// операция начинается заново с первого задания.
export const LEVELS = [
  { id: 'odd', lives: 3, title: 'Поиск двойника',
    desc: 'Среди одинаковых символов прячется двойник: он чуть-чуть отличается от остальных. Найди и нажми его, пока не кончился таймер. Всего 6 раундов, поле растёт с 5×5 до 7×7, а на раунд даётся от 4 до 2,5 секунды. Ошибка или опоздание проваливают попытку.' },
  { id: 'shell', lives: 3, title: 'Слежка',
    desc: 'Под одним из сейфов спрятаны секретные документы. Запомни, под каким, и следи: сейфы будут быстро меняться местами. Когда они остановятся, нажми нужный. Всего 3 раунда, и с каждым сейфов больше, а перемещения быстрее. Ошибка проваливает попытку.' },
  { id: 'math', lives: 3, title: 'Расчёт',
    desc: 'Нужно быстро рассчитать координаты. Реши 10 примеров за 55 секунд: сложение, вычитание, умножение и деление, то полегче, то посложнее. Одна ошибка, и попытка провалена.' },
  { id: 'simon', lives: 2, title: 'Код доступа',
    desc: 'Панель замка из 16 кнопок показывает код: кнопки загораются по очереди. Повтори их в том же порядке. В каждом раунде код длиннее, от 4 до 9 нажатий, и показывается быстро. Одна ошибка проваливает попытку.' },
  { id: 'pairs', lives: 2, title: 'Идентификация',
    desc: 'На столе 16 перевёрнутых улик. За ход открываешь две карточки: если они одинаковые, пара остаётся открытой. Найди все 8 пар не больше чем за 20 ходов, запоминай, где что лежит.' },
  { id: 'slide', lives: 2, title: 'Схема',
    desc: 'Схема пульта разобрана. Двигай блоки на пустое место и расставь их по порядку от 1 до 8, чтобы пустая клетка оказалась в правом нижнем углу. На всё 2 минуты.' },
  { id: 'wires', lives: 1, title: 'Детонатор',
    desc: 'Бомба тикает! На ней провода с номерами, разбросанные вразнобой. Перережь их строго по порядку: 1, 2, 3… Раунд 1: 25 проводов за 30 секунд. Раунд 2: 36 проводов за 40 секунд. Неверный провод или опоздание означают взрыв.' },
  { id: 'lights', lives: 1, title: 'Сигнализация',
    desc: 'На поле 5×5 горят красные датчики. Нажатие на клетку переключает её и соседние клетки сверху, снизу, слева и справа: горящие гаснут, погасшие загораются. Отключи все датчики. Кнопка «Сброс» возвращает поле в начальное состояние.' },
  { id: 'path', lives: 1, title: 'Маршрут',
    desc: 'Финал. Карта на несколько секунд покажет маршрут эвакуации через поле. Потом он исчезнет, и нужно пройти его по памяти: нажимай клетки по порядку, начиная со стартовой. Раунд 1: 10 клеток. Раунд 2: 14 клеток на поле побольше. Один неверный шаг проваливает попытку.' },
];

// ---------- 1. Поиск двойника ----------
const ODD_PAIRS = [
  [['М', 'Н'], ['Ш', 'Щ'], ['8', 'B'], ['b', 'd'], ['6', '9'], ['И', 'Й'], ['E', 'F'], ['O', 'Q']],   // средне
  [['З', '3'], ['О', '0'], ['p', 'q'], ['Ё', 'Е'], ['Ь', 'Ъ'], ['C', 'G'], ['R', 'P'], ['Ц', 'Щ']],   // сложно
];
const ODD_ROUNDS = [
  { cols: 5, tier: 0, sec: 4 },
  { cols: 6, tier: 0, sec: 3.5 },
  { cols: 6, tier: 1, sec: 3.5 },
  { cols: 7, tier: 1, sec: 3 },
  { cols: 7, tier: 1, sec: 3 },
  { cols: 7, tier: 1, sec: 2.5 },
];
const oddRound = (r) => {
  const cfg = ODD_ROUNDS[r];
  const pairList = ODD_PAIRS[cfg.tier];
  const pair = pairList[rnd(pairList.length)];
  const flip = rnd(2);
  const base = pair[flip], other = pair[1 - flip];
  const n = cfg.cols * cfg.cols;
  const odd = rnd(n);
  const grid = Array.from({ length: n }, (_, k) => (k === odd ? other : base));
  return { odd, pub: { round: r, rounds: ODD_ROUNDS.length, cols: cfg.cols, sec: cfg.sec, grid } };
};
const odd = {
  start(now) {
    const { odd: o, pub } = oddRound(0);
    return { state: { round: 0, odd: o, t: now }, pub };
  },
  act(s, input, now) {
    const cfg = ODD_ROUNDS[s.round];
    if (input?.timeout || now - s.t > cfg.sec * 1000 + 1500) return { state: s, res: { odd: s.odd }, failed: 'Время вышло' };
    const i = input?.i;
    if (!isInt(i, 0, cfg.cols * cfg.cols - 1)) bad('Неверная клетка');
    if (i !== s.odd) return { state: s, res: { odd: s.odd }, failed: 'Это был не двойник' };
    if (s.round === ODD_ROUNDS.length - 1) return { state: s, res: { ok: true }, solved: true };
    s.round++;
    const next = oddRound(s.round);
    s.odd = next.odd;
    s.t = now;
    return { state: s, res: { ok: true, next: next.pub } };
  },
};

// ---------- 2. Слежка (напёрстки) ----------
const SHELL_ROUNDS = [
  { cups: 3, swaps: 7, ms: 420 },
  { cups: 4, swaps: 11, ms: 330 },
  { cups: 5, swaps: 15, ms: 260 },
];
const SHELL_SHOW_MS = 1400;
const shellRound = (r) => {
  const cfg = SHELL_ROUNDS[r];
  const start = rnd(cfg.cups);
  const swaps = [];
  let pos = start;
  for (let k = 0; k < cfg.swaps; k++) {
    const a = rnd(cfg.cups);
    let b = rnd(cfg.cups - 1);
    if (b >= a) b++;
    swaps.push([a, b]);
    if (pos === a) pos = b; else if (pos === b) pos = a;
  }
  return { pos, pub: { round: r, rounds: SHELL_ROUNDS.length, cups: cfg.cups, start, swaps, ms: cfg.ms, showMs: SHELL_SHOW_MS } };
};
const shell = {
  start(now) {
    const { pos, pub } = shellRound(0);
    return { state: { round: 0, pos, t: now }, pub };
  },
  act(s, input, now) {
    const cfg = SHELL_ROUNDS[s.round];
    const i = input?.i;
    if (!isInt(i, 0, cfg.cups - 1)) bad('Неверный сейф');
    if (i !== s.pos) return { state: s, res: { pos: s.pos }, failed: 'Документы были в другом сейфе' };
    // Нельзя ответить раньше, чем закончилось перемешивание.
    if (now - s.t < SHELL_SHOW_MS + cfg.swaps * cfg.ms * 0.8) return { state: s, res: {}, failed: 'Слишком быстро' };
    if (s.round === SHELL_ROUNDS.length - 1) return { state: s, res: { ok: true }, solved: true };
    s.round++;
    const next = shellRound(s.round);
    s.pos = next.pos;
    s.t = now;
    return { state: s, res: { ok: true, next: next.pub } };
  },
};

// ---------- 3. Математический спринт ----------
const MATH_SECONDS = 55;
// Сложность примеров: 0 — лёгкий, 1 — средний, 2 — трудный. Порядок перемешивается.
const mathProblem = (tier) => {
  const r = (lo, hi) => lo + rnd(hi - lo + 1);
  const kind = rnd(3);
  if (tier === 0) {
    if (kind === 0) { const a = r(2, 20), b = r(2, 20); return [`${a} + ${b}`, a + b]; }
    if (kind === 1) { const a = r(10, 30), b = r(2, a - 2); return [`${a} − ${b}`, a - b]; }
    const a = r(2, 5), b = r(2, 9); return [`${a} × ${b}`, a * b];
  }
  if (tier === 1) {
    if (kind === 0) { const a = r(15, 89), b = r(15, 89); return [`${a} + ${b}`, a + b]; }
    if (kind === 1) { const a = r(40, 99), b = r(11, a - 5); return [`${a} − ${b}`, a - b]; }
    const a = r(6, 9), b = r(6, 12); return [`${a} × ${b}`, a * b];
  }
  if (kind === 0) { const a = r(12, 39), b = r(3, 9); return [`${a} × ${b}`, a * b]; }
  if (kind === 1) { const b = r(3, 9), q = r(6, 15); return [`${b * q} ÷ ${b}`, q]; }
  const a = r(25, 70), b = r(12, 40), c = r(5, a); return [`${a} + ${b} − ${c}`, a + b - c];
};
const math = {
  start(now) {
    const tiers = shuffle([0, 0, 0, 1, 1, 1, 1, 2, 2, 2]);
    const list = tiers.map(mathProblem);
    return {
      state: { answers: list.map((x) => x[1]), t0: now },
      pub: { problems: list.map((x) => x[0]), seconds: MATH_SECONDS },
    };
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

// ---------- 4. Код доступа: последовательность растёт с каждым раундом ----------
const SIMON_ROUNDS = [4, 5, 6, 7, 8, 9];
const SIMON_STEP_MS = 480;
const SIMON_SIZE = 16;
const simon = {
  start(now) {
    const seq = [];
    while (seq.length < SIMON_ROUNDS[SIMON_ROUNDS.length - 1]) {
      const c = rnd(SIMON_SIZE);
      if (c !== seq[seq.length - 1]) seq.push(c);
    }
    return {
      state: { seq, round: 0, t: now },
      pub: { seq: seq.slice(0, SIMON_ROUNDS[0]), rounds: SIMON_ROUNDS.length, size: SIMON_SIZE, stepMs: SIMON_STEP_MS },
    };
  },
  act(s, input, now) {
    const len = SIMON_ROUNDS[s.round];
    const seq = input?.seq;
    if (!Array.isArray(seq) || seq.length > len || !seq.every((c) => isInt(c, 0, SIMON_SIZE - 1))) bad('Неверный ход');
    const ok = seq.length === len && seq.every((c, i) => c === s.seq[i]);
    if (!ok) return { state: s, res: { ok: false }, failed: 'Неверный код доступа' };
    // Нельзя ответить быстрее, чем код был показан.
    if (now - s.t < len * SIMON_STEP_MS) return { state: s, res: { ok: false }, failed: 'Слишком быстро' };
    if (s.round === SIMON_ROUNDS.length - 1) return { state: s, res: { ok: true }, solved: true };
    s.round++;
    s.t = now;
    return { state: s, res: { ok: true, round: s.round, seq: s.seq.slice(0, SIMON_ROUNDS[s.round]) } };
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

// ---------- 7. Детонатор: провода по порядку (таблица Шульте) ----------
const WIRE_ROUNDS = [{ cols: 5, sec: 30 }, { cols: 6, sec: 40 }];
const wiresRound = (r) => {
  const { cols, sec } = WIRE_ROUNDS[r];
  const n = cols * cols;
  return { round: r, rounds: WIRE_ROUNDS.length, cols, sec, nums: shuffle([...Array(n).keys()].map((k) => k + 1)) };
};
const wires = {
  start(now) {
    const pub = wiresRound(0);
    return { state: { round: 0, nums: pub.nums, t: now }, pub };
  },
  act(s, input, now) {
    const { cols, sec } = WIRE_ROUNDS[s.round];
    const n = cols * cols;
    if (input?.timeout || now - s.t > (sec + 2) * 1000) return { state: s, res: {}, failed: 'Время вышло. БУМ!' };
    const taps = input?.taps;
    if (!Array.isArray(taps) || !taps.length || taps.length > n || !taps.every((i) => isInt(i, 0, n - 1))) bad('Неверные ходы');
    const wrong = taps.findIndex((i, k) => s.nums[i] !== k + 1);
    if (wrong >= 0) return { state: s, res: { wrong }, failed: 'Не тот провод. БУМ!' };
    if (taps.length < n) bad('Перережь все провода');
    if (now - s.t < n * 120) return { state: s, res: {}, failed: 'Слишком быстро' };
    if (s.round === WIRE_ROUNDS.length - 1) return { state: s, res: { ok: true }, solved: true };
    s.round++;
    const next = wiresRound(s.round);
    s.nums = next.nums;
    s.t = now;
    return { state: s, res: { ok: true, next } };
  },
};

// ---------- 6. Пятнашки 3×3 ----------
const SLIDE_N = 3;
const SLIDE_SECONDS = 120;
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
  start(now) {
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
    return { state: { b, t0: now }, pub: { n: SLIDE_N, board: b, seconds: SLIDE_SECONDS } };
  },
  act(s, input, now) {
    if (input?.timeout || now - s.t0 > (SLIDE_SECONDS + 3) * 1000) {
      return { state: s, res: {}, failed: 'Время вышло' };
    }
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

// ---------- 9. Маршрут: пройти путь по памяти ----------
const PATH_ROUNDS = [{ cols: 6, len: 10, showMs: 4000 }, { cols: 7, len: 14, showMs: 4500 }];
const makePath = (cols, len) => {
  for (;;) {
    const path = [rnd(cols * cols)];
    while (path.length < len) {
      const opts = neighbors(path[path.length - 1], cols, cols).filter((k) => !path.includes(k));
      if (!opts.length) break;
      path.push(opts[rnd(opts.length)]);
    }
    if (path.length === len) return path;
  }
};
const pathRound = (r) => {
  const { cols, len, showMs } = PATH_ROUNDS[r];
  return { round: r, rounds: PATH_ROUNDS.length, cols, showMs, path: makePath(cols, len) };
};
const path = {
  start(now) {
    const pub = pathRound(0);
    return { state: { round: 0, path: pub.path, t: now }, pub };
  },
  act(s, input, now) {
    const { cols, len, showMs } = PATH_ROUNDS[s.round];
    const taps = input?.taps;
    if (!Array.isArray(taps) || !taps.length || taps.length > len || !taps.every((i) => isInt(i, 0, cols * cols - 1))) bad('Неверные ходы');
    const wrong = taps.findIndex((i, k) => i !== s.path[k]);
    if (wrong >= 0) return { state: s, res: { path: s.path }, failed: 'Ты сбился с маршрута' };
    if (taps.length < len) bad('Пройди маршрут до конца');
    if (now - s.t < showMs) return { state: s, res: {}, failed: 'Слишком быстро' };
    if (s.round === PATH_ROUNDS.length - 1) return { state: s, res: { ok: true }, solved: true };
    s.round++;
    const next = pathRound(s.round);
    s.path = next.path;
    s.t = now;
    return { state: s, res: { ok: true, next } };
  },
};

export const GAMES = { odd, shell, math, simon, pairs, slide, wires, lights, path };
