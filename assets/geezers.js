/* The Geezers: <ub-geezer class="mascot" r="ask" style="--k:1"></ub-geezer> plays the scene of a role (geezers.py names them).
   A drawing is 64 x 64 cells, two to a cell of the first collection: --k is the size of an old cell in pixels, so a figure
   is 20 x --k wide. His place on the page is 26 x 24 of those, feet on its bottom line; what he holds may reach over its edge.
   Calm and cheap: one timer for the page, only what is in view, nothing while the tab is hidden, a rest after every play, never
   two in step. With Reduce Motion he stands in his resting pose. A sheet is fetched when its Geezer comes near the window.
   x="hop-kut laptop-kut" are extras: the first answers a pointer; with `turns` they also come by themselves, one Geezer at a time. */
window.UnibrowGeezers = (() => {
  const DATA = {"ask":"0:180 1:80 2:80 3:100 4:180 5:70 6:70 7:120 7:90 8:90 9:220 10:70 11:220 12:140 13:70 14:270 15:90 16:50 17:80 18:60 19:70 20:70 0:180 1:80 21:80 22:100","done":"0:200 1:70 2:70 3:80 4:120 4:90 5:80 6:90 7:130 8:50 9:60 10:60 11:80 12:80 13:80 14:90 15:90 16:70 17:80 18:80 0:280 19:90 20:80 21:90 22:90 23:80 24:80","error":"0:280 1:100 2:220 3:60 4:60 5:80 6:120 6:90 7:110 8:50 9:60 10:70 11:210 12:130 13:60 14:70 15:70 16:110 17:90 18:50 19:90 20:50 21:80 22:170 23:70 24:90 25:90","update":"0:100 1:70 2:60 3:80 4:70 5:90 6:60 7:60 8:110 9:70 10:60 11:200 12:60 13:50 14:50 15:110 15:90 16:50 17:50 18:80 19:70 20:60 3:80 4:70 21:60 22:90 23:60 7:60","question":"0:130 1:90 2:90 3:90 4:90 5:90 6:80 7:130 8:90 9:90 10:90 11:90 12:80 13:90 14:80 15:50 16:220 17:70 18:80 19:120 19:90 20:80 21:70 22:150 23:90 24:90 25:90 26:90 27:80","run":"0:200 1:200 2:110 3:50 4:60 5:70 6:80 7:90 8:100 9:110 10:70 11:60 12:80 13:220 14:90 15:70 16:80 17:80 18:110 18:90 19:90 20:80 21:70 22:60 23:90 24:80 25:70 26:90","test":"0:230 1:60 2:80 3:80 4:110 4:90 5:110 6:70 7:60 8:50 9:60 10:80 11:70 12:150 13:80 14:180 15:60 16:60 17:80 18:60 19:60 20:140 21:80 22:80 23:70 24:160 25:80 26:70","gate":"0:270 1:90 2:60 3:60 4:80 5:150 2:60 6:60 7:80 8:150 9:80 10:100 11:240 12:70 13:60 14:90 15:120 15:90 16:70 17:60 18:150 19:80 20:80 21:90 22:110 23:70 24:90 25:160 26:80","gate2":"0:150 1:80 2:100 3:170 4:80 2:100 5:170 6:80 7:220 8:70 9:70 10:90 11:120 11:90 12:70 13:60 14:60 15:130 16:90 17:90 18:180 19:90 20:60 21:100 22:80 23:40 24:90 25:80","grow":"0:220 1:90 2:160 3:60 4:80 5:120 5:90 6:70 7:150 8:80 9:110 10:140 11:90 12:70 13:70 14:70 15:70 16:70 17:80 18:260 19:90 20:130 21:90 22:130 23:90","write":"0:320 1:80 2:60 3:50 4:60 5:70 6:90 7:110 7:100 8:80 9:70 10:70 11:60 12:60 13:120 14:70 15:60 16:60 17:120 18:70 19:60 20:60 21:160 22:70 23:50 24:60 25:50 26:70","write2":"0:260 1:100 2:140 3:50 4:50 5:90 6:110 6:90 7:80 8:90 9:80 10:90 11:90 12:70 13:160 14:120 15:60 16:80 17:170 18:110 19:60 20:50 21:70 22:80 23:130 24:130 25:80","git":"0:300 1:70 2:200 3:70 4:60 5:60 6:70 7:100 8:110 8:100 9:90 10:60 11:50 12:70 13:70 14:70 15:80 16:80 17:90 18:110 19:110 20:80 21:80 22:100","web":"0:260 1:90 2:100 3:200 4:60 5:70 6:80 7:120 7:100 8:80 9:70 10:60 11:80 12:180 13:90 14:50 15:50 16:50 17:60 18:80 19:90 20:110 21:220 22:90 23:80 24:80 25:90","plan":"0:300 1:80 2:50 3:60 4:90 5:120 5:100 6:90 7:50 8:40 9:80 10:60 11:180 12:60 13:40 14:80 15:60 16:200 17:50 18:90 19:70 20:90 21:240 22:80 23:70 24:80 25:80 26:90 27:90","done2":"0:210 1:110 2:60 3:50 4:80 5:90 6:70 7:90 8:80 9:150 10:70 11:70 12:120 12:90 13:70 14:70 15:60 16:220 17:90 18:170 19:80 20:90 21:70 22:70 23:70 24:70 25:80 26:80","done3":"0:160 1:110 2:90 3:90 4:160 5:110 6:80 7:80 8:60 9:70 10:100 11:120 11:90 12:90 13:60 14:60 15:80 16:80 17:90 18:120 19:160 20:70 21:80 22:70 23:90 24:90 25:110 26:90 27:90","error2":"0:210 1:150 2:90 3:90 4:90 5:90 6:90 7:90 8:90 7:90 9:90 10:90 11:130 12:90 13:90 14:100 15:100 16:100 17:80 18:60 19:80 20:90 21:90 22:120 22:90 23:110 24:50 25:90 26:60","error3":"0:190 1:80 2:50 3:90 4:70 5:50 6:90 7:90 8:180 9:80 10:80 11:110 12:70 13:100 14:90 15:80 16:110 17:130 18:170 19:110 19:90 20:80 21:80 22:80 23:80 24:60 25:80 26:90","update2":"0:240 1:50 2:50 3:60 4:80 5:90 6:110 6:90 7:70 8:70 9:90 10:50 11:60 12:70 13:70 14:50 15:50 16:70 17:70 18:50 19:50 20:70 21:60 22:60 23:70 24:260 25:80 26:80","row-bash":"0:200 1:60 2:70 3:120 3:90 4:70 5:110 6:90 7:80 8:110 9:90 10:50 11:60 12:80 13:120 14:90 15:80 16:110 17:90 18:50 19:60 20:80 21:120 22:90 23:90 24:110 25:90","row-plan":"0:220 1:60 2:50 3:70 4:70 5:80 6:110 6:100 7:80 8:90 9:60 10:50 11:50 12:60 13:70 14:140 15:70 16:60 17:70 18:90 19:60 20:60 21:60 22:60 23:80 24:40 25:50 26:70","faq":"0:300 1:90 2:60 3:90 4:60 5:90 6:120 6:90 7:90 8:80 9:110 10:130 11:60 12:60 13:70 14:90 15:200 16:100 17:90 18:90 19:150 20:100 21:90 22:90 23:150 24:90 25:70","faq-kut":"0:280 1:80 2:180 3:60 4:60 5:80 6:90 7:110 7:90 8:90 9:90 10:90 11:60 12:50 13:80 14:70 15:220 16:80 17:70 18:280 19:50 20:50 19:50 21:80 22:70","faq-dyak":"0:260 1:80 2:90 3:200 4:60 5:80 6:120 6:90 7:80 8:60 9:70 10:90 11:60 12:70 13:230 14:80 15:60 16:80 17:230 18:160 19:60 20:90 21:50 22:70 23:80","faq-zhar":"0:280 1:90 2:110 2:90 3:110 4:90 5:80 6:70 7:70 8:70 9:80 10:70 11:70 12:70 13:70 14:70 15:80 16:70 17:70 18:70 19:70 20:70 21:80 22:70 23:70 24:70 25:70 26:70 27:90","hug":"0:230 1:70 2:70 3:80 4:230 5:90 6:90 7:70 8:70 9:140 10:100 10:100 11:80 12:60 13:70 14:160 15:80 16:170 17:60 18:90 19:60 20:60 21:220 22:70 23:70 24:80","lost":"0:80 1:90 2:90 3:110 4:90 5:110 6:90 5:130 7:160 8:90 9:110 10:80 11:250 12:90 13:90 14:80 15:130 15:90 16:110 17:70 18:80 19:170 20:100 21:100 22:80 23:90 24:90 25:110","p-kut":"0:100 1:100 2:60 3:80 4:60 5:120 6:100 7:80 8:80 9:100 10:120 11:100 12:100 13:100 14:100 15:100 16:120 17:100 18:80 19:100 20:120 21:100 20:100 22:100 0:100 1:100 23:100 24:100 25:100 26:120 27:100 28:80 29:80 30:100 31:120 32:100 33:100 34:100 35:100 36:100 37:60 38:70 18:90 19:90 39:70 40:60 20:100 22:100","p-zhar":"0:200 1:60 2:80 3:60 4:120 5:100 6:160 7:100 8:120 9:100 10:300 11:320 12:80 13:100 14:120 15:200 16:100 0:300 17:200 18:120 19:100 20:80 21:80 22:100 23:220 24:100 25:100 26:100 27:100 28:60 29:70 30:90 31:90 32:70 33:60 34:100 35:100","p-bublik":"0:200 1:60 2:80 3:60 4:220 5:160 6:100 7:420 8:100 9:320 10:180 11:220 0:500 12:100 13:100 14:120 15:100 16:80 17:80 18:100 19:120 20:100 21:100 22:100 23:100 9:100 24:60 25:70 10:180 26:70 27:60 0:200","p-vershok":"0:200 1:60 2:80 3:60 4:220 5:80 6:80 7:100 8:120 9:100 10:200 11:420 12:180 13:220 0:500 14:200 15:120 16:100 17:80 18:80 19:100 20:120 21:100 22:100 23:100 24:100 25:100 26:60 27:70 12:180 28:70 29:60 0:200","p-mokh":"0:200 1:60 2:80 3:60 4:120 5:100 6:80 7:80 8:100 9:220 10:100 11:100 12:100 13:320 14:80 15:100 0:620 16:100 17:200 18:120 19:100 20:80 21:80 22:100 23:120 24:200 25:100 26:100 27:100 28:60 29:70 14:90 15:90 30:70 31:60 0:200","p-zhito":"0:200 1:60 2:80 3:60 4:120 5:100 6:260 7:320 8:520 9:80 10:100 0:720 11:200 12:120 13:100 14:80 15:80 16:100 17:120 18:100 19:100 20:100 21:100 7:100 22:60 23:70 9:90 10:90 24:70 1:60 0:200","p-dyak":"0:100 1:100 2:60 3:80 4:60 5:120 6:100 7:80 8:80 9:100 10:120 11:200 12:100 13:100 14:100 15:120 16:100 17:80 18:100 19:120 20:100 0:300 1:100 21:100 22:100 23:100 24:120 25:100 26:80 27:80 28:100 29:120 30:100 31:100 32:100 33:100 34:100 35:60 36:70 17:90 18:90 37:70 38:60 0:200","p-par":"0:200 1:60 2:80 3:60 4:220 5:80 6:80 7:100 8:120 9:300 8:100 10:100 11:120 12:100 13:80 14:100 15:120 0:600 16:100 17:100 18:120 19:100 20:80 21:80 22:100 23:120 24:100 25:100 26:100 27:100 8:100 28:60 29:70 13:90 14:90 30:70 1:60 0:200","hop-kut":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-zhar":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-bublik":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-vershok":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:190 0:120","hop-mokh":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-zhito":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-dyak":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","hop-par":"0:90 1:70 2:80 3:90 4:40 5:50 6:60 7:90 8:100 9:60 10:50 11:50 12:80 13:70 14:70 15:90 16:100 0:120","laptop-kut":"0:100 1:110 2:80 3:90 4:90 5:90 6:70 7:80 8:70 9:170 10:90 11:50 12:60 13:70 14:80 15:80 16:70 17:60 18:40 19:40 20:70 21:70 22:150 23:60 24:60 25:260 26:60 27:50 28:50 29:90 30:50 31:120 32:50 33:50 34:90 35:200 36:50 37:50 38:90 39:50 40:50 41:120 42:70 43:140 44:70 45:320 46:90 47:60 48:60 23:50 49:90 50:80 51:90 52:70 53:80 54:90 55:90 56:90 57:160 0:120","laptop-zhar":"0:100 1:110 2:80 3:90 4:80 5:90 6:90 7:90 8:70 9:80 10:70 11:170 12:90 13:50 14:60 15:70 16:80 17:80 18:70 19:60 20:40 21:40 22:70 23:70 24:150 25:60 26:60 27:260 28:60 29:50 30:50 31:90 32:50 33:120 34:50 35:50 36:90 37:200 38:50 39:50 40:90 41:50 42:50 43:120 44:70 45:140 46:70 47:320 48:90 49:60 50:60 51:50 52:90 53:80 54:90 55:70 56:80 57:90 58:80 59:80 60:80 61:100 62:160 0:120","laptop-bublik":"0:100 1:110 2:80 3:90 4:90 3:90 5:70 6:80 7:70 8:170 9:90 10:50 11:60 12:70 13:80 14:80 15:70 16:60 17:40 18:40 19:70 20:70 21:150 22:60 23:60 24:260 25:60 26:50 27:50 28:90 29:50 30:120 31:50 32:50 33:90 34:200 35:50 36:50 37:90 38:50 39:50 40:120 41:70 42:140 43:70 44:320 45:90 46:60 47:60 22:50 48:90 49:80 50:90 51:70 52:80 53:90 54:90 55:90 56:160 0:120","laptop-vershok":"0:100 1:110 2:80 3:90 4:90 3:90 5:70 6:80 7:70 8:170 9:90 10:50 11:60 12:70 13:80 14:80 15:70 16:60 17:40 18:40 19:70 20:70 21:150 22:60 23:60 24:260 25:60 26:50 27:50 28:90 29:50 30:120 31:50 32:50 33:90 34:200 35:50 36:50 37:90 38:50 39:50 40:120 41:70 42:140 43:70 44:320 45:90 46:60 47:60 48:50 49:90 50:80 51:90 52:70 53:80 54:90 55:90 56:90 57:160 0:120","laptop-mokh":"0:100 1:110 2:80 3:90 4:90 5:90 6:70 7:80 8:70 9:170 10:90 11:50 12:60 13:70 14:80 15:80 16:70 17:60 18:40 19:40 20:70 21:70 22:150 23:60 24:60 25:260 26:60 27:50 28:50 29:90 30:50 31:120 32:50 33:50 34:90 35:200 36:50 37:50 38:90 39:50 40:50 41:120 42:70 43:140 44:70 45:320 46:90 47:60 48:60 23:50 49:90 50:80 51:90 52:70 53:80 54:90 55:90 56:90 57:160 0:120","laptop-zhito":"0:100 1:110 2:80 3:90 4:90 5:90 6:70 7:80 8:70 9:170 10:90 11:50 12:60 13:70 14:80 15:80 16:70 17:60 18:40 19:40 20:70 21:70 22:150 23:60 24:60 25:260 26:60 27:50 28:50 29:90 30:50 31:120 32:50 33:50 34:90 35:200 36:50 37:50 38:90 39:50 40:50 41:120 42:70 43:140 44:70 45:320 46:90 47:60 48:60 23:50 49:90 50:80 51:90 52:70 53:80 54:90 55:90 56:90 57:90 58:160 0:120","laptop-dyak":"0:100 1:110 2:80 3:90 4:90 5:90 6:70 7:80 8:70 9:170 10:90 11:50 12:60 13:70 14:80 15:80 16:70 17:60 18:40 19:40 20:70 21:70 22:150 23:60 24:60 25:260 26:60 27:50 28:50 29:90 30:50 31:120 32:50 33:50 34:90 35:200 36:50 37:50 38:90 39:50 40:50 41:120 42:70 43:140 44:70 45:320 46:90 47:60 48:60 23:50 49:90 50:80 51:90 52:70 53:80 54:90 55:90 56:90 57:160 0:120","laptop-par":"0:100 1:90 2:90 3:110 4:80 5:90 6:90 7:90 8:70 9:80 10:70 11:170 12:90 13:50 14:60 15:70 16:80 17:80 18:70 19:60 20:40 21:40 22:70 23:70 24:150 25:60 26:60 27:260 28:60 29:50 30:50 31:90 32:50 33:120 34:50 35:50 36:90 37:200 38:50 39:50 40:90 41:50 42:50 43:120 44:70 45:140 46:70 47:320 48:90 49:60 50:60 25:50 51:90 52:80 53:90 54:70 55:80 56:90 57:90 58:90 59:90 60:90 61:160 0:120"};
  const BASE = new URL('geezers/', document.currentScript.src).href, CELLS = 64, FLOOR = 4;   // four empty rows under the feet
  const mq = matchMedia('(prefers-reduced-motion: reduce)'), all = new Set(), live = new Set(), sheets = {}, gone = {};
  const some = (a, b) => a + Math.random() * (b - a);

  function sheet(role) {
    if (sheets[role]) return sheets[role];
    const s = sheets[role] = { img: new Image(), steps: DATA[role].split(' ').map(x => x.split(':').map(Number)), ok: false };
    s.long = s.steps.reduce((t, x) => t + x[1], 0);
    s.img.onload = () => { s.ok = true; all.forEach(el => { if (el.scene === role) { draw(el); start(el); } }); };
    s.img.onerror = () => { setTimeout(() => { delete sheets[role]; all.forEach(el => { if (el.scene === role) sheet(role); }); }, 4000); };   // asked again, not soon
    s.img.src = BASE + role + '.webp';
    return s;
  }
  // Whole device pixels per cell. Only on a screen that is not Retina has a small drawing fewer pixels than cells; the drawn iPhone is
  // scaled as one piece by its styles, so there the picture is made larger and the browser brings it down.
  function fit(el) {
    const d = devicePixelRatio || 1, cell = el.k / 2 * d;
    if (el.scaled) return [CELLS * Math.ceil(cell), CELLS * el.k / 2];
    const w = cell < .75 ? Math.round(CELLS * cell) : CELLS * Math.max(1, Math.round(cell));
    return [w, w / d];
  }
  function measure(el) {
    el.k = parseFloat(getComputedStyle(el).getPropertyValue('--k')) || 1;
    const d = devicePixelRatio || 1, snap = v => Math.round(v * d) / d, [w, css] = fit(el), c = el.canvas;
    el.key = ''; c.width = c.height = w; c.style.width = c.style.height = css + 'px';
    c.style.left = snap((26 * el.k - css) / 2) + 'px'; c.style.bottom = snap(-FLOOR * css / CELLS) + 'px';
  }
  function draw(el) {
    const s = sheet(el.scene), f = s.steps[el.i][0], key = el.scene + f, c = el.canvas; if (!s.ok || el.key === key) return;
    const x = c.getContext('2d'); el.key = key; x.clearRect(0, 0, c.width, c.width);
    x.imageSmoothingEnabled = c.width < CELLS; x.imageSmoothingQuality = 'high';
    x.drawImage(s.img, 0, f * CELLS, CELLS, CELLS, 0, 0, c.width, c.width);
  }
  let busy = 0;
  function next(el, t) {
    const steps = sheet(el.scene).steps;
    if (++el.i < steps.length) { draw(el); el.due = t + steps[el.i][1]; return; }
    el.i = 0; el.scene = el.role; el.plays++; draw(el);
    el.due = t + (el.role.startsWith('p-') ? some(300, 1600) : some(1600, 4200));
    if (el.extras && el.hasAttribute('turns') && el.plays > 1 && t > busy) {
      const x = el.extras[el.turn % el.extras.length], s = sheet(x);   // the first time it is only fetched, and played after his next rest
      if (s.ok) { el.turn++; el.scene = x; el.plays = 0; el.due = t + some(200, 700); busy = el.due + s.long + 1800; }
    }
  }
  let timer = 0;
  function tick() {
    timer = 0; const t = performance.now(); let first = Infinity;
    live.forEach(el => { if (t >= el.due - 4) next(el, t); first = Math.min(first, el.due); });
    if (live.size && !document.hidden) timer = setTimeout(tick, Math.max(12, first - performance.now()));
  }
  const wake = () => { clearTimeout(timer); timer = 0; if (live.size && !document.hidden) tick(); };
  function start(el) {
    if (el.seen && !mq.matches && sheet(el.scene).ok) {
      if (!live.has(el)) { live.add(el); if (!(el.due > performance.now())) el.due = performance.now() + some(150, 2600); wake(); }
    } else {
      live.delete(el);
      if (mq.matches && el.canvas) { el.i = 0; el.scene = el.role; draw(el); }
    }
  }
  const near = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { near.unobserve(e.target); sheet(e.target.scene); } }), { rootMargin: '600px' });
  const io = new IntersectionObserver(es => es.forEach(e => {
    const el = e.target; el.seen = e.isIntersecting; start(el);
    if (el.seen && el.closest('#stage, .phone')) warm();
  }));
  // The demo changes its scenes quickly: once it is in view, the rest of its sheets follow one by one.
  let warmed = false;
  function warm() {
    if (warmed) return; warmed = true;
    const rest = Object.keys(DATA).filter(r => !/^(p|hop|laptop|faq|row)\b|^(hug|lost)$/.test(r));
    const one = () => { const r = rest.shift(); if (!r) return; const i = sheet(r).img; if (i.complete) one(); else { i.addEventListener('load', one, { once: true }); i.addEventListener('error', one, { once: true }); } };
    (window.requestIdleCallback || setTimeout)(one);
  }
  document.addEventListener('visibilitychange', wake);
  mq.addEventListener('change', () => all.forEach(start));
  addEventListener('resize', () => all.forEach(el => { measure(el); draw(el); }));   // also a zoom, or a window moved to another screen
  document.addEventListener('pointerover', e => {
    const place = e.target.closest && e.target.closest('[data-geezer]'), el = place && place.querySelector('ub-geezer');
    if (!el || place.contains(e.relatedTarget) || !live.has(el) || !el.extras || el.scene !== el.role) return;
    const s = sheet(el.extras[0]), go = () => { if (el.scene === el.role) { el.scene = el.extras[0]; el.i = 0; el.due = 0; busy = performance.now() + s.long + 1800; wake(); } };
    if (s.ok) go(); else s.img.addEventListener('load', go, { once: true });
  });

  customElements.define('ub-geezer', class extends HTMLElement {
    connectedCallback() {
      const t = performance.now(); this.role = this.scene = this.getAttribute('r'); this.i = 0; this.due = 0; this.plays = 0; this.turn = Math.floor(some(0, 2));
      this.extras = this.getAttribute('x')?.split(' '); this.setAttribute('aria-hidden', 'true');
      // The demo writes its cards anew when something changes: the same Geezer goes on where he was.
      const g = gone[this.role]; if (g && t - g.t < 60) { this.i = g.i; this.due = g.due; delete gone[this.role]; }
      this.scaled = !!this.closest('.phone-ui'); this.canvas = document.createElement('canvas'); this.replaceChildren(this.canvas);
      all.add(this); measure(this); if (sheets[this.role]) draw(this);
      near.observe(this); io.observe(this);
    }
    scale(k) { this.style.setProperty('--k', k); if (this.canvas) { measure(this); draw(this); } }
    disconnectedCallback() {
      if (this.scene === this.role) gone[this.role] = { i: this.i, due: this.due, t: performance.now() };
      all.delete(this); live.delete(this); near.unobserve(this); io.unobserve(this);
    }
  });
  return { html: (role, k = 1, cls = '') => `<ub-geezer class="mascot${cls ? ' ' + cls : ''}" r="${role}" style="--k:${k}" aria-hidden="true"></ub-geezer>` };
})();
