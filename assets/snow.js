/* Snow on the first screen: square flakes behind the words, which settle on the laptop's lid and on the iPhone's top edge.
   On the iPhone's screen it falls too, between the words and the cards, and settles on the tab bar. The three install
   buttons have a little on their edges, and the first one wears a hat. A winter decoration with its own last day. After it
   this file does nothing and the switch never shows; then it can go, with #snow and .snow-sw.
   Never with Reduce Motion. One frame loop for all of it, which stops while nothing of it or the tab is in view. */
(() => {
  const LAST_DAY = [2027, 1, 10]; // January 10, 2027, by the visitor's clock
  if (new Date() >= new Date(LAST_DAY[0], LAST_DAY[1] - 1, LAST_DAY[2] + 1)) return;
  const mq = matchMedia('(prefers-reduced-motion: reduce)'), sky = document.getElementById('snow'), lid = document.querySelector('#mac .lid');
  const label = document.querySelector('.snow-sw'), box = label && label.querySelector('input');
  if (!sky || !lid || !box) return;
  const bank = document.createElement('canvas'); bank.className = 'snow-bank'; bank.setAttribute('aria-hidden', 'true'); lid.append(bank);
  const CRYSTAL = [[2, 0], [2, 1], [0, 2], [1, 2], [3, 2], [4, 2], [2, 3], [2, 4], [0, 0], [4, 0], [0, 4], [4, 4]], EDGE = 26, TALL = 30;
  // Everything the switch shows and hides.
  const all = [sky, bank], own = e => { e.hidden = true; e.setAttribute('aria-hidden', 'true'); all.push(e); return e; };
  let flakes = [], heap = [], words = [], W = 0, H = 0, top = 0, left = 0, wide = 0, cell = 3, raf = 0, last = 0, seen = true;
  const r = Math.random;
  const on = () => box.checked && !mq.matches;

  function measure() {
    W = document.documentElement.clientWidth; cell = W < 821 ? 2 : 3;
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
    measure();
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
  if (first) {
    const hat = document.createElement('canvas'), rows = HAT.split('/'), x = hat.getContext('2d');
    hat.className = 'snow-hat'; hat.width = rows[0].length; hat.height = rows.length;
    rows.forEach((row, y) => [...row].forEach((c, i) => { if (INK[c]) { x.fillStyle = INK[c]; x.fillRect(i, y, 1, 1); } }));
    hat.style.width = hat.width * 2 + 'px'; first.append(own(hat));
  }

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

  function frame(t) {
    raf = requestAnimationFrame(frame);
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
    const go = on() && (seen || phoneSeen) && !document.hidden;
    if (go && !raf) { last = performance.now(); raf = requestAnimationFrame(frame); } else if (!go && raf) { cancelAnimationFrame(raf); raf = 0; }
  }
  function set() {
    label.hidden = mq.matches; all.forEach(e => { e.hidden = !on(); });
    if (on()) begin();
    run();
  }
  box.addEventListener('change', set);
  mq.addEventListener('change', set);
  document.addEventListener('visibilitychange', run);
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }).observe(sky);
  if (shot) new IntersectionObserver(([e]) => { phoneSeen = e.isIntersecting; run(); }).observe(glass);
  let wait = 0, was = innerWidth;
  addEventListener('resize', () => { if (innerWidth === was) return; was = innerWidth; clearTimeout(wait); wait = setTimeout(() => on() && begin(), 200); });
  document.addEventListener('unibrow:device', () => setTimeout(() => { if (on()) { measure(); drawBank(); } }, 450));
  document.fonts.ready.then(set);
})();
