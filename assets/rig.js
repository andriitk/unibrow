/* The host switcher on the home page, and the terminal that types the real commands (home and CLI pages). */
(() => {
  const root = document.documentElement;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ---------- Terminal: three steps; a command is typed, its output arrives line by line ----------
  const terms = [...document.querySelectorAll('[data-cli-term]')].map(el => {
    const tabs = [...el.querySelectorAll('[role="tab"]')], pres = [...el.querySelectorAll('pre[data-step]')];
    const live = el.querySelector('.term-live'), body = el.querySelector('.term-body');
    let step = 0, timers = [], inView = false, held = false, enabled = !el.closest('.rig-headless'), follow = true, played = false;
    const later = (fn, ms) => timers.push(setTimeout(fn, ms));
    const stop = () => { timers.forEach(clearTimeout); timers = []; };
    const plain = h => { const d = document.createElement('div'); d.innerHTML = h; return d.textContent; };

    function show(i, focus) {
      step = i; stop();
      tabs.forEach((t, k) => { const on = k === i; t.setAttribute('aria-selected', String(on)); t.tabIndex = on ? 0 : -1; if (on && focus) t.focus(); });
      pres.forEach((p, k) => p.classList.toggle('on', k === i));
      body.setAttribute('aria-labelledby', tabs[i].id); body.removeAttribute('aria-label');
      body.scrollTop = 0;
      if (reduce) { el.classList.remove('typing'); live.hidden = true; return; }
      el.classList.add('typing'); live.hidden = false; live.classList.remove('done'); live.innerHTML = '';
      const lines = pres[i].innerHTML.split('\n');
      let n = 0, done = '';
      const put = (extra = '') => { live.innerHTML = done + extra; body.scrollTop = body.scrollHeight; };
      const next = () => {
        if (n >= lines.length) { live.classList.add('done'); played = true; if (follow) later(() => { if (!held) show((step + 1) % pres.length); else later(next, 1200); }, 3200); return; }
        const line = lines[n++];
        if (line.startsWith('<span class="t-p">')) {
          const text = plain(line).slice(2); let c = 0;
          const type = () => {
            put('<span class="t-p">$ </span><span class="t-c">' + text.slice(0, c).replace(/&/g, '&amp;').replace(/</g, '&lt;') + '</span>');
            if (c++ < text.length) later(type, 26 + (c % 5) * 9);
            else { done += line + '\n'; later(next, 420); }
          };
          later(type, n === 1 ? 500 : 700);
        } else {
          done += line + '\n'; put();
          later(next, /Waiting|Looking|Starting|Pairing|Adding/.test(line) ? 900 : line.trim() ? 150 : 60);
        }
      };
      next();
    }
    const sync = () => { if (enabled && inView && !document.hidden) { if (!timers.length && !played) show(step); } else if (!played) { stop(); } };
    tabs.forEach((t, i) => {
      t.addEventListener('click', () => { follow = false; played = false; show(i); });
      t.addEventListener('keydown', e => {
        const to = e.key === 'ArrowRight' ? (i + 1) % tabs.length : e.key === 'ArrowLeft' ? (i + tabs.length - 1) % tabs.length : e.key === 'Home' ? 0 : e.key === 'End' ? tabs.length - 1 : -1;
        if (to < 0) return;
        e.preventDefault(); follow = false; played = false; show(to, true);
      });
    });
    el.addEventListener('pointerenter', () => { held = true; });
    el.addEventListener('pointerleave', () => { held = false; });
    el.addEventListener('focusin', () => { held = true; });
    el.addEventListener('focusout', () => { held = false; });
    new IntersectionObserver(([e]) => { inView = e.isIntersecting; sync(); }, { threshold: .25 }).observe(el);
    document.addEventListener('visibilitychange', sync);
    // First state: the first step, whole (it is typed once the terminal is seen).
    tabs.forEach((t, k) => { t.tabIndex = k ? -1 : 0; }); pres[0].classList.add('on');
    if (reduce) show(0);
    return { el, enable(v) { enabled = v; if (v) { follow = true; played = false; stop(); step = 0; sync(); } else { stop(); played = false; } } };
  });

  // ---------- Host switcher ----------
  const tabs = [...document.querySelectorAll('.devs [role="tab"]')];
  if (!tabs.length) return;
  const rig = document.getElementById('rig'), screen = rig.querySelector('.rig-screen'), headless = rig.querySelector('.rig-headless');
  const live = document.getElementById('dev-live'), ctl = document.querySelector('.rig-foot .stage-ctl'), more = document.querySelector('.rig-foot .term-more');
  const rigTerm = terms.find(t => headless.contains(t.el));
  const hostName = rig.querySelector('[data-term-host]');
  const isHeadless = d => d === 'mini' || d === 'cli';

  function set(device, { focus, quiet } = {}) {
    const tab = tabs.find(t => t.dataset.device === device) || tabs[0]; device = tab.dataset.device;
    root.dataset.device = device; root.dataset.cutout = device === 'island' ? 'island' : 'notch';
    try { localStorage.setItem('unibrow.device', device); localStorage.setItem('unibrow.cutout', root.dataset.cutout); } catch {}
    tabs.forEach(t => { const on = t === tab; t.setAttribute('aria-selected', String(on)); t.tabIndex = on ? 0 : -1; });
    if (focus) tab.focus();
    rig.setAttribute('aria-labelledby', tab.id);
    const h = isHeadless(device);
    screen.inert = h; headless.inert = !h; ctl.inert = h; more.inert = !h;
    if (hostName) hostName.parentElement.firstChild.textContent = device === 'mini' ? 'ssh · ' : '';
    if (hostName) hostName.textContent = device === 'mini' ? 'Mac mini' : 'Terminal';
    if (rigTerm) rigTerm.enable(h);
    document.dispatchEvent(new CustomEvent('unibrow:device', { detail: device }));
    if (!quiet && live) { const t = document.querySelector(`[data-device-text="${device}"]`); live.textContent = t ? t.textContent.trim().replace(/\s+/g, ' ') : ''; }
  }
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => set(t.dataset.device));
    t.addEventListener('keydown', e => {
      const to = e.key === 'ArrowRight' || e.key === 'ArrowDown' ? (i + 1) % tabs.length : e.key === 'ArrowLeft' || e.key === 'ArrowUp' ? (i + tabs.length - 1) % tabs.length : e.key === 'Home' ? 0 : e.key === 'End' ? tabs.length - 1 : -1;
      if (to < 0) return;
      e.preventDefault(); set(tabs[to].dataset.device, { focus: true });
    });
  });
  set(root.dataset.device || 'macbook', { quiet: true });
})();
