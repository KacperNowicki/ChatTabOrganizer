// Renders design/mockup.html in headless Chrome or Edge and saves the
// CurseForge screenshots to curseforge/screenshots.
//
//   node curseforge/screenshots.mjs
//
// The mockup predates a few 0.3.x changes, so it is patched in memory to match
// the shipped window: no Channels pane (channels live in each tab), Window Scale
// in the header, Join for channels you're not in, and the Minimap Button row.
// Needs Node 22+ (built-in WebSocket) and an internet connection for the web fonts.

import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..');
const outDir = join(here, 'screenshots');
const SCALE = 2; // device pixel ratio of the saved images
const PAD = 30; // dark margin around the window

// ---------- patch the mockup ----------
function patch(html) {
  const swaps = [
    // Inspector tabs: selected tab, Appearance, Behavior.
    [`['tab', null], ['channels', 'Channels'], ['look', 'Appearance']`, `['tab', null], ['look', 'Appearance']`],
    // Header: Profile | Window Scale | Addon Active | close.
    [`<div>Click a tab to edit it. Changes apply right away.</div>`, `<div>Click a tab to edit it.</div>`],
    [`<span class="vdiv"></span>\n        <span class="lbl12">Addon Active</span>`,
      `<span class="vdiv"></span>
        <span class="lbl12" style="color:var(--w55)">Window Scale</span>
        <div class="sl"><input type="range" min="75" max="150" value="100" style="width:96px;--p:33.3%" aria-label="Window Scale"><span class="vbox">100%</span></div>
        <span class="vdiv"></span>
        <span class="lbl12">Addon Active</span>`],
    [`.ddb.prof { width: 210px; }`, `.ddb.prof { width: 190px; }`],
    // Channels section in the tab editor.
    [`<div class="sec">Channels <button class="link" data-goto-pane="channels">Turn channels on or off</button></div>`, `<div class="sec">Channels</div>`],
    [`<div class="grp"><div class="gl">Channels</div>`, `<div class="grp"><div class="gl">Joined</div>`],
    [`<div class="gl">Turned Off</div>`, `<div class="gl">Not Joined</div>`],
    [`">Turn On</button><button class="ibtn sm" data-unpick`, `">Join</button><button class="ibtn sm" data-unpick`],
    // Behavior: Minimap Button row.
    [`\${tg('hideCombat', p.hideCombat, 'Hide Combat Log')}</div>\n      <div class="sec" style="margin-top:22px">Actions</div>`,
      `\${tg('hideCombat', p.hideCombat, 'Hide Combat Log')}</div>
      <div class="row"><div class="rl"><div class="t">Minimap Button</div><div class="d">Click it to open these settings. Drag it to move it.</div></div>\${tg('minimapTg', true, 'Minimap Button')}</div>
      <div class="sec" style="margin-top:22px">Actions</div>`],
    // Hand the screenshot script a way in.
    [`  renderAll();\n  status('Example data. Nothing here touches your game.');`,
      `  window.__ctabs = { S, P, renderAll, openMenu, anchorBelow, manageProfiles };
  renderAll();`],
    // Page chrome: just the window on a dark backdrop, no motion.
    [`</style>`, `.review, .notes { display: none !important; }
body { margin: 0; padding: ${PAD}px !important; min-height: 0; }
*, *::before, *::after { animation: none !important; transition: none !important; }
</style>`],
  ];
  for (const [from, to] of swaps) {
    const normalized = html.replace(/\r\n/g, '\n');
    if (!normalized.includes(from)) throw new Error(`Mockup changed, can't find:\n${from}`);
    html = normalized.replace(from, () => to);
  }
  return html;
}

