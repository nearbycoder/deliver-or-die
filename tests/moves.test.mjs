// Movement, checked by what the courier's body does rather than by internal state alone.
import test from 'node:test'; import assert from 'node:assert/strict'; import { boot, B } from './sim.mjs';
const S = ['ground', 'air', 'slide', 'roll', 'path', 'wall', 'climb', 'hang', 'swing', 'glide', 'swim', 'tumble', 'ride', 'upwall'];
const g = await boot({ seed: 7 }); g.poke(3, 11); g.step(5); g.x.dd_tune(g.w, 0, 1, 1); g.deed(3, 0);
function go(at, yaw, script) {
  g.held = 0; g.mx = g.my = 0; g.pitch = -0.2; g.poke(0, ...at); g.yaw = yaw; g.poke(8, yaw); g.step(30); const seen = new Set(), from = g.pos; let top = -99;
  script((n = 1, press = 0) => { for (let i = 0; i < n; i++) { g.step(1, i ? 0 : press); g.draw(); seen.add(S[g.hud[21]]); top = Math.max(top, g.hud[47]); } }); const p = g.pos; return { seen, rise: top - from[1], far: Math.hypot(p[0] - from[0], p[2] - from[2]), p, from };
}
const run = (t, press, n) => { g.my = 1; g.held = B.SPRINT; t(20); t(1, press); g.held |= press; t(n); };
test('walks and sprints at sensible speeds', () => { const a = go([612, 0.2, 452], Math.PI, t => { g.my = 1; t(60); }).far, b = go([612, 0.2, 470], 0, t => { g.my = 1; g.held = B.SPRINT; t(120); }).far / 2; assert(a > 3.5 && a < 6.5, `walk ${a}`); assert(b > 6.2 && b < 10, `sprint ${b}`); });
test('jumps higher than a kerb and lower than a house', () => { const r = go([612, 0.2, 452], 0, t => { t(1, B.JUMP); g.held = B.JUMP; t(60); }); assert(r.rise > 1.2 && r.rise < 2.4, `${r.rise}`); });
test('slides', () => assert(go([612, 0.2, 470], 0, t => { g.my = 1; g.held = B.SPRINT; t(50); g.held |= B.CROUCH; t(1, B.CROUCH); t(40); }).seen.has('slide')));
test('runs up a wall and reaches the depot roof', () => assert(go([612, 0.2, 434], 0, t => run(t, B.JUMP, 120)).rise > 3));
test('climbs a ladder', () => { const r = go([600.6, 0.2, 420], -Math.PI / 2, t => { g.my = 1; t(30); t(1, B.JUMP); g.held = B.JUMP; t(240); }); assert(r.seen.has('climb') && r.rise > 4, JSON.stringify([[...r.seen], r.rise])); });
test('wall runs, then kicks off', () => assert(go([653.3, 0.2, 456], -0.15, t => { run(t, B.JUMP, 50); t(1, B.JUMP); t(30); }).seen.has('wall')));
test('swings from the grapple', () => { g.poke(10, 3); assert(go([612, 0.2, 445], 0, t => { g.pitch = 0.2; t(5); t(1, B.GRAPPLE); g.held = B.GRAPPLE; g.my = 1; t(100); }).seen.has('swing')); });
test('glides much further than it falls', () => { const r = go([612, 30, 452], 0, t => { g.my = 1; t(20); t(1, B.JUMP); g.held = B.JUMP; t(90); }); assert(r.seen.has('glide') && r.far > 5); });
test('a long fall tumbles and the courier gets up again', () => { const r = go([612, 16, 452], 0, t => t(300)); assert(r.seen.has('tumble')); g.step(120); g.draw(); assert.equal(g.hud[21], 0); });
test('holding crouch turns a fall into a roll', () => { const r = go([612, 9, 452], 0, t => { g.my = 1; g.held = B.CROUCH; t(120); }); assert(r.seen.has('roll') && !r.seen.has('tumble')); });
test('swims, and climbs out at the quay', () => { assert(go([500, 1, 1085], Math.PI, t => { g.my = 1; t(200); }).seen.has('swim')); assert(go([500, -1, 1076], 0, t => { g.my = 1; t(100); t(1, B.JUMP); g.held = B.JUMP; t(200); }).p[1] > -0.4, "back on the quay"); });
test('never falls out of the world', () => { const r = go([612, 0.2, 452], 0, t => t(1)); for (let i = 0; i < 24; i++) { const x = 40 + (i * 397) % 1070, z = 40 + (i * 613) % 1000; g.poke(0, x, 60, z); g.mx = g.my = 0; g.held = 0; g.step(420); const p = g.pos; assert(p.every(Number.isFinite) && p[1] > -8.2, `${x},${z} -> ${p}`); } assert(r); });
