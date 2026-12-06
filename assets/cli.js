/* The CLI page's terminal: it plays the setup, one command after another. Every line is in the page's markup
   (written from the real command's output); this script only shows them in time. Without it, and with reduced
   motion, the page shows the finished transcript. */
(() => {
  const screen = document.getElementById('cli-screen');
  if (!screen) return;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const lines = document.getElementById('cli-lines'), term = document.getElementById('cli-live'), title = document.getElementById('cli-title');
  const steps = [...document.querySelectorAll('#cli-steps [data-clip]')], order = steps.map(b => b.dataset.clip);
  const pauseBtn = document.getElementById('cli-pause'), replayBtn = document.getElementById('cli-replay');
  const status = document.getElementById('cli-status'), say = document.getElementById('cli-say');
  const clips = {};
  screen.querySelectorAll('.cl').forEach(c => { clips[c.dataset.clip] = c.cloneNode(true); });
  const label = id => steps.find(b => b.dataset.clip === id).querySelector('span').textContent;
  const note = id => steps.find(b => b.dataset.clip === id).dataset.note || '';
  const IDLE = 'Plays by itself. Choose a step to play from there.';

  function mark(id, done) {
    const n = done ? order.length : order.indexOf(id);
    steps.forEach((b, i) => { b.classList.toggle('past', i < n); if (i === n) b.setAttribute('aria-current', 'step'); else b.removeAttribute('aria-current'); });
    title.textContent = id === 'request' ? 'ssh · payments-api' : 'ssh';
  }

  // ---------- Reduced motion: the transcript stays whole; a step leads to its part of it ----------
  if (reduce) {
    document.documentElement.classList.add('cli-still');
    status.textContent = 'The whole setup, as a transcript. Choose a step to jump to it.';
    steps.forEach(b => b.addEventListener('click', () => {
      mark(b.dataset.clip); title.textContent = 'ssh';
      screen.querySelector('[data-clip="' + b.dataset.clip + '"]').scrollIntoView({ block: 'center' });
    }));
    return;
  }

  // ---------- Playing ----------
  let run = 0, held = false, paused = false, ended = false;
  const waiting = () => held || paused;
  // Time that stands still while a person points at the terminal, has the keyboard in it, or pressed Pause.
  const sleep = (ms, id) => new Promise((res, rej) => {
    let left = ms, last = performance.now();
    const tick = () => {
      if (id !== run) return rej(new Error('stopped'));
      const now = performance.now(); if (!waiting()) left -= now - last; last = now;
      if (left <= 0) res(); else setTimeout(tick, 30);
    };
    tick();
  });
  // The window shows whole lines only: once it is full it scrolls by lines, never through the middle of one.
  function settle() {
    const lh = parseFloat(getComputedStyle(lines).lineHeight);
    lines.style.paddingBottom = '0px';
    const over = lines.offsetHeight - screen.clientHeight;
    if (over <= 0) { screen.scrollTop = 0; return; }
    const pad = (lh - over % lh) % lh;
    lines.style.paddingBottom = pad + 'px'; screen.scrollTop = over + pad;
  }
  const put = (box, el) => { box.appendChild(el); settle(); };
  // The caret blinks while it waits and stays lit while the keys go down.
  async function type(el, text, per, lead, id) {
    el.textContent = ''; el.classList.add('caret');
    await sleep(lead, id);
    el.classList.add('typing');
    for (const ch of text) { el.textContent += ch; settle(); await sleep(per, id); }
    await sleep(260, id);
    el.classList.remove('caret', 'typing');
  }
  async function playClip(cid, id) {
    const box = document.createElement('div');
    box.className = 'cl'; box.dataset.clip = cid; put(lines, box);
    mark(cid); say.textContent = label(cid); renderStatus(cid);
    for (const src of clips[cid].children) {
      const ln = src.cloneNode(true), k = ln.dataset.k, typed = ln.querySelector('[data-typed]');
      if (k === 'kill') {
        // The request is answered somewhere else: the first choice lights up, then the prompt gives way to the result.
        const ask = box.querySelector('[data-k="ask"]');
        await sleep(1900, id); ask.querySelector('.t-choice').classList.add('press');
        await sleep(700, id); ask.remove(); put(box, ln); await sleep(400, id); continue;
      }
      if (ln.dataset.wait) await sleep(+ln.dataset.wait, id);
      if (typed) {
        const text = typed.textContent; typed.textContent = ''; put(box, ln);
        await type(typed, text, k === 'type' ? 120 : text.length > 30 ? 20 : 34, k === 'type' ? 1000 : 320, id);
        continue;
      }
      put(box, ln);
      await sleep(k === 'note' ? 0 : k === 'ask' ? 400 : ln.textContent.trim() ? 140 : 50, id);
    }
  }
  async function playFrom(i) {
    const id = ++run; lines.replaceChildren(); settle(); ended = false;
    try {
      for (let k = i; k < order.length; k++) { await playClip(order[k], id); await sleep(k === order.length - 1 ? 600 : 1200, id); }
      mark('request', true); ended = true; status.textContent = 'That is the whole setup. Replay plays it again.';
    } catch (e) { /* another run took over */ }
  }
  let current = '';
  function renderStatus(cid) {
    if (cid !== undefined) current = cid;
    if (ended) return;
    status.textContent = paused ? 'Paused.' : held ? 'Paused while you read. Move away and it goes on.' : note(current) || IDLE;
  }
  function setPaused(v) {
    paused = v;
    pauseBtn.setAttribute('aria-pressed', String(v)); pauseBtn.querySelector('span').textContent = v ? 'Play' : 'Pause';
    pauseBtn.querySelector('use').setAttribute('href', v ? '#i-play' : '#i-pause');
    term.classList.toggle('held', waiting()); renderStatus();
  }
  const hold = v => { held = v; term.classList.toggle('held', waiting()); renderStatus(); };
  steps.forEach((b, i) => b.addEventListener('click', () => { setPaused(false); playFrom(i); }));
  pauseBtn.addEventListener('click', () => setPaused(!paused));
  replayBtn.addEventListener('click', () => { setPaused(false); playFrom(0); });
  term.addEventListener('pointerenter', e => { if (e.pointerType !== 'touch') hold(true); });
  term.addEventListener('pointerleave', () => hold(false));
  term.addEventListener('focusin', () => hold(true));
  term.addEventListener('focusout', () => hold(false));

  // The finished transcript gives way to the live one when the terminal comes into view.
  screen.classList.add('live');
  let started = false;
  const go = () => { if (started) return; started = true; playFrom(0); };
  lines.replaceChildren(); status.textContent = IDLE;
  if ('IntersectionObserver' in window) new IntersectionObserver((es, o) => { if (es.some(e => e.isIntersecting)) { o.disconnect(); go(); } }, { threshold: .3 }).observe(term);
  else go();
})();
