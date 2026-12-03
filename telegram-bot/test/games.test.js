import assert from 'node:assert/strict';
import { GAMES, LEVELS, BadInput } from '../src/games.js';

const clone = (o) => JSON.parse(JSON.stringify(o));
let now = 1_000_000;
function run(id, solver, rounds = 50) {
  for (let r = 0; r < rounds; r++) {
    let { state, pub } = GAMES[id].start(now);
    state = clone(state);
    const act = (input, dt = 0) => { now += dt; const o = GAMES[id].act(clone(state), input, now); state = o.state; return o; };
    const out = solver(state, pub, act);
    assert.ok(out.solved, `${id}: not solved (${out.failed})`);
  }
  console.log('ok', id);
}
const throwsBad = (f) => assert.throws(f, BadInput);

assert.equal(LEVELS.length, Object.keys(GAMES).length);

run('odd', (s, p, act) => { let o; for (;;) { o = act({ i: s.odd }, 1000); if (o.solved || o.failed) return o; s = o.state; } });
{ const { state } = GAMES.odd.start(now); assert.ok(GAMES.odd.act(state, { i: (state.odd + 1) % 25 }, now + 100).failed, 'odd wrong'); }
{ const { state } = GAMES.odd.start(now); assert.ok(GAMES.odd.act(state, { i: state.odd }, now + 9000).failed, 'odd late'); }
{ const { state, pub } = GAMES.odd.start(now); assert.equal(pub.grid.filter((x) => x === pub.grid[state.odd]).length, 1, 'one odd'); }
run('shell', (s, p, act) => { let o; for (;;) { o = act({ i: s.pos }, 8000); if (o.solved || o.failed) return o; s = o.state; } });
{ const { state, pub } = GAMES.shell.start(now); let pos = pub.start; for (const [a, b] of pub.swaps) { if (pos === a) pos = b; else if (pos === b) pos = a; } assert.equal(pos, state.pos, 'shell replay'); }
{ const { state } = GAMES.shell.start(now); assert.ok(GAMES.shell.act(state, { i: (state.pos + 1) % 3 }, now + 8000).failed, 'shell wrong'); }
{ const { state } = GAMES.shell.start(now); assert.ok(GAMES.shell.act(state, { i: state.pos }, now + 500).failed, 'shell too fast'); }
run('math', (s, p, act) => act({ answers: s.answers }, 20000));
run('simon', (s, p, act) => { let seq = p.seq, o; for (;;) { o = act({ seq }, 6000); if (o.solved || o.failed) return o; seq = o.res.seq; } });
{ const { state, pub } = GAMES.simon.start(now); const o = GAMES.simon.act(state, { seq: pub.seq.map((c) => (c + 1) % 16) }, now + 5000); assert.ok(o.failed, 'simon wrong'); }
{ const { state } = GAMES.slide.start(now); assert.ok(GAMES.slide.act(state, { moves: [] }, now + 200000).failed, 'slide timeout'); }
run('pairs', (s, p, act) => {
  const pos = {}; s.cards.forEach((c, i) => (pos[c] ||= []).push(i)); let o;
  for (const [a, b] of Object.values(pos)) { act({ i: a }); o = act({ i: b }); }
  return o;
});
run('slide', (s, p, act) => {
  // BFS solver
  const n = 3, key = (b) => b.join(','), goal = '1,2,3,4,5,6,7,8,0';
  const prev = new Map([[key(p.board), null]]); let q = [p.board];
  while (q.length) { const nq = []; for (const b of q) { if (key(b) === goal) { q = []; break; }
    const e = b.indexOf(0), x = e % n, y = (e / n) | 0;
    for (const [dx, dy] of [[1,0],[-1,0],[0,1],[0,-1]]) { const nx = x+dx, ny = y+dy; if (nx<0||ny<0||nx>=n||ny>=n) continue;
      const t = ny*n+nx, nb = [...b]; nb[e] = b[t]; nb[t] = 0; const k = key(nb); if (!prev.has(k)) { prev.set(k, [key(b), b[t]]); nq.push(nb); } } }
    if (q.length) q = nq; }
  const moves = []; let k = goal; while (prev.get(k)) { const [pk, tile] = prev.get(k); moves.unshift(tile); k = pk; }
  throwsBad(() => GAMES.slide.act(clone(s), { moves: moves.slice(0, -1) }));
  throwsBad(() => GAMES.slide.act(clone(s), { moves: [99] }));
  return act({ moves });
}, 20);
run('lights', (s, p, act) => {
  // Light chasing + brute force of first row (2^5)
  const N = 5;
  for (let m = 0; m < 32; m++) {
    const b = [...p.board], pr = [];
    const press = (i) => { pr.push(i); for (const k of [i, i-N, i+N]) if (k>=0&&k<N*N) b[k]^=1; if (i%N) b[i-1]^=1; if (i%N!==N-1) b[i+1]^=1; };
    for (let x = 0; x < N; x++) if (m >> x & 1) press(x);
    for (let y = 1; y < N; y++) for (let x = 0; x < N; x++) if (b[(y-1)*N+x]) press(y*N+x);
    if (b.every((v) => !v)) { throwsBad(() => GAMES.lights.act(clone(s), { presses: [] })); return act({ presses: pr }); }
  }
  throw new Error('unsolvable');
});
run('wires', (s, p, act) => { let o; for (;;) { const taps = s.nums.map((v, i) => [v, i]).sort((a, b) => a[0] - b[0]).map((x) => x[1]); o = act({ taps }, 10000); if (o.solved || o.failed) return o; s = o.state; } });
run('path', (s, p, act) => { let o; for (;;) { o = act({ taps: s.path }, 6000); if (o.solved || o.failed) return o; s = o.state; } });
{ const { state } = GAMES.wires.start(now); const i = state.nums.indexOf(2); assert.ok(GAMES.wires.act(state, { taps: [i] }, now + 1000).failed, 'wires wrong'); }
{ const { state } = GAMES.wires.start(now); assert.ok(GAMES.wires.act(state, { timeout: true }, now + 1000).failed, 'wires timeout'); }
{ const { state } = GAMES.path.start(now); const t = [...state.path]; t[3] = t[1]; assert.ok(GAMES.path.act(state, { taps: t }, now + 6000).failed, 'path wrong'); }
{ const { state } = GAMES.path.start(now); assert.ok(GAMES.path.act(state, { taps: state.path }, now + 100).failed, 'path fast'); }
{ for (let k = 0; k < 200; k++) { const { pub } = GAMES.path.start(now); for (let j = 1; j < pub.path.length; j++) { const a = pub.path[j - 1], b = pub.path[j]; assert.ok(Math.abs(a - b) === 6 || (Math.abs(a - b) === 1 && Math.floor(a / 6) === Math.floor(b / 6)), 'path adjacency'); } assert.equal(new Set(pub.path).size, pub.path.length); } }
// Отрицательные сценарии
{ let { state } = GAMES.math.start(now); assert.ok(GAMES.math.act(state, { answers: state.answers }, now + 60000).failed); }
{ let { state, pub } = GAMES.simon.start(now); assert.ok(GAMES.simon.act(state, { seq: pub.seq }, now + 100).failed, 'too fast'); }
assert.ok(LEVELS.every((l) => [1, 2, 3].includes(l.lives)), 'lives');
{ let { state } = GAMES.pairs.start(); let o; for (let k = 0; k < 20; k++) { const pos = {}; state.cards.forEach((c, i) => (pos[c] ||= []).push(i));
    const [a] = Object.values(pos).find(([x]) => !state.matched[x]); const b = state.cards.findIndex((c, i) => c !== state.cards[a] && !state.matched[i]);
    GAMES.pairs.act(state, { i: a }); o = GAMES.pairs.act(state, { i: b }); }
  assert.ok(o.failed, 'pairs move limit'); }
console.log('ALL GAME TESTS PASSED');
