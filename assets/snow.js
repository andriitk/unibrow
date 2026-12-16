/* Snow on the first screen: square flakes behind the words, which settle on the laptop's lid. A winter decoration with its
   own last day. After it this file does nothing and the switch never shows; then it can go, with #snow and .snow-sw.
   Never with Reduce Motion. It stops while the first screen or the tab is not in view. */
(() => {
  const LAST_DAY = [2027, 1, 10]; // January 10, 2027, by the visitor's clock
  if (new Date() >= new Date(LAST_DAY[0], LAST_DAY[1] - 1, LAST_DAY[2] + 1)) return;
  const mq = matchMedia('(prefers-reduced-motion: reduce)'), sky = document.getElementById('snow'), lid = document.querySelector('#mac .lid');
  const label = document.querySelector('.snow-sw'), box = label && label.querySelector('input');
  if (!sky || !lid || !box) return;
  const bank = document.createElement('canvas'); bank.className = 'snow-bank'; bank.setAttribute('aria-hidden', 'true'); lid.append(bank);
  const CRYSTAL = [[2, 0], [2, 1], [0, 2], [1, 2], [3, 2], [4, 2], [2, 3], [2, 4], [0, 0], [4, 0], [0, 4], [4, 4]], EDGE = 26, TALL = 30;
  let flakes = [], heap = [], words = [], W = 0, H = 0, top = 0, left = 0, wide = 0, cell = 3, raf = 0, last = 0, seen = true;
  const r = Math.random;
  const on = () => box.checked && !mq.matches;

  function measure() {
    W = document.documentElement.clientWidth; cell = W < 821 ? 2 : 3;
    // Layout offsets, not rectangles: the lid may still be opening in perspective.
    let y = 0, x = 0; for (let n = lid; n; n = n.offsetParent) { y += n.offsetTop; x += n.offsetLeft; }
    top = y; left = x; wide = lid.offsetWidth; H = Math.round(top + 8);
    sky.width = W; sky.height = H; sky.style.height = H + 'px'; bank.width = wide; bank.height = TALL;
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
    heap.low = clear; drawBank();
  }
  function drawBank() {
    const x = bank.getContext('2d'); x.clearRect(0, 0, wide, TALL);
    heap.forEach((h, i) => { const k = Math.round(h); if (k < 1) return; x.fillStyle = '#d9dfe8'; x.fillRect(i * cell, TALL - k * cell, cell, k * cell); x.fillStyle = '#fff'; x.fillRect(i * cell, TALL - k * cell, cell, cell); });
  }
  function frame(t) {
    raf = requestAnimationFrame(frame);
    if (t - last < 31) return;
    const dt = Math.min(.06, (t - last) / 1000), x = sky.getContext('2d'), headless = document.documentElement.dataset.device === 'headless'; last = t;
    x.clearRect(0, 0, W, H); x.fillStyle = '#fff'; let grew = false;
    for (const f of flakes) {
      f.y += f.v * dt;
      const px = Math.round(f.x + Math.sin(t / 1700 + f.p) * f.w);
      if (f.y > top - 4) {
        const i = Math.floor((px - left) / cell), max = i < heap.low ? 2 : 7;
        if (!headless && i > 4 && i < heap.length - 5 && heap[i] < max && heap[i] <= Math.min(heap[i - 1], heap[i + 1]) + 1) { heap[i] += .34; grew = true; }
        f.y = -8; f.x = r() * W; continue;
      }
      let k = 1; // gone before it reaches a word
      for (const b of words) { const q = Math.max(b[0] - px, px - b[2], b[1] - f.y, f.y - b[3]); if (q < EDGE) k = Math.min(k, q <= 0 ? 0 : q / EDGE); }
      if (k <= 0) continue;
      x.globalAlpha = (.3 + f.s * .14) * k; const y = Math.round(f.y);
      if (f.big) CRYSTAL.forEach(([a, b]) => x.fillRect(px + a * f.big, y + b * f.big, f.big, f.big)); else x.fillRect(px, y, f.s, f.s);
    }
    if (grew) drawBank();
  }
  function run() {
    const go = on() && seen && !document.hidden;
    if (go && !raf) { last = performance.now(); raf = requestAnimationFrame(frame); } else if (!go && raf) { cancelAnimationFrame(raf); raf = 0; }
  }
  function set() {
    label.hidden = mq.matches; sky.hidden = bank.hidden = !on();
    if (on()) begin();
    run();
  }
  box.addEventListener('change', set);
  mq.addEventListener('change', set);
  document.addEventListener('visibilitychange', run);
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }).observe(sky);
  let wait = 0, was = innerWidth;
  addEventListener('resize', () => { if (innerWidth === was) return; was = innerWidth; clearTimeout(wait); wait = setTimeout(() => on() && begin(), 200); });
  document.addEventListener('unibrow:device', () => setTimeout(() => on() && measure(), 450));
  document.fonts.ready.then(set);
})();
