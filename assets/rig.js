/* The linked demo on the home page: the four host tabs, the story's six steps, and the terminal of a host
   without a display. A tab chooses a host of the scenario (demo.js), exactly as the iPhone's host picker does;
   the terminal is one more view of that host, next to the notch and the iPhone. */
(() => {
  const D = window.UnibrowDemo, root = document.documentElement;
  const tabs = [...document.querySelectorAll('.devs [role="tab"]')];
  if (!D || !tabs.length) return;
  const rig = document.getElementById('rig'), screen = rig.querySelector('.rig-screen'), headlessEl = rig.querySelector('.rig-headless');
  const live = document.getElementById('dev-live'), out = document.getElementById('hterm-live'), title = document.getElementById('hterm-title');
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const isHeadless = () => root.dataset.device === 'headless';
  const tabsEl = document.getElementById('hterm-tabs');

  let shown = D.focus, pin = null;

  // ---------- Host tabs ----------
  const hostFor = device => D.hosts.find(h => h.device === device);
  function set(device, focus, quiet) {
    const tab = tabs.find(t => t.dataset.device === device) || tabs[0];
    device = tab.dataset.device;
    if (D.host.device !== device) return D.setHost(hostFor(device).id, focus ? 'rig-keys' : 'rig');
    show(tab, focus, quiet);
  }
  function show(tab, focus, quiet) {
    const device = tab.dataset.device;
    root.dataset.device = device; root.dataset.cutout = device === 'island' ? 'island' : 'notch';
    try { localStorage.setItem('unibrow.device', device); localStorage.setItem('unibrow.cutout', root.dataset.cutout); } catch (e) {}
    tabs.forEach(t => { const on = t === tab; t.setAttribute('aria-selected', String(on)); t.tabIndex = on ? 0 : -1; });
    if (focus) tab.focus();
    rig.setAttribute('aria-labelledby', tab.id);
    const h = device === 'headless';
    screen.inert = h; headlessEl.inert = !h;
    shown = D.focus; pin = null; render(); showStep(D.step);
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
  let pressT = [];
  const HOW = { command: ['allow', 'always', 'deny'], edit: ['allow', 'always', 'deny'], fetch: ['allow', 'always', 'deny'], plan: ['allow', 'deny'] };
  function render() {
    if (!out) return;
    const st = D.state, key = D.pendingHere()[0], mineHere = D.host.sessions;
    if (pin) shown = pin;
    else if (key) shown = D.requests[key].project;
    else if (mineHere[D.focus] && st.where[D.focus] !== 'phone') shown = D.focus;
    if (!mineHere[shown]) shown = Object.keys(mineHere)[0];
    const se = D.sessions[shown], had = out.contains(document.activeElement);
    const L = [];
    L.push('<span class="t-p">$ </span><span class="t-c">cd ' + esc(se.path) + ' &amp;&amp; claude</span>');
    L.push('<span class="t-c">&gt; ' + esc(se.prompt) + '</span>');
    se.steps.forEach(x => L.push('<span class="t-dim">' + esc(D.stepInfo(x).term) + '</span>'));
    (st.log[shown] || []).slice(-4).forEach(e => {
      if (e.t === 'res') { const r = e.key && D.requests[e.key]; if (r && r.call) L.push('<span class="t-dim">' + esc(r.call) + '</span>'); L.push('<span class="' + (e.ok ? 't-ok' : 't-bad') + '">' + esc(e.term) + '</span>'); }
      else if (e.t === 'me') L.push('<span class="t-c">&gt; ' + esc(e.text) + '</span>');
      else if (e.t === 'reply') L.push('● <span' + (e.done ? '' : ' data-reply') + '>' + esc(e.text.slice(0, e.shown)) + '</span>');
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
    }
    // The status line is the one every device's terminal has (notch.js keeps it): here it is shown, not made again.
    out.innerHTML = '<pre>' + L.join('\n') + '</pre>' + (ask || '<div class="ts" data-ts hidden></div>');
    Promise.resolve().then(status);
    if (title) title.textContent = 'ssh';
    // One tab per session of this host, each with its state: what the iPhone lists, the terminal has.
    if (tabsEl) {
      const had2 = tabsEl.contains(document.activeElement);
      tabsEl.innerHTML = Object.keys(mineHere).map(id => {
        const n = D.noticesHere().find(x => x.session === id);
        const k = st.where[id] === 'phone' ? 'away' : D.pendingFor(id).length ? 'needs' : n ? (n.kind === 'failed' ? 'bad' : n.kind === 'update' ? 'bg' : 'done') : st.status[id] === 'running' ? 'run' : 'idle';
        return '<button type="button" class="ht-tab" data-s="' + id + '" data-k="' + k + '" aria-pressed="' + (id === shown) + '"><i aria-hidden="true"></i>' + esc(id) + '<span class="sr">, ' + SAYS[k] + '</span></button>';
      }).join('');
      if (had2) { const b = tabsEl.querySelector('[aria-pressed="true"]'); if (b) b.focus({ preventScroll: true }); }
    }
    if (had) { const b = out.querySelector('button.t-choice'); if (b) b.focus({ preventScroll: true }); }
  }
  const SAYS = { needs: 'waiting for your answer', bad: 'stopped on an error', done: 'finished', bg: 'replied, background work goes on', run: 'working', away: 'continues on the iPhone', idle: 'stopped' };
  function status() {
    const to = out.querySelector('[data-ts]'), from = document.querySelector('.win[data-term="' + shown + '"] .ts');
    if (!to) return;
    if (!from || from.hidden) { to.hidden = true; return; }
    if (to.hidden || !to.firstChild || to.classList.contains('end') !== from.classList.contains('end')) { to.innerHTML = from.innerHTML; to.className = from.className; to.hidden = false; return; }
    ['.tw', '.tm'].forEach(q => { const a = to.querySelector(q), b = from.querySelector(q); if (a && b && a.textContent !== b.textContent) a.textContent = b.textContent; });
  }
  document.addEventListener('unibrow:termbeat', () => { if (out && isHeadless()) status(); });
  if (tabsEl) tabsEl.addEventListener('click', e => {
    const b = e.target.closest('.ht-tab'); if (!b) return;
    pin = b.dataset.s; D.touch(4000); render();
  });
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
    if (ev.type === 'host') { pressT.forEach(clearTimeout); pressT = []; return show(tabs.find(t => t.dataset.device === D.host.device), ev.source === 'rig-keys', false); }
    if (ev.host && ev.host !== D.host.id) return;
    if (ev.type === 'step') return showStep(ev.step);
    if (ev.type === 'reset') { pressT.forEach(clearTimeout); pressT = []; shown = D.focus; pin = null; showStep(D.step); }
    // A message from the iPhone: the terminal shows that session until the reply is in, then goes back to what waits.
    if (ev.type === 'send' && D.host.sessions[ev.project] && D.state.where[ev.project] !== 'phone') pin = ev.project;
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
      pressT.push(setTimeout(() => D.answer(ev.key, ev.how, 'term', { pick: ev.pick || 0 }), 2300));
    }
    render();
  });

  // The "Click anything" tag leaves after the first real press inside the demo (the stage, the iPhone, the steps, the
  // controls), and does not come back.
  { const sec = document.getElementById('demo');
    const used = e => {
      if (!e.isTrusted || !e.target.closest('.duo, .story, .stage-ctl')) return;
      if (e.type === 'keydown' && e.key !== 'Enter' && e.key !== ' ') return;
      document.documentElement.classList.add('demo-used');
      ['pointerdown', 'keydown'].forEach(n => sec.removeEventListener(n, used, true));
    };
    if (sec) ['pointerdown', 'keydown'].forEach(n => sec.addEventListener(n, used, true)); }

  { const dev = tabs.some(t => t.dataset.device === root.dataset.device) ? root.dataset.device : 'macbook';
    if (D.host.device !== dev) D.setHost(hostFor(dev).id, 'rig'); else show(tabs.find(t => t.dataset.device === dev), false, true); }
})();
