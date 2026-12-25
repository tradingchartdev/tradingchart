// Takes the site's pictures from the web build of the samples:
//   flutter test && flutter build web --base-href /live/ && node tool/shots.mjs [names]
// Needs Google Chrome (or CHROME=path) and node 22. Writes build/shots/*.png.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { extname, join } from 'node:path';

const chromePath = process.env.CHROME
  ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const lists = JSON.parse(readFileSync('build/lists.json', 'utf8'));
const big = new Set(['trading_screen', 'trading_app', 'watchlist', 'split_charts',
  'own_buttons', 'open_symbol', 'translation', 'chart_scaffold']);

// name, address, width, height, pixels per point, clicks (or moves: [x, y, 'move'])
// before the picture
const small = (kind, id) => ({ name: `${kind}_${id}`, ask: `${kind}=${id}`, w: 480, h: 300, dpr: 2 });
const sample = (id, more = {}) => ({
  name: id, ask: `sample=${id}`, ...(big.has(id) ? { w: 1280, h: 800, dpr: 1.5 } : { w: 960, h: 600, dpr: 2 }), ...more,
});
const all = [
  ...lists.samples.map((id) => sample(id)),
  ...JSON.parse(readFileSync('tool/extra_shots.json', 'utf8'))
    .map(({ name, of, ...more }) => ({ ...sample(of, more), name })),
  ...lists.types.map((id) => small('type', id)),
  ...lists.indicators.map((e) => small('indicator', e.id)),
  ...lists.tools.flatMap((f) => Object.keys(f.tools)).map((id) => small('tool', id)),
];
const wanted = process.argv.slice(2);
const jobs = all.filter((j) => !wanted.length || wanted.some((w) => j.name.startsWith(w)));

const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.otf': 'font/otf', '.ttf': 'font/ttf' };
const server = createServer((q, a) => {
  const path = new URL(q.url, 'http://x').pathname.replace(/^\/live\//, '').replaceAll('..', '') || 'index.html';
  try {
    const body = readFileSync(join('build/web', path));
    a.writeHead(200, { 'content-type': types[extname(path)] ?? 'application/octet-stream' }).end(body);
  } catch { a.writeHead(404).end(); }
}).listen(0, '127.0.0.1');
await new Promise((r) => server.once('listening', r));
const site = `http://127.0.0.1:${server.address().port}/live/`;

const profile = mkdtempSync(join(tmpdir(), 'shots-'));
const chrome = spawn(chromePath, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  '--no-first-run', '--hide-scrollbars', '--disable-extensions', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
const address = await new Promise((r) => {
  let text = '';
  chrome.stderr.on('data', (d) => { text += d; const m = /ws:\/\/\S+/.exec(text); if (m) r(m[0]); });
});
const socket = new WebSocket(address);
await new Promise((r) => { socket.onopen = r; });
let next = 0;
const waiting = new Map();
socket.onmessage = ({ data }) => {
  const m = JSON.parse(data);
  const w = waiting.get(m.id);
  if (!w) return;
  waiting.delete(m.id);
  m.error ? w.no(new Error(m.error.message)) : w.yes(m.result);
};
const send = (method, params = {}, sessionId) => new Promise((yes, no) => {
  waiting.set(++next, { yes, no });
  socket.send(JSON.stringify({ id: next, method, params, sessionId }));
});
const wait = (ms) => new Promise((r) => { setTimeout(r, ms); });

async function take({ name, ask, w, h, dpr, clicks = [], phone = false }) {
  const { browserContextId } = await send('Target.createBrowserContext');
  const { targetId } = await send('Target.createTarget', { url: 'about:blank', browserContextId });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const tab = (m, p) => send(m, p, sessionId);
  await tab('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: dpr, mobile: phone });
  await tab('Emulation.setFocusEmulationEnabled', { enabled: true }); // menus close without it
  await tab('Page.navigate', { url: `${site}?${ask}` });
  for (let i = 0; i < 100; i++) {
    await wait(150);
    const r = await tab('Runtime.evaluate', { expression: "document.title.includes('live')" });
    if (r.result.value) break;
    if (i === 99) throw new Error(`${name} did not start`);
  }
  await wait(3500); // fonts, and live prices that move
  for (const [x, y, move] of clicks) {
    await tab('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
    await wait(300);
    for (const type of move ? [] : ['mousePressed', 'mouseReleased']) {
      await tab('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
    }
    await wait(900);
  }
  const { data } = await tab('Page.captureScreenshot', { format: 'png' });
  writeFileSync(`build/shots/${name}.png`, Buffer.from(data, 'base64'));
  await send('Target.disposeBrowserContext', { browserContextId });
}

mkdirSync('build/shots', { recursive: true });
try {
  const queue = [...jobs];
  await Promise.all(Array.from({ length: 6 }, async () => {
    for (let j; (j = queue.shift());) await take(j);
  }));
  console.log(`${jobs.length} pictures`);
} finally {
  chrome.kill();
  server.close();
  await wait(500);
  rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
}
process.exit(0);
