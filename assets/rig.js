/* The linked demo on the home page: the four host tabs, the story's six steps, and the terminal of a host
   without a display. The terminal is one more view of the scenario in demo.js, next to the notch and the iPhone. */
(() => {
  const D = window.UnibrowDemo, root = document.documentElement;
  const tabs = [...document.querySelectorAll('.devs [role="tab"]')];
  if (!D || !tabs.length) return;
  const rig = document.getElementById('rig'), screen = rig.querySelector('.rig-screen'), headlessEl = rig.querySelector('.rig-headless');
  const live = document.getElementById('dev-live'), out = document.getElementById('hterm-live'), title = document.getElementById('hterm-title');
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const isHeadless = () => root.dataset.device === 'headless';

  // ---------- Host tabs ----------
  function set(device, focus, quiet) {
    const tab = tabs.find(t => t.dataset.device === device) || tabs[0];
    device = tab.dataset.device;
    root.dataset.device = device; root.dataset.cutout = device === 'island' ? 'island' : 'notch';
    try { localStorage.setItem('unibrow.device', device); localStorage.setItem('unibrow.cutout', root.dataset.cutout); } catch (e) {}
    tabs.forEach(t => { const on = t === tab; t.setAttribute('aria-selected', String(on)); t.tabIndex = on ? 0 : -1; });
    if (focus) tab.focus();
    rig.setAttribute('aria-labelledby', tab.id);
    const h = device === 'headless';
    screen.inert = h; headlessEl.inert = !h;
    render();
    document.dispatchEvent(new CustomEvent('unibrow:device', { detail: device }));
    if (!quiet && live) { const t = document.querySelector('[data-device-text="' + device + '"]'); live.textContent = t ? t.textContent.trim() : ''; }
  }
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => set(t.dataset.device));
    t.addEventListener('keydown', e => {
      const n = tabs.length;
      const to = e.key === 'ArrowRight' || e.key === 'ArrowDown' ? (i + 1) % n : e.key === 'ArrowLeft' || e.key === 'ArrowUp' ? (i + n - 1) % n : e.key === 'Home' ? 0 : e.key === 'End' ? n - 1 : -1;
      if (to < 0) return;
      e.preventDefault(); set(tabs[to].dataset.device, true);
    });
  });

  // ---------- The story: every caption is a button that plays its step ----------
  const steps = [...document.querySelectorAll('.story [data-step]')];
  function showStep(n) {
    steps.forEach(b => { const k = +b.dataset.step; b.classList.toggle('past', k < n); if (k === n) b.setAttribute('aria-current', 'step'); else b.removeAttribute('aria-current'); });
  }
  steps.forEach(b => b.addEventListener('click', () => { if (+b.dataset.step <= D.steps) D.play(+b.dataset.step); }));

  // ---------- The terminal of a host without a display ----------
  let shown = 'payments-api', pin = null, pressT = [];
  const HOW = { command: ['allow', 'always', 'deny'], edit: ['allow', 'always', 'deny'], plan: ['allow', 'deny'] };
  function render() {
    if (!out) return;
    const st = D.state, key = st.pending[0];
    if (pin) shown = pin;
    else if (key) shown = D.requests[key].project;
    else if (D.sessions[st.focus] && st.where[st.focus] !== 'phone') shown = st.focus;
    const se = D.sessions[shown], had = out.contains(document.activeElement);
    const L = [];
    L.push('<span class="t-p">$ </span><span class="t-c">cd ' + esc(se.path) + ' &amp;&amp; claude</span>');
    L.push('<span class="t-c">&gt; ' + esc(se.prompt) + '</span>');
    se.steps.forEach(x => L.push('<span class="t-dim">' + esc(x[2]) + '</span>'));
    (st.log[shown] || []).slice(-5).forEach(e => {
      if (e.t === 'res') L.push('<span class="' + (e.ok ? 't-ok' : 't-bad') + '">' + esc(e.term) + '</span>');
      else if (e.t === 'me') L.push('<span class="t-c">&gt; ' + esc(e.text) + '</span>');
      else if (e.t === 'reply') L.push('● <span' + (e.done ? '' : ' data-reply') + '>' + esc(e.text.slice(0, e.shown)) + '</span>');
      else if (e.t === 'end') L.push('<span class="t-dim">✻ ' + esc(e.text) + '</span>');
    });
    let ask = '';
    const mine = D.pendingFor(shown)[0];
    if (mine && st.where[shown] !== 'phone') {
      const r = D.requests[mine];
      if (r.pre) L.push('<span class="t-c">' + esc(r.pre) + '</span>');
      if (r.call) L.push('<span class="t-h">' + esc(r.call) + '</span>');
      ask = '<div class="t-ask" role="group" aria-label="' + esc(r.ask) + '"><p>' + esc(r.ask) + '</p>' + r.choices.map((c, i) => {
        const q = r.kind === 'question', dead = q && i >= r.options.length;
        if (dead) return '<span class="t-choice dead"><i>  </i>' + (i + 1) + '. ' + esc(c) + '</span>';
        return '<button type="button" class="t-choice" data-key="' + mine + '" data-how="' + (q ? 'submit' : HOW[r.kind][i]) + '" data-pick="' + i + '"><i>' + (i ? '  ' : '❯ ') + '</i>' + (i + 1) + '. ' + esc(c) + '</button>';
      }).join('') + '</div>';
    } else if (st.status[shown] === 'running') L.push('<span class="t-go">✳ Brewing…</span>');
    out.innerHTML = '<pre>' + L.join('\n') + '</pre>' + ask;
    if (title) title.textContent = 'ssh · ' + shown;
    if (had) { const b = out.querySelector('button.t-choice'); if (b) b.focus({ preventScroll: true }); }
  }
  if (out) {
    out.addEventListener('click', e => {
      const b = e.target.closest('button.t-choice'); if (!b) return;
      pressT.forEach(clearTimeout); pressT = [];
      D.answer(b.dataset.key, b.dataset.how, 'term', { pick: +b.dataset.pick });
    });
    const hterm = document.getElementById('hterm');
    ['pointerdown', 'pointermove', 'focusin'].forEach(n => hterm.addEventListener(n, () => { if (isHeadless()) D.touch(4000); }));
  }

  D.on(ev => {
    if (ev.type === 'touch') return;
    if (ev.type === 'step') return showStep(ev.step);
    if (ev.type === 'reset') { pressT.forEach(clearTimeout); pressT = []; shown = 'payments-api'; pin = null; showStep(0); }
    // A message from the iPhone: the terminal shows that session until the reply is in, then goes back to what waits.
    if (ev.type === 'send' && D.sessions[ev.project] && D.state.where[ev.project] !== 'phone') pin = ev.project;
    if (ev.type === 'sent' && ev.project === pin) pressT.push(setTimeout(() => { pin = null; render(); }, 2200));
    if (ev.type === 'add' || ev.type === 'takeover') pin = null;
    if (ev.type === 'stream') {
      const el = out && ev.project === shown && out.querySelector('[data-reply]');
      if (el) el.textContent = ev.reply.text.slice(0, ev.reply.shown);
      return;
    }
    if (ev.type === 'auto-host' && isHeadless() && !ev.handled) {
      // The story answers this one in the terminal: the first choice is pressed, as a person would press 1.
      ev.handled = true;
      pressT.push(setTimeout(() => { const b = out.querySelector('button.t-choice[data-key="' + ev.key + '"]'); if (b) b.classList.add('press'); }, 1500));
      pressT.push(setTimeout(() => D.answer(ev.key, ev.how, 'term', {}), 2300));
    }
    render();
  });

  set(root.dataset.device || 'macbook', false, true);
})();
