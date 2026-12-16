/* The app's icon winks, wherever it is on a page. The large icons are drawings with a face (face.svg). The small ones, in the
   header, the footer and on the drawn iPhone, are pictures: for the moment of a blink or a wink the same face is laid over the
   picture, then taken away, so at rest nothing but the icon itself is there. One timer for all of them, one face at a time, only
   those in view: a large one every few seconds, a small one every 8 to 15, one on the iPhone more rarely. Pointing at the name
   or touching it gets a wink. Still with Reduce Motion and in a hidden tab. */
(() => {
  const mq = matchMedia('(prefers-reduced-motion: reduce)'), r = Math.random, next = new WeakMap();
  const SMALL = 'img[src$="assets/favicon.png"], img[src$="assets/icon-256.png"]', BIG = '.face:not(.face-o)';
  const BROW = 'M70.76 124.18C79.77 112.52 90.37 104.04 103.62 103.51C114.75 102.98 122.17 107.22 128 107.75C133.83 107.22 141.25 102.98 152.38 103.51C165.63 104.04 176.23 112.52 185.24 124.18C175.17 117.82 164.57 114.64 152.38 115.17C142.31 115.44 134.36 117.82 128 117.82C121.64 117.82 113.69 115.44 103.62 115.17C91.43 114.64 80.83 117.82 70.76 124.18Z';
  const eye = (side, x) => `<g class="fc-e${side}"><circle class="fc-open" cx="${x}" cy="135.84" r="6.2" fill="#f2f1f0"/><path class="fc-lid" d="M${x - 9} 134.5q9 8 18 0"/></g>`;
  // The same numbers as in face.svg: the black part of the icon, the brow with its glow, the eyes. Only one is on the page at a time.
  const OVER = `<defs><linearGradient id="fo-i" x1="0" y1="89.2" x2="0" y2="115.7" gradientUnits="userSpaceOnUse"><stop stop-color="#fff" stop-opacity=".16"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><linearGradient id="fo-b" x1="0" y1="104.5" x2="0" y2="122.5" gradientUnits="userSpaceOnUse"><stop stop-color="#ffdea0"/><stop offset=".28" stop-color="#ffad44"/><stop offset="1" stop-color="#ff7418"/></linearGradient><filter id="fo-g" x="-25%" y="-130%" width="150%" height="360%" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation="6.2"/></filter></defs><rect x="51.15" y="89.2" width="153.7" height="63.6" rx="31.8"/><rect x="51.15" y="89.2" width="153.7" height="63.6" rx="31.8" fill="url(#fo-i)"/>${eye('l', 106.27)}${eye('r', 149.73)}<g class="fc-b"><path d="${BROW}" fill="#ff7305" filter="url(#fo-g)"/><path d="${BROW}" fill="url(#fo-b)"/></g>`;
  let over = null, busy = null, off = 0;
  function done() { clearTimeout(off); if (over) over.remove(); if (busy) busy.classList.remove('blink', 'wink'); over = busy = null; }
  function play(el, what) {
    if (mq.matches || !el || !el.isConnected) return;
    done();
    if (el.matches(BIG)) { el.getBoundingClientRect(); busy = el; }
    else {
      over = busy = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      over.setAttribute('viewBox', '0 0 256 256'); over.setAttribute('aria-hidden', 'true'); over.setAttribute('class', 'face face-o'); over.innerHTML = OVER;
      over.style.cssText = `left:${el.offsetLeft}px;top:${el.offsetTop}px;width:${el.offsetWidth}px;height:${el.offsetHeight}px`; el.after(over);
    }
    busy.classList.add(what); off = setTimeout(done, what === 'wink' ? 780 : 260);
  }
  const shown = el => { const b = el.getBoundingClientRect(); return b.width > 0 && b.top >= 0 && b.bottom <= innerHeight && b.left >= 0 && b.right <= innerWidth && !(el.checkVisibility && !el.checkVisibility({ opacityProperty: true, visibilityProperty: true })); };
  const faces = () => [...document.querySelectorAll(BIG + ', ' + SMALL)];
  const pause = el => el.matches(BIG) ? 2600 + r() * 4400 : el.closest('.phone') ? 18000 + r() * 22000 : 8000 + r() * 7000;
  function look() {
    if (busy) return;
    const t = performance.now(), ready = faces().filter(shown).filter(el => {
      if (!next.has(el)) next.set(el, t + (el.matches(BIG) ? 1000 : 2500 + r() * 6000));
      return next.get(el) <= t;
    }), el = ready[Math.floor(r() * ready.length)];
    if (!el) return;
    play(el, el.met && r() < .7 ? 'blink' : 'wink'); el.met = true; next.set(el, t + pause(el));
  }
  let beat = 0;
  function run() { clearInterval(beat); beat = 0; if (!document.hidden && !mq.matches) beat = setInterval(look, 1000); else done(); }
  document.addEventListener('visibilitychange', run); mq.addEventListener('change', run); run();
  document.querySelectorAll('.brand, ' + BIG).forEach(e => {
    const wink = () => { if (!busy) play(e.matches(BIG) ? e : e.querySelector('img'), 'wink'); };
    e.addEventListener('pointerenter', v => { if (v.pointerType === 'mouse') wink(); });
    e.addEventListener('pointerdown', wink); e.addEventListener('focusin', wink);
  });
  window.UnibrowFaces = { faces, play };
})();
