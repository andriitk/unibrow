/* Winter, on every page: square flakes behind the words, along the whole scroll, which land on a snowdrift in the footer. On Home
   they also settle on the laptop's lid, on the iPhone's top edge and on the three install buttons, and fall on the iPhone's screen.
   Until a day in January the first button and the large icons wear a Santa hat and small firs stand in the drift.
   The two last days are here and nowhere else, by the visitor's clock. After the second one this file does nothing: no canvas, no
   switch, the footer as it was; then it can go, with #snow, .snow-sw and their styles.
   Never with Reduce Motion. One frame loop for all of it, slower under Home's first screen, stopped in a hidden tab. */
(() => {
  const LAST = { newYear: [2027, 1, 20], snow: [2027, 2, 28] };
  const today = window.UNIBROW_NOW ? new Date(window.UNIBROW_NOW) : new Date(), until = ([y, m, d]) => today < new Date(y, m - 1, d + 1);
  if (!until(LAST.snow)) return;
  const newYear = until(LAST.newYear), root = document.documentElement, thin = !!document.querySelector('[data-snow=thin]');
  const mq = matchMedia('(prefers-reduced-motion: reduce)'), labels = [...document.querySelectorAll('.snow-sw')], boxes = labels.map(l => l.querySelector('input'));
  // Home's first screen; elsewhere there is none, and the page's own flakes begin at the top.
  const sky = document.getElementById('snow'), lid = sky && document.querySelector('#mac .lid'), bank = document.createElement('canvas');
  if (lid) { bank.className = 'snow-bank'; bank.setAttribute('aria-hidden', 'true'); lid.append(bank); }
  // The switch holds from page to page for as long as the tab is open. It is kept in the browser and sent nowhere.
  const KEY = 'unibrow.snow'; let wanted = true;
  try { wanted = sessionStorage.getItem(KEY) !== 'off'; } catch {}
  const CRYSTAL = [[2, 0], [2, 1], [0, 2], [1, 2], [3, 2], [4, 2], [2, 3], [2, 4], [0, 0], [4, 0], [0, 4], [4, 4]], EDGE = 26, TALL = 30;
  // Everything the switch shows and hides.
  const all = lid ? [sky, bank] : [], own = e => { e.hidden = true; e.setAttribute('aria-hidden', 'true'); all.push(e); return e; };
  let flakes = [], heap = [], words = [], W = 0, H = 0, top = 0, left = 0, wide = 0, cell = 3, raf = 0, nap = 0, going = false, last = 0, seen = !!lid;
  const r = Math.random;
  const on = () => wanted && !mq.matches;

  function measure() {
    W = root.clientWidth; cell = W < 821 ? 2 : 3; if (!lid) return;
    // Layout offsets, not rectangles: the lid may still be opening in perspective.
    let y = 0, x = 0; for (let n = lid; n; n = n.offsetParent) { y += n.offsetTop; x += n.offsetLeft; }
    top = y; left = x; wide = lid.offsetWidth; H = Math.round(top + 8);
    readPhone();
    sky.width = W; sky.height = H = Math.max(H, beside ? pTop + 8 : 0); sky.style.height = H + 'px'; bank.width = wide; bank.height = TALL;
    words = [...document.querySelectorAll('.hero h1 span, .hero .lede, .hero .btn, .hero .cta-brew, .hero .facts, .devs button, .dev-text, .mac > .try')].filter(e => getComputedStyle(e).visibility !== 'hidden').map(e => {
      const g = document.createRange(); g.selectNodeContents(e);
      const b = (e.matches('.btn, .cta-brew, button, .try') ? e : g).getBoundingClientRect();
      return [b.left - 14, b.top + scrollY - 12, b.right + 14, b.bottom + scrollY + 12];
    });
  }
  function begin() {
    measure(); if (lid) firstScreen(); layPage();
  }
  function firstScreen() {
    flakes = [...Array(W < 821 ? 34 : 90)].map((_, i) => ({ x: r() * W, y: r() * H, s: [2, 3, 3, 4, 4][Math.floor(r() * 5)], v: i % 5 ? 16 + r() * 26 : 22 + r() * 16, big: i % 5 ? 0 : i % 10 ? 2 : 3, p: r() * 6.3, w: 6 + r() * 16 }));
    const n = Math.floor(wide / cell), tag = document.querySelector('.mac > .try'), clear = tag ? (tag.offsetLeft + tag.offsetWidth - lid.offsetLeft + 10) / cell : 0;
    // Low under the "Click anything" tag, so that the two never touch.
    heap = [...Array(n)].map((_, i) => Math.max(0, Math.min(1, (Math.min(i, n - 1 - i) - 5) / 9)) * (3.4 + Math.sin(i / 19) * 1.5 + Math.sin(i / 7.3) * .7) * (i < clear ? .45 : 1));
    heap.low = clear; drawBank(); drifts.forEach(layDrift);
    if (shot) { shot.width = shot.clientWidth; shot.height = shot.clientHeight; bits = [...Array(40)].map((_, i) => ({ x: r() * shot.width, y: r() * shot.height, s: i % 3 ? 2 : 3, v: 14 + r() * 20, big: i % 6 ? 0 : 2, p: r() * 6.3, w: 5 + r() * 10 })); shelf = []; stale = true; }
  }
  function drawBank() {
    const x = bank.getContext('2d'); x.clearRect(0, 0, wide, TALL);
    heap.forEach((h, i) => { const k = Math.round(h); if (k < 1) return; x.fillStyle = '#d9dfe8'; x.fillRect(i * cell, TALL - k * cell, cell, k * cell); x.fillStyle = '#fff'; x.fillRect(i * cell, TALL - k * cell, cell, cell); });
  }

  // ---------- Settled snow on an edge with round corners: the iPhone's frame and the three buttons ----------
  const drifts = [], LIFT = 22;
  // How far a round corner has fallen away from the top edge, `x` from the side.
  const fall = (x, w, R) => { const d = R - Math.min(x, w - x); return d > 0 ? R - Math.sqrt(Math.max(0, R * R - d * d)) : 0; };
  function drift(host, o) {
    const el = document.createElement('canvas'); el.className = 'snow-drift';
    host.classList.add('snowy'); host.append(own(el));
    const d = { host, el, out: 0, ...o }; drifts.push(d); return d;
  }
  function layDrift(d) {
    const c = d.c = d.cell || cell, w = d.host.offsetWidth + 2 * d.out, R = Math.min(parseFloat(getComputedStyle(d.host).borderTopLeftRadius) || 0, d.host.offsetHeight / 2) + d.out;
    const n = Math.floor(w / c), from = R * .46 / c; d.w = w; d.R = R; d.low = d.lowTo ? d.lowTo() / c : 0;
    d.heap = [...Array(n)].map((_, i) => Math.max(0, Math.min(1, (Math.min(i, n - 1 - i) - from) / 7)) * d.deep(i) * (i < d.low ? .45 : 1));
    d.el.width = w; d.el.height = LIFT + Math.ceil(R * .4); d.el.style.left = -d.out + 'px'; d.el.style.top = -d.out - LIFT + 'px';
    drawDrift(d);
  }
  function drawDrift(d) { const x = d.el.getContext('2d'); x.clearRect(0, 0, d.w, d.el.height); pile(x, d.heap, d.c, 0, LIFT, d.w, d.R, '#d9dfe8', '#fff'); }
  // Columns of whole cells, white on top, which follow the corners in steps of one cell.
  function pile(x, h, c, left, y, w, R, body, cap) {
    h.forEach((v, i) => {
      const k = Math.round(v); if (k < 1) return;
      const foot = y + Math.round(fall(i * c + c / 2, w, R) / c) * c + 1;
      x.fillStyle = body; x.fillRect(left + i * c, foot - k * c, c, k * c); x.fillStyle = cap; x.fillRect(left + i * c, foot - k * c, c, c);
    });
  }
  const settle = (h, i, max) => i > 4 && i < h.length - 5 && h[i] < max && h[i] <= Math.min(h[i - 1], h[i + 1]) + 1;

  const wavy = s => i => 1.5 + Math.sin(i / 8 + s) * 1.4 + Math.sin(i / 3.1 + s) * .6;
  document.querySelectorAll('.hero .cta :is(.btn-dl, .btn-get, .cta-brew)').forEach((b, i) => drift(b, { cell: 2, deep: wavy(i * 2.4 + 1.1) }));

  // The hat: one letter a cell, two pixels a cell, on the round left end of the first button.
  const HAT = '..........rhhhhhhhh........../........rrrrrrrhhhhhh/.......rrrrrrrrrrrhhhh/......rrrrrrrrrrrrrhhhh/.....rrrrrrrrrrrrrrrhhhh/....rrrddddrrrrrrrrrrhhhh/....rdddddddrrrrrrrrrrhhh/...rddd...dddrrrrrrrrrrhhh/...rdd.....ddrrrrrrrrrrwwww/...dd......dddrrrrrwwwwwwwwww/.wwww......dddrrwwwwwwwwwwwws/.wwwww......ddrwwwwwwsssssss/swwwww.......wwwwwsss/.wwwws......wwwwws/.ssss......wwwwss/...........wwws/...........sss', INK = { r: '#d5322b', h: '#ee5a48', d: '#9c1d20', w: '#fff', s: '#cfd7e2' }, first = document.querySelector('.hero .cta .btn-dl');
  if (first && newYear) {
    const hat = document.createElement('canvas'), rows = HAT.split('/'), x = hat.getContext('2d');
    hat.className = 'snow-hat'; hat.width = rows[0].length; hat.height = rows.length;
    rows.forEach((row, y) => [...row].forEach((c, i) => { if (INK[c]) { x.fillStyle = INK[c]; x.fillRect(i, y, 1, 1); } }));
    hat.style.width = hat.width * 2 + 'px'; first.append(own(hat));
  }

  // The large icons wear the same hat, drawn again for their size. It is a part of the drawing (face.svg), on its body, so it hops
  // with it (face.js), and stands out of its box.
  const BIGHAT = '..............hhhhhhhhhhh/............rhhhhhhhhhhhhhh/..........rrrhhrrrrrhhhhhhhhh/.........rrrrrrrrrrrrrrhhhhhhh/........rrrrrrrrrrrrrrrrrhhhhhh/.......rrrrrrrrrrrrrrrrrrrrhhhhhh/......rrrrrrrrrrrrrrrrrrrrrrhhhhhh/.....rrrrrrrrrrrrrrrrrrrrrrrrhhhhh/.....rrrrrrdddrrrrrrrrrrrrrrrrhhhhh/....rrrrdddddddrrrrrrrrrrrrrrrrhhh/....rrrdddddddddrrrrrrrrrrrrrrrr.wwwwww/....rrdddd...dddrrrrrrrrrrrrrwwwwwwwwwww/...rrddd.....ddddrrrrrrrrrrwwwwwwwwwwwww/...rddd.......ddddrrrrrrrwwwwwwwwwwwwwws/...rddd.......ddddrrrrrwwwwwwwwwwwwssss/...ddd.........ddddrrrwwwwwwwwwssss/...ddd.........ddddrwwwwwwwwsss/.wwwww..........dddwwwwwwwws/wwwwwww.........d.wwwwwwwss/wwwwwww..........wwwwwwws/wwwwwwws.........wwwwwws/wwwwwww.........wwwwwws/swwwwws........wwwwwws/.sssss.........swwwws/................swws/.................ss';
  if (newYear) document.querySelectorAll('.face:not(.face-o)').forEach(icon => {
    const hat = document.createElementNS('http://www.w3.org/2000/svg', 'g'), d = {};
    BIGHAT.split('/').forEach((row, y) => row.replace(/([rhdws])\1*/g, (run, c, x) => { d[c] = (d[c] || '') + `M${(x + -9) * 4} ${(y + -7) * 4}h${run.length * 4}v4h-${run.length * 4}z`; }));
    hat.setAttribute('class', 'fc-hat'); hat.innerHTML = Object.keys(d).map(c => `<path fill="${INK[c]}" d="${d[c]}"/>`).join(''); (icon.querySelector('.fc-body') || icon).append(hat);
  });

  // ---------- The iPhone ----------
  const phone = document.querySelector('.duo-phone .phone'), glass = phone && phone.querySelector('.phone-screen'), ui = glass && glass.querySelector('.phone-ui');
  let shot = null, edge = null, bits = [], solid = [], bar = null, shelf = [], stale = true, looked = 0, pTop = 0, pLeft = 0, pWide = 0, beside = false, phoneSeen = false;
  if (ui) {
    // 3 px: the metal around the frame is drawn outside its box.
    edge = drift(phone, { out: 3, deep: i => 2.8 + Math.sin(i / 13 + 2) * 1.5 + Math.sin(i / 5.3) * .7, lowTo: () => { const t = phone.querySelector('.try'); return t && t.offsetWidth ? t.offsetLeft + t.offsetWidth + 13 : 0; } });
    shot = document.createElement('canvas'); shot.className = 'snow-screen'; glass.append(own(shot));
    const look = () => { stale = true; };
    new MutationObserver(() => { look(); clearTimeout(look.t); look.t = setTimeout(look, 480); }).observe(ui, { childList: true, subtree: true, characterData: true });
    ui.addEventListener('scroll', look, { capture: true, passive: true });
  }
  function readPhone() {
    if (!phone) return;
    let y = 0, x = 0; for (let n = phone; n; n = n.offsetParent) { y += n.offsetTop; x += n.offsetLeft; }
    pTop = y; pLeft = x; pWide = phone.offsetWidth; beside = Math.abs(pTop - top) < 120 && pLeft > left;
  }
  // What the flakes keep away from: every word, button and card of the screen that is shown.
  function readScreen(t) {
    stale = false; looked = t; solid = []; bar = null;
    const o = glass.getBoundingClientRect(), CARD = '.p-card, .p-alert, .p-live, .p-sheet, .p-pop, button';
    const keep = b => { if (b.width && b.height) solid.push([b.left - o.left - 5, b.top - o.top - 5, b.right - o.left + 5, b.bottom - o.top + 5]); };
    const layer = ui.querySelector('.p-layer > .p-scr:last-child');
    [ui.querySelector('.p-status'), layer, ui.querySelector('.p-over')].forEach(part => {
      if (!part) return;
      part.querySelectorAll(CARD + ', svg, input, textarea').forEach(e => {
        const b = e.getBoundingClientRect();
        // Not the curtain behind a sheet, and not what stands on the tab bar.
        if (e.closest('.p-tabs') || e.matches('button') && b.width > o.width * .9 && b.height > o.height * .6) return;
        if (e.matches(CARD) || !e.closest(CARD)) keep(b);
      });
      const words = document.createTreeWalker(part, NodeFilter.SHOW_TEXT), g = document.createRange();
      for (let n; n = words.nextNode();) if (n.data.trim() && !n.parentElement.closest(CARD + ', .p-tabs')) { g.selectNodeContents(n); keep(g.getBoundingClientRect()); }
    });
    const b = layer && layer.querySelector('.p-tabs');
    if (b) {
      const q = b.getBoundingClientRect(); bar = { x: Math.round(q.left - o.left), y: Math.round(q.top - o.top), w: q.width, R: q.height / 2 };
      const n = Math.floor(bar.w / 2);
      if (shelf.length !== n) shelf = [...Array(n)].map((_, i) => Math.max(0, Math.min(1, (Math.min(i, n - 1 - i) - bar.R * .23) / 5)) * (1.3 + Math.sin(i / 8 + 1) * 1.1 + Math.sin(i / 3.3) * .5));
    }
  }
  function snowOnScreen(t, dt) {
    if (stale && t - looked > 200) readScreen(t);
    const x = shot.getContext('2d'), w = shot.width, h = shot.height, light = phone.dataset.theme === 'light', NEAR = 12;
    x.clearRect(0, 0, w, h); x.fillStyle = light ? '#8fa3bd' : '#fff';
    for (const f of bits) {
      f.y += f.v * dt;
      const px = Math.round(f.x + Math.sin(t / 1700 + f.p) * f.w), on = bar && px > bar.x && px < bar.x + bar.w;
      if (on ? f.y > bar.y - 4 && f.y < bar.y + 12 : f.y > h) { const i = Math.floor((px - (bar ? bar.x : 0)) / 2); if (on && settle(shelf, i, 3)) shelf[i] += .34; f.y = -12; f.x = r() * w; continue; }
      let k = Math.min(1, (h - f.y) / 40);
      for (const b of solid) { const q = Math.max(b[0] - px, px - b[2], b[1] - f.y, f.y - b[3]); if (q < NEAR) { k = Math.min(k, q / NEAR); if (k <= 0) break; } }
      if (k <= 0) continue;
      x.globalAlpha = (.4 + f.s * .16) * k; const y = Math.round(f.y);
      if (f.big) CRYSTAL.forEach(([a, b]) => x.fillRect(px + a * f.big, y + b * f.big, f.big, f.big)); else x.fillRect(px, y, f.s, f.s);
    }
    x.globalAlpha = 1;
    if (bar) pile(x, shelf, 2, bar.x, bar.y, bar.w, bar.R, light ? '#b7c5d8' : '#d9dfe8', light ? '#dfe8f3' : '#fff');
  }

  // ---------- The rest of the page ----------
  // One canvas as large as the window. It scrolls with the page and is moved back under the window when it is drawn, so a flake
  // keeps its place on the page between two drawings. What leaves the window on one side comes in again on the other.
  const page = document.createElement('canvas'), footer = document.querySelector('footer');
  page.className = 'snow-page'; document.body.append(own(page));
  let field = [], blocks = [], near = [], from = 0, tall = 0, VH = 0, at = -1, drawn = 0, moved = true, read = -1e4;
  function layPage() {
    page.width = W; page.height = VH = innerHeight; from = lid ? top - 20 : -200; at = -1; moved = true;
    layGround();
    field = [...Array(Math.round((W < 821 ? 15 : 42) * (thin ? .5 : 1)))].map((_, i) => ({ x: r() * W, y: r() * VH, s: [2, 3, 3, 4, 4][Math.floor(r() * 5)], v: i % 5 ? 16 + r() * 26 : 22 + r() * 16, big: i % 5 ? 0 : i % 10 ? 2 : 3, p: r() * 6.3, w: 6 + r() * 16 }));
  }
  // Where the words stand, in the page's own measure. Not in the cards: nothing shows through those.
  // Beside a column of text, where there is room for that: `beyond` is its left, its right and its lower edge.
  let beyond = null;
  const across = y => {
    if (!beyond || y > beyond[2]) return r() * W;
    const a = beyond[0], b = W - beyond[1]; return r() * (a + b) < a ? r() * a : W - r() * b;
  };
  function readPage(t) {
    moved = false; read = t; at = -1; tall = footer ? footer.offsetTop + footer.offsetHeight : document.body.offsetHeight;
    const CARDS = '.sr, .nav, #stage, .phone, .pickbox, .pjbox, .video, .drift, script, style, noscript', g = document.createRange(), met = new Set();
    const words = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT); blocks = [];
    const main = document.getElementById('main'); let a = W, z = 0;
    for (let n; n = words.nextNode();) {
      const e = n.parentElement; if (!n.data.trim() || met.has(e)) continue;
      met.add(e); if (e.closest(CARDS)) continue;
      const k = e.closest('.btn, .cta-brew, button'); g.selectNodeContents(e); const b = (k || g).getBoundingClientRect();
      if (!b.width || !b.height) continue;
      blocks.push([b.left - 8, b.top + scrollY - 6, b.right + 8, b.bottom + scrollY + 6]);
      if (thin && main.contains(e)) { a = Math.min(a, b.left); z = Math.max(z, b.right); }
    }
    // The Geezers who stand on the page itself: a flake beside a pixel drawing looks like a part of it.
    document.querySelectorAll('.askers .mascot, .gz-art .mascot, .rel-gz .mascot, .nf-notch').forEach(e => { const b = e.getBoundingClientRect(); if (b.width) blocks.push([b.left - 14, b.top + scrollY - 24, b.right + 14, b.bottom + scrollY + 8]); });
    const was = beyond; beyond = thin && a + W - z > 160 ? [Math.max(0, a - 34), Math.min(W, z + 34), main.offsetTop + main.offsetHeight] : null;
    if (beyond && !was) field.forEach(f => { f.x = across(f.y); });
  }
  function fallOnPage(t) {
    const dt = Math.min(.08, (t - drawn) / 1000); drawn = t;
    if (moved && t - read > 600) readPage(t);
    if (innerHeight > VH) page.height = VH = innerHeight; // a phone's browser bar went away
    const y0 = Math.max(0, Math.min(Math.round(scrollY), tall - VH)), x = page.getContext('2d'), low = y0 - 16, span = VH + 32;
    if (y0 + VH < from) return;
    if (y0 !== at) { at = y0; page.style.transform = `translateY(${y0}px)`; near = blocks.filter(b => b[3] > y0 - EDGE && b[1] < y0 + VH + EDGE); }
    x.clearRect(0, 0, W, VH); x.fillStyle = '#fff';
    for (const f of field) {
      f.y += f.v * dt;
      if (f.y < low || f.y > low + span) { f.y = low + ((f.y - low) % span + span) % span; f.x = across(f.y); }
      const px = Math.round(f.x + Math.sin(t / 1700 + f.p) * f.w), i = Math.floor(px / unit);
      if (f.y > tall - GROUND && hill[i] !== undefined && f.y > tall - Math.max(hill[i], back[i]) * unit - 3) { land(i); f.y = low; f.x = across(low); continue; }
      let k = Math.min(1, (f.y - from) / 70); if (k <= 0) continue;
      for (const b of near) { const q = Math.max(b[0] - px, px - b[2], b[1] - f.y, f.y - b[3]); if (q < EDGE) { k = Math.min(k, q / EDGE); if (k <= 0) break; } }
      if (k <= 0) continue;
      x.globalAlpha = (.3 + f.s * .14) * k; const y = Math.round(f.y) - y0;
      if (f.big) CRYSTAL.forEach(([a, b]) => x.fillRect(px + a * f.big, y + b * f.big, f.big, f.big)); else x.fillRect(px, y, f.s, f.s);
    }
  }

  // ---------- The snowdrift in the footer ----------
  // Two rows of hills in whole cells, the name of the app standing in them, two Geezers who were snowed in and, around New Year, a few small firs.
  const GROUND = 300, MORE = 5, bed = document.createElement('div'), hills = document.createElement('canvas'), slope = document.createElement('canvas');
  const geezer = role => { const e = document.createElement('span'); e.innerHTML = window.UnibrowGeezers.html(role); return { e, w: 26 }; };
  const folk = [{ ...geezer('p-bublik'), x: [.215, .2], deep: 6 }, { ...geezer('p-vershok'), x: [.8, .77], deep: 6 }];
  bed.className = 'drift'; bed.append(hills, ...folk.map(f => f.e), slope); if (footer) footer.append(own(bed));
  let unit = 4, hill = [], back = [], most = [];
  const mound = (x, at, tall, wide) => tall * Math.exp(-(((x - at) / wide) ** 2));
  const FRONT = ['#fff', '#e9eff7', '#d3dce8', '#b7c3d4', '#97a5ba', '#77869d', '#5b6980'], FAR = ['#b4c0d1', '#93a1b6', '#748299', '#59667c', '#434e62', '#323b4c'];
  // One column of cells from the top down. The light comes from the upper left; the steps between two tones are broken up.
  function column(x, h, i, tones, deep) {
    const n = Math.round(h[i]), tilt = (h[Math.min(h.length - 1, i + 5)] - h[Math.max(0, i - 5)]) * .6; let was = -1, run = 0;
    const put = (k, d) => { if (run) { x.fillStyle = tones[was]; x.fillRect(i * unit, GROUND - (n - d + run) * unit, unit, run * unit); } was = k; run = 0; };
    for (let d = 0; d < n; d++) {
      const k = d ? Math.max(1, Math.min(tones.length - 1, Math.floor(1 + (d - tilt) / deep + ((i + d) % 2 ? .28 : -.28)))) : 0;
      if (k !== was) put(k, d); run++;
    }
    put(-1, n);
  }
  const paint = i => { if (i < 0 || i >= hill.length) return; const x = slope.getContext('2d'); x.clearRect(i * unit, 0, unit, GROUND); column(x, hill, i, FRONT, 3.6); };
  function fir(x, i, tiers) {
    const foot = Math.round(back[i]) - 2, rows = tiers * 4 + 1, cell = (a, b, w, c) => { x.fillStyle = c; x.fillRect((i + a) * unit, GROUND - b * unit, w * unit, unit); };
    for (let j = 0; j < 4; j++) cell(0, foot + j, 1, '#4e2f1a');
    for (let j = 0; j < rows; j++) {
      const tier = Math.floor((j - 1) / 4), step = (j - 1) % 4, half = j ? tier + step + (step === 3 ? 1 : 0) : 0, y = foot + 3 + rows - j;
      cell(-half, y, 2 * half + 1, '#1c4a3b'); cell(-half, y, Math.max(1, Math.ceil(half * .7)), '#2c6b53');
      // Snow on the branches: the top, and the ends of each row of them.
      if (j < 2) cell(-half, y, 2 * half + 1, '#fff'); else if (step === 3) { cell(-half, y, 2, '#e9eff7'); cell(half - 2, y, 3, '#d3dce8'); } else if (step === 2) cell(half - 1, y, 2, '#fff');
    }
  }
  function layGround() {
    if (!footer) return;
    unit = W < 821 ? 3 : 4; const n = Math.ceil(W / unit), small = W < 821, up = small ? .56 : 1;
    const line = (b, list, wave) => [...Array(n)].map((_, i) => up * (b + list.reduce((s, [a, t, w]) => s + mound(i / n, a, t, w), 0) + Math.sin(i / 23 + wave) * 1.3 + Math.sin(i / 9.1 + wave * 2) * .6));
    const base = line(13, [[.2, 11, .13], [.53, 4, .09], [.82, 14, .1], [1.02, 6, .08]], .7); hill = [...base]; most = base.map(h => h + MORE);
    back = line(19, [[.05, 13, .1], [.4, 9, .1], [.66, 15, .09], [.95, 10, .07]], 2.1);
    for (const c of [hills, slope]) { c.width = W; c.height = GROUND; }
    const x = hills.getContext('2d'); back.forEach((_, i) => column(x, back, i, FAR, 4.2));
    if (newYear) (small ? [[.46, 3], [.62, 4]] : [[.395, 5], [.435, 3], [.655, 5]]).forEach(([a, t]) => fir(x, Math.floor(a * n), t));
    hill.forEach((_, i) => paint(i));
    folk.forEach(f => { const i = Math.floor(f.x[small ? 1 : 0] * n), s = f.e.style; f.e.firstChild.scale(unit); s.left = (i - Math.floor(f.w / 2)) * unit + 'px'; const top = Math.max(...hill.slice(i - 5, i + 6)); s.bottom = (Math.round(top) - f.deep) * unit + 'px'; 
      most = most.map((m, j) => Math.min(m, Math.max(base[j], top + 1 + Math.max(0, Math.abs(j - i) - 8) * .3))); // they never go under
    });
  }
  // A flake leaves a low mound. The drift never gets higher than MORE cells over the line it began with.
  function land(i) {
    for (let j = i - 4; j <= i + 4; j++) if (hill[j] !== undefined) hill[j] = Math.min(most[j], hill[j] + .5 * (1 - Math.abs(j - i) / 5));
    for (let j = i - 7; j <= i + 7; j++) paint(j);
  }
  if (footer && window.ResizeObserver) new ResizeObserver(() => { moved = true; }).observe(document.body);

  // Every frame while the first screen or the iPhone is in view; under them the page's own flakes do with twenty a second.
  const again = () => { if (seen || phoneSeen) raf = requestAnimationFrame(frame); else nap = setTimeout(() => { raf = requestAnimationFrame(frame); }, 36); };
  function frame(t) {
    again();
    if (t - drawn > 44) fallOnPage(t);
    if (t - last < 31) return;
    const dt = Math.min(.06, (t - last) / 1000); last = t;
    if (phoneSeen) snowOnScreen(t, dt);
    if (seen) fallBehind(t, dt);
  }
  function fallBehind(t, dt) {
    const x = sky.getContext('2d'), headless = document.documentElement.dataset.device === 'headless'; let onPhone = false;
    x.clearRect(0, 0, W, H); x.fillStyle = '#fff'; let grew = false;
    for (const f of flakes) {
      f.y += f.v * dt;
      const px = Math.round(f.x + Math.sin(t / 1700 + f.p) * f.w);
      const over = beside && px > pLeft - 3 && px < pLeft + pWide + 3;
      if (f.y > (over ? pTop - 7 : top - 4)) {
        const i = Math.floor((px - left) / cell), j = over ? Math.floor((px - pLeft + 3) / edge.c) : 0;
        if (over) { if (settle(edge.heap, j, j < edge.low ? 2 : 6)) { edge.heap[j] += .34; onPhone = true; } }
        else if (!headless && settle(heap, i, i < heap.low ? 2 : 7)) { heap[i] += .34; grew = true; }
        f.y = -8; f.x = r() * W; continue;
      }
      let k = 1; // gone before it reaches a word
      for (const b of words) { const q = Math.max(b[0] - px, px - b[2], b[1] - f.y, f.y - b[3]); if (q < EDGE) k = Math.min(k, q <= 0 ? 0 : q / EDGE); }
      if (k <= 0) continue;
      x.globalAlpha = (.3 + f.s * .14) * k; const y = Math.round(f.y);
      if (f.big) CRYSTAL.forEach(([a, b]) => x.fillRect(px + a * f.big, y + b * f.big, f.big, f.big)); else x.fillRect(px, y, f.s, f.s);
    }
    if (grew) drawBank();
    if (onPhone) drawDrift(edge);
  }
  function run() {
    const go = on() && !document.hidden;
    if (go && !going) { last = drawn = performance.now(); again(); } else if (!go && going) { cancelAnimationFrame(raf); clearTimeout(nap); }
    going = go;
  }
  function set() {
    labels.forEach(l => { l.hidden = mq.matches; }); boxes.forEach(b => { b.checked = wanted; });
    all.forEach(e => { e.hidden = !on(); }); if (footer) footer.classList.toggle('snowed', on()); root.classList.toggle('no-snow', !on());
    if (on()) begin();
    run();
  }
  // The switch in the footer stands over the drift's room, which comes and goes: it keeps its place in the window.
  boxes.forEach(b => b.addEventListener('change', () => {
    wanted = b.checked; try { sessionStorage.setItem(KEY, wanted ? 'on' : 'off'); } catch {}
    const y = b.getBoundingClientRect().top; set(); scrollBy({ top: b.getBoundingClientRect().top - y, behavior: 'instant' });
  }));
  mq.addEventListener('change', set);
  document.addEventListener('visibilitychange', run);
  if (lid) new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }).observe(sky);
  if (shot) new IntersectionObserver(([e]) => { phoneSeen = e.isIntersecting; run(); }).observe(glass);
  let wait = 0, was = innerWidth;
  addEventListener('resize', () => { if (innerWidth === was) return; was = innerWidth; clearTimeout(wait); wait = setTimeout(() => on() && begin(), 200); });
  if (lid) document.addEventListener('unibrow:device', () => setTimeout(() => { if (on()) { measure(); drawBank(); } }, 450));
  document.fonts.ready.then(set);
})();
