/* The large app icon is a drawing with a face (face_svg in pages.py). Now and then it blinks, and sometimes the left eye
   winks and the brow goes up on the other side, as the app's own glyph does. One timer; it stops while the icon or the tab
   is not in view. Still with Reduce Motion. A pointer or a tap gets a wink. */
(() => {
  const face = document.querySelector('.face'), mq = matchMedia('(prefers-reduced-motion: reduce)');
  if (!face) return;
  let wait = 0, off = 0, seen = false, met = false;
  function play(what) {
    if (mq.matches) return;
    clearTimeout(off); face.classList.remove('blink', 'wink'); face.getBoundingClientRect(); face.classList.add(what);
    off = setTimeout(() => face.classList.remove(what), 900);
  }
  function next() {
    wait = setTimeout(() => { play(!met || Math.random() < .25 ? 'wink' : 'blink'); met = true; next(); }, met ? 2600 + Math.random() * 4400 : 1200);
  }
  function run() { clearTimeout(wait); if (seen && !document.hidden && !mq.matches) next(); }
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }, { threshold: .5 }).observe(face);
  document.addEventListener('visibilitychange', run);
  mq.addEventListener('change', run);
  face.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') play('wink'); });
  face.addEventListener('click', () => play('wink'));
})();
