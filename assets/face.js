/* The app's icon is alive, wherever it is on a page. One motion script (SCRIPT below) is the only source: the site plays it here,
   and the README's animated picture is rendered from this same file, frame by frame (UnibrowFaces.at), so both keep one timing.
   The large icons are drawings (face.svg): they blink, wink, peek and hop, a beat every 1.6 to 2.8 s, in the script's order.
   The small ones, in the header, the footer and on the drawn iPhone, are pictures: for the moment of a beat the same face is laid
   over the picture, then taken away. They are calmer: every 8 to 15 s (the iPhone more rarely), a lower hop. One timer, one face at
   a time, only those in view. Pointing at the name or touching it gets a wink. Still with Reduce Motion and in a hidden tab. */
(() => {
  // ---------- The script: beats in one loop of LOOP ms. `at` = start of the beat in the loop. ----------
  const SCRIPT = { loop: 12600, beats: [
    { at: 600, kind: 'blink' },      // a plain blink
    { at: 2200, kind: 'hop' },       // a hop: squash, stretch, up 42 units, eyes shut on landing, squash, settle; the hat lags behind
    { at: 4500, kind: 'peek' },      // looks right, then left, leaning a little with the look
    { at: 7300, kind: 'wink' },      // the wink: left eye shut, brow up and tilted, the hat tips
    { at: 9000, kind: 'hophop' },    // two hops, the second lower, eyes smiling shut in the air
    { at: 11000, kind: 'blink2' }    // a double blink
  ] };
  const LEN = { blink: 240, blink2: 520, wink: 760, peek: 1400, hop: 760, hophop: 1160 };

  // ---------- Poses: a pure function of (kind, ms into the beat) ----------
  const io = p => p < .5 ? 4 * p * p * p : 1 - Math.pow(-2 * p + 2, 3) / 2, out = p => 1 - Math.pow(1 - p, 3);
  const bez = (x1, y1, x2, y2) => x => { let a = 0, b = 1, t = x; for (let i = 0; i < 20; i++) { t = (a + b) / 2; const c = 3 * x1 * t * (1 - t) ** 2 + 3 * x2 * t * t * (1 - t) + t ** 3; if (c < x) a = t; else b = t; } return 3 * y1 * t * (1 - t) ** 2 + 3 * y2 * t * t * (1 - t) + t ** 3; };
  const lift = bez(.3, .1, .3, 1);
  // keys: [[ms, value], ...], eased in-out between keys, held outside them
  const track = (u, keys, ease = io) => {
    if (u <= keys[0][0]) return keys[0][1];
    for (let i = 1; i < keys.length; i++) { const [t0, v0] = keys[i - 1], [t1, v1] = keys[i]; if (u <= t1) return t1 > t0 ? v0 + (v1 - v0) * ease((u - t0) / (t1 - t0)) : v1; }
    return keys[keys.length - 1][1];
  };
  const REST = () => ({ y: 0, sx: 1, sy: 1, rot: 0, l: 1, r: 1, lidL: 0, lidR: 0, dx: 0, by: 0, br: 0, hy: 0, hr: 0 });
  const shut = (u, a, b) => u >= a && u <= b;
  // One hop of height h over len ms: crouch, take-off stretch, a parabola in the air, land squash, settle.
  function hop(p, u, len, h) {
    const k = len / 760, c = 120 * k, up = 170 * k, land = 540 * k;
    if (u < up) { p.sy = track(u, [[0, 1], [c, .88], [up, 1.08]]); p.sx = track(u, [[0, 1], [c, 1.08], [up, .94]]); p.by = track(u, [[0, 0], [c, 1.5], [up, 0]]); }
    else if (u < land) { const a = (u - up) / (land - up); p.y = -h * 4 * a * (1 - a); p.sy = track(a, [[0, 1.08], [.35, 1], [.7, 1], [1, 1.06]]); p.sx = track(a, [[0, .94], [.35, 1], [.7, 1], [1, .96]]); p.by = track(a, [[0, 0], [.45, -3], [1, 1]]); p.hy = track(a, [[0, 0], [.55, -5], [1, -2]]); p.hr = track(a, [[0, 0], [.4, -5], [1, 2]]); }
    else { const v = u - land, s = len - land; p.sy = track(v, [[0, 1.06], [s * .3, .86], [s * .65, 1.03], [s, 1]]); p.sx = track(v, [[0, .96], [s * .3, 1.1], [s * .65, .985], [s, 1]]); p.by = track(v, [[0, 1], [s * .35, 2], [s, 0]]); p.hy = track(v, [[0, -2], [s * .35, 3], [s * .7, -1], [s, 0]]); p.hr = track(v, [[0, 2], [s * .4, 4], [s, 0]]); }
    return p;
  }
  function pose(kind, u) {
    const p = REST();
    if (kind === 'blink' || kind === 'blink2') {
      const b = v => v >= 0 && v <= 240 ? track(v, [[0, 1], [108, .1], [144, .1], [240, 1]]) : 1;
      p.l = p.r = kind === 'blink' ? b(u) : Math.min(b(u), b(u - 280));
    } else if (kind === 'wink') {   // the site's wink, as before: 13% shut, the lid 14-76%, open by 92%
      const q = u / 760;
      p.l = q < .13 ? track(q, [[0, 1], [.13, .2]]) : q < .77 ? 0 : track(q, [[.77, .2], [.92, 1]]);
      p.lidL = q >= .14 && q < .77 ? 1 : 0;
      const m = track(q, [[0, 0], [.3, 1], [.68, 1], [1, 0]], lift);
      p.by = -3.5 * m; p.br = -4 * m; p.hy = -4 * m; p.hr = -5 * m; p.rot = -1.5 * m;
    } else if (kind === 'peek') {
      const K = [[0, 0], [260, 1], [640, 1], [900, -1], [1140, -1], [1400, 0]];
      const g = track(u, K); p.dx = 5 * g; p.br = 1.6 * g; p.by = -1.2 * Math.abs(g); p.rot = 1.6 * g; p.hr = 1.8 * g;
    } else if (kind === 'hop') {
      hop(p, u, 760, 42);
      if (shut(u, 520, 640)) p.l = p.r = track(u, [[520, 1], [550, .1], [610, .1], [640, 1]]);
    } else if (kind === 'hophop') {
      if (u < 620) hop(p, u, 620, 32); else hop(p, u - 620, 540, 20);
      if (u >= 700 && u < 1000) { p.l = p.r = 0; p.lidL = p.lidR = 1; } else if (shut(u, 640, 700)) p.l = p.r = track(u, [[640, 1], [700, .2]]); else if (shut(u, 1000, 1080)) p.l = p.r = track(u, [[1000, .2], [1080, 1]]);
    }
    return p;
  }
  // Where the loop is at time t: the beat that runs, and how far into it.
  function at(t) {
    t = ((t % SCRIPT.loop) + SCRIPT.loop) % SCRIPT.loop;
    for (const b of SCRIPT.beats) if (t >= b.at && t < b.at + LEN[b.kind]) return pose(b.kind, t - b.at);
    return REST();
  }

  // ---------- Applying a pose to a drawing (the large icon, or the face laid over a picture) ----------
  const q = (el, s) => el.querySelectorAll(s);
  function apply(el, p, k) {   // k = { hop: how high a small one hops, brow: how much its brow moves, px: CSS px per icon unit }
    const body = el.querySelector('.fc-body'), hopT = `translate(0px,${(p.y * k.hop).toFixed(2)}px) rotate(${p.rot.toFixed(2)}deg) scale(${(1 + (p.sx - 1) * k.hop).toFixed(4)},${(1 + (p.sy - 1) * k.hop).toFixed(4)})`;
    if (body) body.style.transform = hopT;
    else for (const e of [el, el.under]) if (e) e.style.transformOrigin = '50% 90%', e.style.transform = `translate(0px,${(p.y * k.hop * k.px).toFixed(2)}px) rotate(${(p.rot * k.hop).toFixed(2)}deg) scale(${(1 + (p.sx - 1) * k.hop).toFixed(4)},${(1 + (p.sy - 1) * k.hop).toFixed(4)})`;
    const fl = el.querySelector('.fc-floor');
    if (fl) { const a = Math.min(1, -p.y / 42); fl.style.opacity = (a * .42).toFixed(3); fl.style.transform = `scale(${(1 - .4 * a).toFixed(3)},1)`; }
    [['.fc-el', p.l, p.lidL], ['.fc-er', p.r, p.lidR]].forEach(([s, o, lid]) => q(el, s).forEach(g => {
      const open = g.querySelector('.fc-open'), l = g.querySelector('.fc-lid');
      if (open) { open.style.transform = `translateX(${p.dx}px) scaleY(${Math.max(o, .1).toFixed(3)})`; open.style.opacity = o <= 0 ? 0 : 1; }
      if (l) { l.style.opacity = lid; l.style.transform = `translateX(${p.dx}px)`; }
    }));
    q(el, '.fc-b').forEach(b => { b.style.transform = `translate(0px,${(p.by * k.brow).toFixed(2)}px) rotate(${(p.br * k.brow).toFixed(2)}deg)`; });
    q(el, '.fc-hat').forEach(h => { h.style.transform = `translate(0px,${p.hy.toFixed(2)}px) rotate(${p.hr.toFixed(2)}deg)`; });
  }
  function clear(el) { if (!el) return; for (const e of [el, el.under, ...q(el, '.fc-body, .fc-floor, .fc-open, .fc-lid, .fc-b, .fc-hat')]) if (e) { e.style.transform = ''; e.style.opacity = ''; e.style.transformOrigin = ''; } }

  const mq = matchMedia('(prefers-reduced-motion: reduce)'), r = Math.random, next = new WeakMap();
  const SMALL = 'img[src$="assets/favicon.png"], img[src$="assets/icon-256.png"]', BIG = '.face:not(.face-o)';
  const BROW = 'M70.76 124.18C79.77 112.52 90.37 104.04 103.62 103.51C114.75 102.98 122.17 107.22 128 107.75C133.83 107.22 141.25 102.98 152.38 103.51C165.63 104.04 176.23 112.52 185.24 124.18C175.17 117.82 164.57 114.64 152.38 115.17C142.31 115.44 134.36 117.82 128 117.82C121.64 117.82 113.69 115.44 103.62 115.17C91.43 114.64 80.83 117.82 70.76 124.18Z';
  const eye = (side, x) => `<g class="fc-e${side}"><circle class="fc-open" cx="${x}" cy="135.84" r="6.2" fill="#f2f1f0"/><path class="fc-lid" d="M${x - 9} 134.5q9 8 18 0"/></g>`;
  // The same numbers as in face.svg: the black part of the icon, the brow with its glow, the eyes. Only one is on the page at a time.
  const OVER = `<defs><linearGradient id="fo-i" x1="0" y1="89.2" x2="0" y2="115.7" gradientUnits="userSpaceOnUse"><stop stop-color="#fff" stop-opacity=".16"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><linearGradient id="fo-b" x1="0" y1="104.5" x2="0" y2="122.5" gradientUnits="userSpaceOnUse"><stop stop-color="#ffdea0"/><stop offset=".28" stop-color="#ffad44"/><stop offset="1" stop-color="#ff7418"/></linearGradient><filter id="fo-g" x="-25%" y="-130%" width="150%" height="360%" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation="6.2"/></filter></defs><rect x="51.15" y="89.2" width="153.7" height="63.6" rx="31.8"/><rect x="51.15" y="89.2" width="153.7" height="63.6" rx="31.8" fill="url(#fo-i)"/>${eye('l', 106.27)}${eye('r', 149.73)}<g class="fc-b"><path d="${BROW}" fill="#ff7305" filter="url(#fo-g)"/><path d="${BROW}" fill="url(#fo-b)"/></g>`;

  // ---------- One beat at a time, on one face ----------
  let over = null, busy = null, frame = 0, stop = 0;
  function done() { cancelAnimationFrame(frame); clearTimeout(stop); clear(busy); if (over) over.remove(); over = busy = null; }
  function play(el, kind) {
    if (mq.matches || !el || !el.isConnected) return;
    done();
    let target, k;
    if (el.matches(BIG)) { target = busy = el; k = { hop: 1, brow: 1, px: 1 }; }
    else {
      over = busy = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      over.setAttribute('viewBox', '0 0 256 256'); over.setAttribute('aria-hidden', 'true'); over.setAttribute('class', 'face face-o'); over.innerHTML = OVER;
      over.style.cssText = `left:${el.offsetLeft}px;top:${el.offsetTop}px;width:${el.offsetWidth}px;height:${el.offsetHeight}px`; el.after(over);
      over.under = el; target = over; k = { hop: .45, brow: 2.4, px: el.offsetWidth / 256 };
    }
    const t0 = performance.now(), len = LEN[kind];
    const step = now => { const u = now - t0; if (u >= len || busy !== target) return done(); apply(target, pose(kind, u), k); frame = requestAnimationFrame(step); };
    frame = requestAnimationFrame(step); stop = setTimeout(done, len + 400);
  }

  // ---------- The one timer ----------
  const shown = el => { const b = el.getBoundingClientRect(); return b.width > 0 && b.top >= 0 && b.bottom <= innerHeight && b.left >= 0 && b.right <= innerWidth && !(el.checkVisibility && !el.checkVisibility({ opacityProperty: true, visibilityProperty: true })); };
  const faces = () => [...document.querySelectorAll(BIG + ', ' + SMALL)];
  const CALM = ['blink', 'wink', 'peek', 'blink', 'hop', 'wink'];
  let beat = 0, i = 0, calm = 0, big = null;
  function look() {
    beat = 0;
    if (document.hidden || mq.matches) return done();
    const vis = faces().filter(shown), b = vis.find(el => el.matches(BIG));
    if (b) {   // A large icon in view follows the script: beat i now, the next one when the script says.
      if (b !== big) { big = b; i = 0; beat = setTimeout(look, SCRIPT.beats[0].at); return; }
      if (busy && busy !== b) done();
      const n = SCRIPT.beats.length, cur = SCRIPT.beats[i % n], nxt = SCRIPT.beats[(i + 1) % n];
      if (!busy) play(b, cur.kind);
      i++; beat = setTimeout(look, ((nxt.at - cur.at) + SCRIPT.loop) % SCRIPT.loop || SCRIPT.loop); return;
    }
    big = null;
    if (!busy) {
      const t = performance.now(), ready = vis.filter(el => { if (!next.has(el)) next.set(el, t + 2500 + r() * 6000); return next.get(el) <= t; }), el = ready[Math.floor(r() * ready.length)];
      if (el) { play(el, el.met ? CALM[calm++ % CALM.length] : 'wink'); el.met = true; next.set(el, t + (el.closest('.phone') ? 18000 + r() * 22000 : 8000 + r() * 7000)); }
    }
    beat = setTimeout(look, 1000);
  }
  function run() { clearTimeout(beat); beat = 0; big = null; if (!document.hidden && !mq.matches) look(); else done(); }
  if (!window.UNIBROW_FACE_MANUAL) {
    document.addEventListener('visibilitychange', run); mq.addEventListener('change', run); run();
    document.querySelectorAll('.brand, ' + BIG).forEach(e => {
      const wink = () => { if (!busy) play(e.matches(BIG) ? e : e.querySelector('img'), 'wink'); };
      e.addEventListener('pointerenter', v => { if (v.pointerType === 'mouse') wink(); });
      e.addEventListener('pointerdown', wink); e.addEventListener('focusin', wink);
    });
  }
  // For pictures of the icon (the README's animated WebP): the pose at time t of the loop, on a large icon.
  window.UnibrowFaces = { faces, play, SCRIPT, LEN, pose, at: (el, t) => apply(el, at(t), { hop: 1, brow: 1, px: 1 }), clear };
})();