// ---------- the shots ----------
// Each runs in a freshly loaded page with `c` = window.__ctabs.
const SHOTS = [
  ['01-tabs', `c.S.sel = 'main'; c.renderAll();`],
  ['02-new-tab', `
    c.S.sel = 'trade'; c.renderAll();
    const note = (name, text) => '<span>' + name + '</span><span class="grow"></span><span style="font-size:11px;color:var(--w45)">' + text + '</span>';
    const items = [
      { id: 'empty', html: note('Empty Tab', 'pick everything yourself'), run() {} }, '-', { hdr: 'Ready-made' },
      ...[['Trade', 'Trade and Services'], ['LFG', 'LookingForGroup channel'], ['Guild', 'Guild, Officer, Guild Announce'],
          ['Group', 'Party, Raid, Instance'], ['Raid', 'Raid and Raid Warning'], ['Whispers', 'Whispers and Battle.net'],
          ['Loot', 'Loot, money, currency, XP'], ['Local', 'General and LocalDefense'], ['Communities', 'Every community']]
        .map(([n, t]) => ({ id: n, html: note(n, t), run() {} })),
    ];
    const plus = document.getElementById('plusTab');
    plus.classList.add('sel');
    const a = c.anchorBelow(plus);
    c.openMenu(a.x, a.y, items, '', 260);`],
  ['03-appearance', `
    Object.assign(c.P(), { font: 'inter', bg: { hex: '#0A0B12', a: .5 } });
    c.S.sel = 'main'; c.S.pane = 'look'; c.renderAll();
    document.getElementById('fontDd').click();`],
  ['04-profiles', `c.S.sel = 'main'; c.renderAll(); c.manageProfiles();`],
];

// Runs before every shot: drop the off Whispers and Loot tabs so the tab
// names fit in the strip instead of being cut to "G...".
const BEFORE = `c.P().tabs = c.P().tabs.filter(t => t.key !== 'whispers' && t.key !== 'loot');`;

// ---------- headless browser over the DevTools protocol ----------
function findBrowser() {
  const candidates = [
    process.env.CHROME_PATH,
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser',
  ];
  const found = candidates.find(p => p && existsSync(p));
  if (!found) throw new Error('No Chrome or Edge found. Set CHROME_PATH.');
  return found;
}

const sleep = ms => new Promise(r => setTimeout(r, ms));

async function launch(profileDir) {
  const proc = spawn(findBrowser(), [
    '--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profileDir}`,
    '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', '--force-color-profile=srgb',
    '--allow-file-access-from-files', 'about:blank',
  ], { stdio: 'ignore' });
  const portFile = join(profileDir, 'DevToolsActivePort');
  for (let i = 0; i < 100 && !existsSync(portFile); i++) await sleep(100);
  const port = readFileSync(portFile, 'utf8').split('\n')[0].trim();
  const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const ws = new WebSocket(targets.find(t => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });

  let nextId = 0;
  const pending = new Map();
  ws.onmessage = e => {
    const msg = JSON.parse(e.data);
    const p = pending.get(msg.id);
    if (!p) return;
    pending.delete(msg.id);
    msg.error ? p.rej(new Error(msg.error.message)) : p.res(msg.result);
  };
  const send = (method, params = {}) => new Promise((res, rej) => {
    const id = ++nextId;
    pending.set(id, { res, rej });
    ws.send(JSON.stringify({ id, method, params }));
  });
  const evaluate = async expression => {
    const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
    return r.result.value;
  };
  const close = () => { ws.close(); proc.kill(); };
  return { send, evaluate, close };
}

// ---------- main ----------
const work = mkdtempSync(join(tmpdir(), 'ctabs-shots-'));
const page = join(work, 'mockup.html');
writeFileSync(page, patch(readFileSync(join(root, 'design', 'mockup.html'), 'utf8')));
mkdirSync(outDir, { recursive: true });

const browser = await launch(join(work, 'profile'));
try {
  const width = 1040 + PAD * 2, height = 700 + PAD * 2;
  await browser.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: SCALE, mobile: false });
  for (const [name, setup] of SHOTS) {
    await browser.send('Page.navigate', { url: pathToFileURL(page).href });
    await browser.evaluate(`new Promise(res => { const t = setInterval(() => { if (document.readyState === 'complete' && window.__ctabs) { clearInterval(t); res(); } }, 50); })`);
    await browser.evaluate(`(async () => { const c = window.__ctabs; ${BEFORE}
 ${setup}\n await document.fonts.ready; })()`);
    await sleep(400);
    await browser.evaluate(`document.fonts.ready.then(() => true)`);
    const { data } = await browser.send('Page.captureScreenshot', { format: 'png', clip: { x: 0, y: 0, width, height, scale: 1 } });
    const file = join(outDir, `${name}.png`);
    writeFileSync(file, Buffer.from(data, 'base64'));
    console.log('saved', file);
  }
} finally {
  browser.close();
  await sleep(500);
  rmSync(work, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
}
