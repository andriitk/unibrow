/* The host side of the linked demo on the home page: the lid, the notch with its cards, the terminal windows and the
   menu bar menu. It shows the host that the scenario (demo.js) has chosen: that host's sessions in the windows, its
   requests in the notch. It keeps no list of its own. */
(() => {
  const stageEl = document.getElementById('stage');
  if (!stageEl) return;
  // The demo's host is paired with an iPhone (its menu has the Remote section), so it shows the launch version, from the config.
  const APP_VERSION = ((window.UNIBROW || {}).versions || {}).launch || window.UNIBROW_APP_VERSION;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // The lid opens once, when the MacBook comes into view.
  const mac = document.getElementById('mac');
  const lidIo = new IntersectionObserver(es => es.forEach(e => {
    if (e.isIntersecting) { mac.classList.add('in'); lidIo.disconnect(); }
  }), { threshold: .15 });
  lidIo.observe(mac);

  // Demo video: play only while visible, never under reduced motion
  const video = document.getElementById('video');
  if (video && !reduce) {
    new IntersectionObserver(([e]) => {
      if (e.isIntersecting) video.play().catch(() => {}); else video.pause();
    }, { threshold: .5 }).observe(video);
  }

  // ---------- Notch demo ----------
  // A scripted queue of real request types. It plays by itself while idle,
  // pauses on hover, keyboard focus or touch, and every button works.
  // To adjust: edit `scenes` (what arrives, in order) and each item's `auto`
  // (what autoplay clicks, in ms after the card becomes first in line).
  const $ = s => document.querySelector(s);
  const stage = $('#stage'), island = $('#island'), wings = $('#wings'), panel = $('#panel');
  const countEl = $('#count'), reqsEl = $('#reqs'), alertsEl = $('#alerts'), finEl = $('#fin'), peekEl = $('#peek'), wingArt = $('.wing-l');
  const live = $('#demo-live'), statusEl = $('#demo-status'), pauseBtn = $('#demo-pause'), replayBtn = $('#demo-replay');

  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const ic = (id, cls = '') => `<svg class="icon ${cls}" aria-hidden="true"><use href="#${id}"/></svg>`;
  const glyph = (cls = '') => `<svg class="glyph ${cls}" aria-hidden="true"><use href="#g-ub"/></svg>`;
  const checkMark = '<svg viewBox="0 0 10 10" aria-hidden="true"><path d="M2 5.2 4.2 7.4 8 2.8" fill="none" stroke="#000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  const dots = '<svg viewBox="0 0 10 10" aria-hidden="true"><circle cx="1.6" cy="5" r="1.25"/><circle cx="5" cy="5" r="1.25"/><circle cx="8.4" cy="5" r="1.25"/></svg>';
  // Invisible and bidi characters are shown escaped, as the app does: \u{200B}.
  const vis = s => esc(s).replace(/[\u200B-\u200F\u202A-\u202E\u2060-\u2064\uFEFF]/g,
    c => `<span class="esc">\\u{${c.codePointAt(0).toString(16).toUpperCase()}}</span>`);
  const chip = (text, icon, warn) => `<span class="chip${warn ? ' warn' : ''}">${icon ? ic(icon) : ''}${esc(text)}</span>`;
  const appBtn = app => `<button type="button" class="app" data-act="jump" data-app="${esc(app)}" aria-label="Show ${esc(app)}">${esc(app)} ${ic('i-arrow')}</button>`;
  // The drawing on the wing, in the peek and on every row: needs you, a question, done, an error, an update.
  const ART = { ask: [20, 23], question: [28, 21], done: [20, 20], error: [20, 20], update: [28, 23] };
  const mark = (slot, cls = '') => `<svg class="mascot ${cls}" width="${ART[slot][0]}" height="${ART[slot][1]}" aria-hidden="true"><use href="#m-${slot}"/></svg>`;
  const head = (it, slot = 'ask') => `<div class="req-h">${mark(slot)}<b>${esc(it.title)}</b><span class="sp"></span>${appBtn(it.app)}<span class="age" data-age></span></div>
    <div class="req-c"><span class="tool">${ic(it.icon)}</span>${it.branch ? chip(it.branch, 'i-branch') : ''}${it.agent ? chip(it.agent, 'i-users') : ''}${chip(it.session, 'i-terminal')}</div>`;
  const json = obj => esc(JSON.stringify(obj, null, 2)).replace(/^( *)(&quot;[^&]+&quot;):/gm, '$1<span class="k">$2</span>:');
  const diff = (rm, add) => rm.map(l => `<span class="rm">− ${esc(l)}</span>`).join('') + add.map(l => `<span class="add">+ ${esc(l)}</span>`).join('');

  // ----- Card templates (mirror RequestCard, QuestionCard, ElicitationCard, AlertSection, FinishedSection)
  const tpl = {
    perm: it => `<div class="req">${head(it)}
      <div class="req-body clamp">${it.headline}</div>
      ${it.caption ? `<div class="req-sub">${esc(it.caption)}</div>` : ''}
      ${it.notes ? `<div class="notes">${it.notes.map(n => chip(...n)).join('')}</div>` : ''}
      ${it.detail ? `<div class="detail" id="d-${it.id}" hidden tabindex="0" aria-label="Full ${it.noun}">${it.detail}</div>` : ''}
      <div class="acts">
        ${it.detail ? `<button type="button" class="a ${it.show ? 'a-q' : 'a-quiet'}" data-act="more" aria-expanded="false" aria-controls="d-${it.id}"><span>${it.show || 'Details'}</span>${ic('i-chevron')}</button>` : ''}
        <span class="sp"></span>
        <button type="button" class="a a-deny" data-act="deny">${it.plan ? 'Keep Planning' : 'Deny'}</button>
        ${it.always ? '<button type="button" class="a a-q" data-act="always">Always</button>' : ''}
        <button type="button" class="a a-ok" data-act="allow">${it.plan ? 'Approve' : 'Allow'}</button>
      </div></div>`,

    question: it => `<div class="req">${head({ ...it, icon: 'i-question', title: 'Claude Code asks' }, 'question')}
      <div>${chip(it.header)}</div>
      <div class="q" id="q-${it.id}">${esc(it.question)}</div>
      <div class="opts" role="group" aria-labelledby="q-${it.id}">
        ${it.options.map((o, i) => `<button type="button" class="opt" aria-pressed="false" data-act="opt" data-i="${i}"><i></i><span>${esc(o[0])}<small>${esc(o[1])}</small></span></button>`).join('')}
        <button type="button" class="opt" data-act="other"><i></i><span>Other…<small>Type your own answer</small></span></button>
        <div class="other" hidden><i></i><input type="text" aria-label="Your answer" placeholder="Your answer" autocomplete="off"><button type="button" class="x" data-act="other-x" aria-label="Cancel your own answer">${ic('i-x')}</button></div>
      </div>
      <div class="hr"></div>
      <div class="acts"><button type="button" class="a a-quiet" data-act="term">${ic('i-arrow')}Answer in ${esc(it.app)}</button><span class="sp"></span>
        <button type="button" class="a a-ok" data-act="submit" aria-disabled="true">Submit</button></div></div>`,

    form: it => `<div class="req">${head({ ...it, icon: 'i-form', title: it.server })}
      <div class="q">${esc(it.message)}</div>
      <div class="fld"><label class="fl" for="f-${it.id}-t">Title <span class="star" aria-hidden="true">*</span></label>
        <input class="field-in" id="f-${it.id}-t" type="text" placeholder="Required" aria-required="true" aria-describedby="f-${it.id}-e" autocomplete="off">
        <div class="ferr" id="f-${it.id}-e"></div></div>
      <div class="fld"><div class="fl" id="f-${it.id}-p">Priority <span class="star" aria-hidden="true">*</span></div>
        <div class="opts" role="group" aria-labelledby="f-${it.id}-p">
          ${['Low', 'Medium', 'High'].map(v => `<button type="button" class="opt" data-act="pick" aria-pressed="${v === 'Medium'}"><i></i><span>${v}</span></button>`).join('')}
        </div></div>
      <div class="fld"><div class="fl" id="f-${it.id}-n">Notify the on-call team</div>
        <div class="swrow"><button type="button" class="sw" role="switch" aria-checked="false" aria-labelledby="f-${it.id}-n" data-act="switch"></button><span aria-hidden="true">Yes</span></div>
        <div class="fdesc">Posts in the team channel</div></div>
      <div class="hr"></div>
      <div class="acts"><button type="button" class="a a-quiet" data-act="term">${ic('i-arrow')}Answer in ${esc(it.app)}</button><span class="sp"></span>
        <button type="button" class="a a-quiet" data-act="cancel">Cancel</button>
        <button type="button" class="a a-deny" data-act="decline">Decline</button>
        <button type="button" class="a a-ok" data-act="submit">Submit</button></div></div>`,

    alert: it => `<div class="alert${it.fail ? ' fail' : ''}">${mark(it.fail ? 'error' : 'ask', 'row')}
      <div class="al-main"><div class="req-h"><b>${esc(it.project)}</b>${chip(it.branch, 'i-branch')}${chip(it.session, 'i-terminal')}<span class="sp"></span>${appBtn(it.app)}<span class="age" data-age></span></div>
        <div class="al-hl">${esc(it.headline)}</div>
        <div class="req-sub">${esc(it.subtitle)}</div>
        ${it.details ? `<button type="button" class="a a-quiet" data-act="more" aria-expanded="false" aria-controls="d-${it.id}"><span>Details</span>${ic('i-chevron')}</button>
        <div class="detail" id="d-${it.id}" hidden tabindex="0" aria-label="Error details">${esc(it.details)}</div>` : ''}
      </div><button type="button" class="x" data-act="dismiss" aria-label="Dismiss">${ic('i-x')}</button></div>`,
  };

  // ----- The script
  const D = window.UnibrowDemo;
  const q = (sel, s) => s.querySelector(sel);
  const press = el => { if (!el) return; el.classList.add('press'); autoT.push(setTimeout(() => { el.classList.remove('press'); el.click(); }, 200)); };
  const more = s => press(q('[data-act=more][aria-expanded=false]', s));
  const act = name => s => press(q(`[data-act=${name}]`, s));

  // A request of the scenario as the notch card shows it (the app's ToolSummary: title, headline, caption, detail).
  const ICON = { Bash: 'i-terminal', Edit: 'i-pencil', Write: 'i-docplus', WebFetch: 'i-globe', Plan: 'i-plan' };
  const count = text => text.split('\n').length;
  function itemOf(key) {
    const r = D.requests[key], se = D.sessions[r.project], t = terms[r.project];
    const it = { id: key, project: r.project, branch: se.branch, session: se.sid, app: t ? t.app : se.app, age: r.age || 0, agent: r.agent };
    if (r.kind === 'question') return Object.assign(it, { kind: 'question', header: r.header, question: r.q, options: r.options });
    Object.assign(it, { kind: 'perm', icon: ICON[r.tool], title: r.tool, always: r.kind !== 'plan', caption: r.caption });
    if (r.kind === 'command') {
      const notes = [].concat(r.outside ? [['Runs outside the sandbox', 'i-shield-alert', true]] : [], r.hiddenChars ? [['non-ASCII characters', 'i-type', true], ['hidden characters shown escaped', 'i-alert', true]] : []);
      return Object.assign(it, { headline: vis(r.body.split('\n')[0]), noun: 'command', code: true, detail: vis(r.body), notes: notes.length ? notes : null,
        show: count(r.body) > 1 ? `Show full command (${count(r.body)} lines)` : 'Show full command' });
    }
    if (r.kind === 'plan') return Object.assign(it, { plan: true, headline: esc(r.body.split('\n')[0].replace('# ', '')), noun: 'plan', show: `Show full plan (${count(r.body)} lines)`, detail: esc(r.body) });
    if (r.kind === 'fetch') return Object.assign(it, { title: 'Fetch', headline: esc(r.body), caption: r.prompt, noun: 'input' });
    if (r.tool === 'Write') return Object.assign(it, { headline: esc(r.body), noun: 'content', code: true, show: `Show full content (${count(r.content)} lines)`, detail: esc(r.content) });
    return Object.assign(it, { headline: esc(r.body), noun: 'change', detail: diff([r.rm], [r.add]) });
  }
  // A failed turn, as AlertSection shows it.
  const alertOf = n => { const se = D.sessions[n.session], t = terms[n.session]; return { kind: 'alert', id: n.id, notice: n.id, fail: true, project: n.session, branch: se.branch, session: se.sid, app: t ? t.app : se.app, age: 0, headline: n.headline, subtitle: n.text, details: n.details }; };
  // What a request's session shows in its terminal window (`ask`: the call, the question, the choices), and the
  // line that follows a yes. `pre` is the prompt typed before it, if that session had stopped.
  // The mark of a project on GitHub: GitHub's own, as in the app, or the site's neutral repository glyph (set on <html>).
  const repoMark = () => document.documentElement.dataset.repoMark === 'neutral' ? 'neutral' : 'github';
  const termOf = key => { const r = D.requests[key]; return r && { pre: r.pre, ask: [r.call, r.ask, r.choices], yes: [['', r.yes]] }; };

  // ---------- Terminals ----------
  // One window per project. `work`: the spinner turns, the word changes, seconds count, a tool call is added now
  // and then. `wait`: the question, no spinner. `stop` and `done`: the last line stays. One 1-second timer drives
  // all three, and only while the stage is on screen, the tab is visible and nothing is paused.
  const WORDS = ['Thinking', 'Brewing', 'Simmering', 'Percolating', 'Bubbling', 'Syncing', 'Crunching', 'Noodling'];
  const DONE_WORDS = ['Brewed', 'Simmered', 'Crunched', 'Percolated'];
  const MAX_LINES = 9;
  const mbApp = $('#mb-app');
  const terms = {};
  let termOrder = [], beat = 0, liveT = 0, frontT = 0, tuckT = 0, termT = [];
  // The windows show the sessions of the host that is chosen: the first session in front.
  const wins = ['w3', 'w2', 'w1'].map(c => document.querySelector('.win.' + c));
  function bindTerms() {
    Object.keys(terms).forEach(k => delete terms[k]); termOrder = [];
    const ids = Object.keys(D.host.sessions);
    wins.forEach((el, i) => {
      const se = D.host.sessions[ids[2 - i]];
      el.hidden = !se;
      if (!se) { delete el.dataset.term; return; }
      el.dataset.term = se.id; el.dataset.app = se.app;
      el.setAttribute('aria-label', `${se.id}, the Claude Code session in ${se.app}: bring its window to the front`);
      el.querySelector('.t').textContent = `${se.id} — claude`; el.querySelector('.wa').textContent = se.app;
      el.classList.remove('away', 'front');
      terms[se.id] = { el, i, project: se.id, app: se.app, prompt: '> ' + se.prompt, feed: se.feed, log: el.querySelector('.tl'), stat: el.querySelector('.ts'),
        word: el.querySelector('.tw'), time: el.querySelector('.tm'), state: 'work', secs: 0, wi: i * 3, fi: 0 };
      termOrder.push(se.id);
    });
    raise(terms[ids[0]]);
  }

  function tLine(t, cls, text, q) {
    const ln = document.createElement('span');
    ln.className = (cls ? cls + ' ' : '') + (reduce ? '' : 'new');
    if (q) ln.dataset.q = '';
    ln.textContent = text;
    t.log.appendChild(ln);
    while (t.log.childElementCount > MAX_LINES) t.log.firstElementChild.remove();
  }
  const tTime = t => { t.time.textContent = `(${t.secs}s · esc to interrupt)`; };
  function tWork(t, lines = []) {
    lines.forEach(([c, x]) => tLine(t, c, x));
    t.state = 'work';
    t.word.textContent = WORDS[t.wi % WORDS.length] + '…';
    tTime(t);
    t.stat.classList.remove('end'); t.stat.hidden = false;
  }
  // The call, the question and the numbered choices, as Claude Code prints them. The first choice is marked.
  function tAsk(t, key) {
    const d = termOf(key);
    if (!d || !t) return;
    if (d.pre && t.state !== 'work') tLine(t, 'me', d.pre);
    const [call, question, opts] = d.ask;
    if (call) tLine(t, 'hl', call);
    tLine(t, 'wait', '  ' + question, true);
    (opts || []).forEach((o, i) => tLine(t, i ? '' : 'pick', `  ${i ? ' ' : '❯'} ${i + 1}. ${o}`, true));
    t.state = 'wait'; t.asked = key; t.stat.hidden = true;
  }
  // The answer came (from the notch, or in the terminal): the question goes, one line says what happened.
  function tAnswer(t, lines, next = 'work') {
    t.log.querySelectorAll('[data-q]').forEach(x => x.remove());
    t.asked = null;
    if (next === 'work') { t.secs = 0; return tWork(t, lines); }
    lines.forEach(([c, x]) => tLine(t, c, x));
    t.state = next; t.stat.hidden = true;
  }
  function tDone(t, lines) {
    t.log.querySelectorAll('[data-q]').forEach(x => x.remove());
    lines.forEach(([c, x]) => tLine(t, c, x));
    t.state = 'done';
    // The same line the iPhone's chat ends with.
    const end = (D.state.log[t.project] || []).filter(e => e.t === 'end').pop();
    t.word.textContent = end ? end.text : `${DONE_WORDS[t.wi % DONE_WORDS.length]} for ${Math.max(t.secs, 9)}s`;
    t.time.textContent = '';
    t.stat.classList.add('end'); t.stat.hidden = false;
  }
  function resetTerms() {
    termT.forEach(clearTimeout); termT = [];
    Object.values(terms).forEach(t => {
      t.log.textContent = ''; t.secs = 0; t.fi = 1; t.wi = t.i * 3; t.asked = null;
      tWork(t, [['me', t.prompt], ['hl', t.feed[0]]]);
    });
  }
  function termBeat() {
    beat++;
    Object.values(terms).forEach(t => {
      if (t.state !== 'work') return;
      t.secs++;
      if ((beat + t.i * 2) % 5 === 0) { t.wi++; t.word.textContent = WORDS[t.wi % WORDS.length] + '…'; }
      if ((beat + t.i) % 4 === 0) { tLine(t, 'hl', t.feed[t.fi % t.feed.length]); t.fi++; }
      tTime(t);
    });
    document.dispatchEvent(new CustomEvent('unibrow:termbeat'));
  }
  function syncLive() {
    const run = !reduce && inView && !document.hidden && !userPaused;
    stage.classList.toggle('live', run); document.getElementById('headless').classList.toggle('live', run);
    if (run && !liveT) liveT = setInterval(termBeat, 1000);
    else if (!run && liveT) { clearInterval(liveT); liveT = 0; }
  }

  // The window comes to the front (and stays there); the menu bar names its app.
  function raise(t) {
    termOrder = termOrder.filter(p => p !== t.project).concat(t.project);
    termOrder.forEach((p, z) => { terms[p].el.style.zIndex = p === t.project ? 4 : z + 1; terms[p].el.classList.toggle('top', p === t.project); });
    mbApp.textContent = t.app;
  }
  // …and is pointed out: a warm ring, a short settle, the other windows dimmed. Then it falls back to normal.
  function spotlight(project) {
    const t = terms[project];
    if (!t) return;
    raise(t);
    Object.values(terms).forEach(x => x.el.classList.remove('front'));
    void t.el.offsetWidth;
    t.el.classList.add('front'); stage.classList.add('focusing');
    clearTimeout(frontT);
    frontT = setTimeout(() => { t.el.classList.remove('front'); stage.classList.remove('focusing'); }, 2300);
  }
  // The notch sits over the windows, so it steps aside while a terminal is shown, then comes back with its cards.
  function showTerminal(project, from) {
    const refocus = from && document.activeElement === from;
    spotlight(project);
    clearTimeout(tuckT);
    if (!island.classList.contains('open')) return;
    setOpen(false);
    tuckT = setTimeout(() => {
      if (!queue.length && !(notice && menu.showFinished)) return;
      setOpen(true);
      if (refocus && from.isConnected) from.focus();
      else if (refocus) wings.focus();
    }, 2100);
  }
  const TERM_SAYS = { work: 'Claude Code is working', wait: 'Claude Code is waiting for your answer, the same one as in the notch', stop: 'The turn has stopped', done: 'Claude Code has finished' };
  document.querySelectorAll('.win[data-term]').forEach(el => el.addEventListener('click', () => {
    const t = terms[el.dataset.term];
    spotlight(t.project);
    narrate(`${t.project} in ${t.app}: ${TERM_SAYS[t.state]}.`);
  }));

  // ----- State
  // `notice`: null, 'update' or 'finished' (one session's notice; the finish replaces the update in place).
  let queue = [], notice = null, started = false;
  // What the menu bar menu shows and changes (StatusMenu.MenuState).
  const menu = { open: false, paused: false, playSound: true, sound: 'Tink', showFinished: true, windowFocus: true, launchAtLogin: true, checking: false };
  let flowT = [], autoT = [];
  let hovered = false, focused = false, userPaused = false, engagedUntil = 0, inView = false;
  const later = (fn, ms) => flowT.push(setTimeout(fn, reduce ? Math.min(ms, 600) : ms));
  const clearAuto = () => { autoT.forEach(clearTimeout); autoT = []; };
  const paused = () => userPaused || hovered || focused || menu.open || menu.paused || Date.now() < engagedUntil;
  const headless = () => D.host.device === 'headless';
  let remote = false;
  const canAuto = () => !reduce && inView && !document.hidden && !paused();
  const say = t => { live.textContent = ''; setTimeout(() => { live.textContent = t; }, 30); };

  function typeInto(input, text) {
    if (!input || input.value) return;
    [...text].forEach((ch, i) => autoT.push(setTimeout(() => {
      input.value += ch; input.dispatchEvent(new Event('input', { bubbles: true }));
    }, i * 30)));
  }

  function setOpen(v) {
    // With nothing to show there is only the notch: nothing to open.
    if (island.dataset.state === 'idle') v = false;
    if (v) island.classList.remove('peeking');
    island.classList.toggle('open', v);
    wings.setAttribute('aria-expanded', String(v));
    panel.inert = !v;
    checkOverflow();
  }
  function checkOverflow() { requestAnimationFrame(() => panel.classList.toggle('over', panel.scrollHeight - panel.scrollTop > panel.clientHeight + 4)); }

  function update() {
    const n = queue.length;
    const failed = queue.some(sl => sl._it && sl._it.fail && !sl.dataset.gone);
    // Show Finished Sessions off: no update or finished rows (alerts show either way).
    const shown = menu.showFinished ? notice : null;
    finEl.hidden = !menu.showFinished;
    // NotchHost.indicator: a failure first, then what needs you, then done, then an update.
    const state = failed ? 'fail' : n ? 'ask' : shown === 'finished' ? 'done' : shown === 'update' ? 'update' : 'idle';
    const prev = Number(countEl.dataset.n || 0);
    if (state === 'ask' && n > prev) { countEl.classList.remove('bump'); void countEl.offsetWidth; countEl.classList.add('bump'); }
    countEl.dataset.n = n;
    countEl.innerHTML = state === 'fail' ? '!' : state === 'done' ? checkMark : state === 'update' ? dots : String(n);
    island.dataset.state = state;
    wingArt.firstElementChild.outerHTML = mark(state === 'fail' ? 'error' : state === 'idle' ? 'ask' : state === 'ask' ? 'ask' : state);
    if (state === 'idle') { island.classList.remove('peeking'); setOpen(false); }
    wings.setAttribute('aria-disabled', String(state === 'idle'));
    wings.setAttribute('aria-label', {
      fail: 'Claude Code, a session failed', ask: `Claude Code, ${n} waiting`, done: 'Claude Code, a session finished',
      update: 'Claude Code replied, background work goes on', idle: 'Claude Code, nothing waiting' }[state]);
    reqsEl.querySelectorAll('.group').forEach(g => {
      const c = g.querySelectorAll('.slot').length;
      g.querySelector('.n').textContent = c > 1 ? `(${c})` : '';
    });
    checkOverflow();
    renderMenu();
  }

  function mount(el, host) {
    if (!reduce) el.classList.add('enter');
    host.appendChild(el);
    if (!reduce) requestAnimationFrame(() => requestAnimationFrame(() => el.classList.remove('enter')));
  }

  // PeekRow: the drawing, "project · what", one line of it. Then the list opens, as it does on hover.
  function showPeek(p) {
    if (island.classList.contains('open')) return;
    peekEl.innerHTML = `<div><div class="pk-t">${esc(p.title)}</div><div class="pk-b${p.code ? ' pk-mono' : ''}">${p.html ? p.body : esc(p.body)}</div></div>`;
    island.classList.add('peeking');
    later(() => setOpen(true), 1700);
  }

  function arrive(key, quiet, it) {
    it = it || itemOf(key);
    const slot = document.createElement('div');
    slot.className = 'slot';
    slot.innerHTML = `<div class="inner">${tpl[it.kind](it)}</div>`;
    slot._it = it;
    slot.dataset.t0 = Date.now() - it.age * 1000;
    if (it.kind === 'alert') mount(slot, alertsEl);
    else {
      let g = [...reqsEl.children].find(x => x.dataset.project === it.project);
      if (!g) {
        g = document.createElement('div');
        g.className = 'group'; g.dataset.project = it.project;
        g.innerHTML = `<div class="proj" data-mark="${D.onGitHub(it.project) ? 'repo' : 'folder'}"><svg class="icon${D.onGitHub(it.project) ? ' mark-' + repoMark() : ''}" aria-hidden="true"><use href="#${D.onGitHub(it.project) ? (repoMark() === 'github' ? 'i-github' : 'i-repo') : 'i-folder'}"/></svg>${esc(it.project)} <span class="n"></span></div>`;
        reqsEl.appendChild(g);
      }
      mount(slot, g);
    }
    queue.push(slot);
    if (it.kind === 'alert') { if (!quiet && terms[it.project]) tAnswer(terms[it.project], [['bad', '  ⎿ API Error: rate limit reached']], 'stop'); }
    else tAsk(terms[it.project], key);
    slot.dataset.key = key;
    if (it.notice) slot.dataset.notice = it.notice;
    tick();
    update();
    if (quiet) return;
    showPeek(it.kind === 'alert' ? { slot: it.fail ? 'error' : 'ask', title: it.project, body: it.headline }
      : it.kind === 'form' ? { slot: 'ask', title: `${it.project} · ${it.server}`, body: it.message }
      : it.kind === 'question' ? { slot: 'question', title: `${it.project} · Claude Code asks`, body: it.question }
      : { slot: 'ask', title: `${it.project} · ${it.title}`, body: it.headline, code: true, html: true });
    if (paused()) say(`New in the notch: ${it.kind === 'alert' ? it.headline : (it.title || it.server || 'Claude Code asks')} in ${it.project}`);
    if (queue.length === 1) scheduleAuto();
  }

  // Finished sessions of this host, as FinishedSection shows them. `fresh` is the one that has just finished.
  function showFinished(fresh) {
    const all = D.noticesHere(), list = all.filter(n => n.kind === 'finished'), ups = all.filter(n => n.kind === 'update');
    notice = list.length ? 'finished' : ups.length ? 'update' : null;
    const clearBtn = '<span class="sp"></span><button type="button" class="a a-quiet" data-act="clear">Clear</button>';
    // "Updates · still working": Claude Code replied, background agents or tasks go on. Blue, nothing to do.
    const upRows = !ups.length ? '' : `<div class="fin-h upd"><span>Updates</span><small>still working</small>${clearBtn}</div>`
      + ups.map(n => { const se = D.sessions[n.session], t = terms[n.session]; return `<div class="slot" data-fin="${n.id}" data-project="${n.session}" data-t0="${Date.now()}"><div class="inner"><div class="fin-row">${mark('update', 'row')}
        <div class="al-main"><div class="req-h"><b>${esc(n.project)}</b>${chip(se.branch, 'i-branch')}${chip(se.sid, 'i-terminal')}<span class="sp"></span>${appBtn(t ? t.app : se.app)}<span class="age" data-age>now</span></div>
        <div class="upd-hl">${esc(n.line)}</div></div>
        <button type="button" class="x" data-act="dismiss" aria-label="Dismiss">${ic('i-x')}</button></div></div></div>`; }).join('');
    finEl.innerHTML = upRows + (!list.length ? '' : `<div class="fin-h"><span>Finished</span><small>nothing to do</small>${ups.length ? '' : clearBtn}</div>`
      + list.map(n => { const se = D.sessions[n.session], t = terms[n.session]; return `<div class="slot" data-fin="${n.id}" data-project="${n.session}" data-t0="${Date.now()}"><div class="inner"><div class="fin-row">${mark('done', 'row')}
        <div class="al-main"><div class="req-h"><b>${esc(n.project)}</b>${chip(se.branch, 'i-branch')}${chip(se.sid, 'i-terminal')}<span class="sp"></span>${appBtn(t ? t.app : se.app)}<span class="age" data-age>now</span></div>
        <div class="req-sub">${esc(n.text)}</div></div>
        <button type="button" class="x" data-act="dismiss" aria-label="Dismiss">${ic('i-x')}</button></div></div></div>`; }).join(''));
    update();
    if (!fresh) return;
    showPeek(fresh.kind === 'update' ? { slot: 'update', title: `${fresh.project} · Update`, body: fresh.line } : { slot: 'done', title: `${fresh.project} · Done`, body: fresh.text });
    say(`Finished: ${fresh.project}. ${fresh.text}`);
    scheduleAuto();
  }

  // An answered card just goes, as in the app: nothing is written in the notch.
  // What the answer did is said in the line under the MacBook.
  function resolve(slot, note) {
    if (slot.dataset.gone) return;
    slot.dataset.gone = '1';
    // The answer belongs to the scenario: the iPhone and the terminal view follow it from there.
    if (!remote && D.requests[slot.dataset.key]) D.answer(slot.dataset.key, slot._how || 'allow', 'notch', slot._extra);
    if (slot.dataset.notice && !remote) D.dismiss(slot.dataset.notice, 'notch');
    const hadFocus = slot.contains(document.activeElement);
    slot.querySelector('.inner').inert = true;
    clearAuto();
    if (note) narrate(note);
    if (reduce) return remove(slot, hadFocus);
    slot.classList.add('leave');
    later(() => remove(slot, hadFocus), 300);
  }

  function narrate(text) {
    statusEl.textContent = text;
    statusKeep = Date.now() + 3200;
    setTimeout(renderStatus, 3300);
    say(text);
  }

  function remove(slot, hadFocus) {
    queue = queue.filter(s => s !== slot);
    const g = slot.parentElement;
    slot.remove();
    if (g && g.classList.contains('group') && !g.querySelector('.slot')) g.remove();
    update();
    if (hadFocus) (queue.find(sl => !sl.dataset.gone)?.querySelector('button:not([disabled])') || wings).focus();
    if (!queue.length) {
      if (!hovered && !focused && !reduce) setOpen(false);
    }
    scheduleAuto();
  }

  function clearFinished() {
    const hadFocus = finEl.contains(document.activeElement);
    D.noticesHere().filter(n => n.kind !== 'failed').forEach(n => D.dismiss(n.id, 'notch'));
    if (hadFocus) wings.focus();
  }

  // What plays by itself is the story in the scenario; here only its permission to play is kept up to date.
  function scheduleAuto() { clearAuto(); renderStatus(); D.kick(); }

  function wipe() {
    flowT.forEach(clearTimeout); flowT = []; clearAuto();
    queue = []; notice = null;
    reqsEl.innerHTML = ''; alertsEl.innerHTML = ''; finEl.innerHTML = '';
    clearTimeout(tuckT); clearTimeout(frontT); stage.classList.remove('focusing');
    bindTerms(); resetTerms();
    setOpen(false); update();
    renderStatus();
  }
  // The host's view from the scenario's state: after a restart, a jump to a step, or a change of host.
  function sync() {
    wipe();
    const st = D.state;
    Object.values(terms).forEach(t => {
      (st.log[t.project] || []).forEach(e => {
        if (e.t === 'res') { const r = e.key && D.requests[e.key]; if (r && r.call) tLine(t, 'hl', r.call); tLine(t, e.fail ? 'bad' : '', e.term); } else if (e.t === 'me') tLine(t, 'me', '> ' + e.text); else if (e.t === 'reply' && e.done) tLine(t, 'hl', '● ' + e.text);
      });
      if (st.where[t.project] === 'phone') { t.el.classList.add('away'); t.state = 'stop'; t.stat.hidden = true; }
      else if (st.status[t.project] === 'done') tDone(t, []);
      else if (st.status[t.project] === 'stopped' || st.status[t.project] === 'background') { t.state = 'stop'; t.stat.hidden = true; }
    });
    D.pendingHere().forEach(k => arrive(k, true));
    D.noticesHere().filter(n => n.kind === 'failed').forEach(n => arrive(n.id, true, alertOf(n)));
    showFinished();
    // Something waits on this host: the notch opens on it, as it does when it arrives.
    if (queue.length && !headless()) tuckT = setTimeout(() => { if (queue.length && !island.classList.contains('open')) setOpen(true); }, 900);
  }

  let statusKeep = 0;
  function renderStatus() {
    if (Date.now() < statusKeep) return;
    pauseBtn.querySelector('span').textContent = userPaused ? 'Play' : 'Pause';
    pauseBtn.querySelector('use').setAttribute('href', userPaused ? '#i-play' : '#i-pause');
    pauseBtn.hidden = reduce;
    statusEl.textContent = menu.paused ? 'Paused from the menu: the real app would now ask in the terminal. Untick Pause to go on.'
      : reduce ? 'Reduced motion is on, so nothing plays by itself. Every button works.'
      : userPaused ? 'Paused. Click anything in the notch yourself, or press Play.'
      : paused() ? 'Paused while you try it. Every button works.'
      : D.busy() ? 'Paused while you try it. Every button works, on both sides.'
      : 'Plays by itself. Answer on either side: the other one follows.';
  }

  // Elapsed time on every card, like the app's 1-second timeline.
  function tick() {
    const now = Date.now();
    panel.querySelectorAll('[data-age]').forEach(el => {
      const t0 = Number(el.closest('[data-t0]')?.dataset.t0 || now);
      const s = Math.max(0, Math.round((now - t0) / 1000));
      el.textContent = s < 3 ? 'now' : s < 60 ? `${s}s` : `${Math.floor(s / 60)}m`;
    });
  }
  setInterval(() => { if (inView && !document.hidden) tick(); }, 1000);

  function setError(input, msg) {
    const err = document.getElementById(input.getAttribute('aria-describedby'));
    err.textContent = msg;
    input.setAttribute('aria-invalid', msg ? 'true' : 'false');
  }

  function questionReady(slot) {
    const other = q('.other', slot);
    const ok = !!q('[data-act=opt][aria-pressed=true]', slot) || (!other.hidden && q('input', other).value.trim() !== '');
    q('[data-act=submit]', slot).setAttribute('aria-disabled', String(!ok));
    return ok;
  }

  function submit(slot) {
    const it = slot._it;
    if (it.kind === 'question') {
      if (!questionReady(slot)) { say('Pick an option or type your own answer first.'); return; }
      const pick = q('[data-act=opt][aria-pressed=true]', slot);
      const answer = pick ? pick.querySelector('span').firstChild.textContent : q('.other input', slot).value.trim();
      slot._extra = pick ? { pick: +pick.dataset.i } : { answer };
      tAnswer(terms[it.project], [['', `  ⎿ ${answer}`]]);
      return resolve(slot, `Submit: “${answer}” goes back to Claude Code.`);
    }
    const input = q('input', slot);
    if (!input.value.trim()) { setError(input, 'Required'); input.focus(); return; }
    tAnswer(terms[it.project], [['', '  ⎿ Sent']]);
    resolve(slot, 'Submit: the form goes back to the MCP server.');
  }

  // ----- Events
  panel.addEventListener('click', e => {
    const b = e.target.closest('[data-act]');
    if (!b || b.getAttribute('aria-disabled') === 'true' && b.dataset.act !== 'submit') return;
    if (e.isTrusted) { engagedUntil = Date.now() + 8000; scheduleAuto(); later(scheduleAuto, 8100); }
    const slot = b.closest('.slot');
    const it = slot && slot._it;
    const term = it && terms[it.project], td = slot && termOf(slot.dataset.key);
    const fresh = slot && !slot.dataset.gone;
    if (slot) slot._how = { allow: 'allow', always: 'always', deny: 'deny', submit: 'submit', term: 'allow', decline: 'deny', cancel: 'deny' }[b.dataset.act] || slot._how;
    switch (b.dataset.act) {
      case 'jump':
        showTerminal(it ? it.project : slot.dataset.project, b);
        narrate(menu.windowFocus ? `In the app, this brings ${b.dataset.app} to the front, on the session’s own window.`
          : `In the app, this brings ${b.dataset.app} to the front. Exact Window Focus is what raises the session’s own window.`);
        break;
      case 'more': {
        const open = b.getAttribute('aria-expanded') !== 'true';
        const d = document.getElementById(b.getAttribute('aria-controls'));
        d.hidden = !open;
        b.setAttribute('aria-expanded', String(open));
        // As in the app: "Show full …" until it was opened once, then "Less" / "Details".
        b.querySelector('span').textContent = open ? 'Less' : 'Details';
        b.classList.replace('a-q', 'a-quiet');
        // An opened command is read in the detail, whole: not twice.
        const body = q('.req-body', slot);
        if (body) { body.classList.toggle('clamp', !open); body.hidden = open && !!it.code; }
        checkOverflow();
        break;
      }
      case 'allow': if (fresh) tAnswer(term, td.yes);
        resolve(slot, it.plan ? 'Approve: Claude Code starts working on the plan.' : 'Allow: Claude Code runs it, this once.'); break;
      case 'always': if (fresh) tAnswer(term, td.yes);
        resolve(slot, 'Always: allowed, and Claude Code won’t ask again for this kind of action.'); break;
      case 'deny': if (fresh) it.plan ? tAnswer(term, [['', '  ⎿ Plan rejected: keep planning']])
          : tAnswer(term, [['', '  ⎿ Denied'], ['', '  ⎿ Interrupted · What should Claude do instead?']], 'stop');
        resolve(slot, it.plan ? 'Keep Planning: the plan is rejected and Claude Code keeps planning.' : 'Deny: the request is refused and the turn stops, as in the terminal.'); break;
      case 'opt':
        slot.querySelectorAll('[data-act=opt]').forEach(o => o.setAttribute('aria-pressed', String(o === b)));
        q('.other', slot).hidden = true; q('[data-act=other]', slot).hidden = false;
        questionReady(slot); break;
      case 'other': {
        slot.querySelectorAll('[data-act=opt]').forEach(o => o.setAttribute('aria-pressed', 'false'));
        b.hidden = true;
        const o = q('.other', slot); o.hidden = false; q('input', o).focus();
        questionReady(slot); checkOverflow(); break;
      }
      case 'other-x':
        q('.other', slot).hidden = true; q('.other input', slot).value = '';
        q('[data-act=other]', slot).hidden = false; q('[data-act=other]', slot).focus();
        questionReady(slot); break;
      case 'pick':
        b.parentElement.querySelectorAll('[data-act=pick]').forEach(o => o.setAttribute('aria-pressed', String(o === b))); break;
      case 'switch': b.setAttribute('aria-checked', String(b.getAttribute('aria-checked') !== 'true')); break;
      case 'submit': submit(slot); break;
      case 'decline': if (fresh) tAnswer(term, [['', '  ⎿ Declined']]);
        resolve(slot, 'Decline: the MCP server is told no.'); break;
      case 'cancel': if (fresh) tAnswer(term, [['', '  ⎿ Cancelled']]);
        resolve(slot, 'Cancel: dismissed without an answer.'); break;
      case 'term': {
        // The question stays in the terminal, which comes forward; a moment later it is answered there.
        if (!fresh) break;
        const first = td.ask[2][0];
        showTerminal(it.project);
        termT.push(setTimeout(() => { if (term.asked === slot.dataset.key) tAnswer(term, it.kind === 'form' ? td.yes : [['', `  ⎿ ${first}`]]); }, 3400));
        resolve(slot, `The card is gone: answer in ${it.app} instead.`); break;
      }
      case 'dismiss':
        if (slot && slot._it) resolve(slot);
        else if (slot && slot.dataset.fin) D.dismiss(slot.dataset.fin, 'notch');
        else clearFinished();
        break;
      case 'clear': clearFinished(); break;
    }
  });
  panel.addEventListener('input', e => {
    const slot = e.target.closest('.slot');
    if (!slot) return;
    if (slot._it.kind === 'question') questionReady(slot);
    else if (e.target.matches('.field-in')) setError(e.target, e.target.value.trim() ? '' : 'Required');
  });
  panel.addEventListener('keydown', e => {
    if (e.key === 'Enter' && e.target.matches('input')) { e.preventDefault(); submit(e.target.closest('.slot')); }
  });
  panel.addEventListener('scroll', checkOverflow, { passive: true });

  wings.addEventListener('click', () => {
    if (island.dataset.state === 'idle') return narrate('Nothing is waiting, so the notch is only a notch.');
    clearTimeout(tuckT);
    setOpen(!island.classList.contains('open'));
  });
  // Labels are not buttons in the app either: a click says what the label is.
  panel.addEventListener('click', e => {
    if (e.target.closest('button, input')) return;
    const c = e.target.closest('.chip, .proj');
    if (!c) return;
    narrate(c.classList.contains('proj') ? 'A project’s requests are listed together under its name.'
      : c.classList.contains('warn') ? `“${c.textContent.trim()}” is a warning about this request, not a button.`
      : `“${c.textContent.trim()}” is a label, not a button: it tells you which session is asking.`);
  });
  panel.addEventListener('click', e => {
    // A click on an update or finished row opens its session, as the arrow does.
    const row = e.target.closest('.fin-row');
    if (row && !e.target.closest('button')) row.querySelector('[data-act=jump]')?.click();
  });
  island.addEventListener('mouseenter', () => { hovered = true; setOpen(true); scheduleAuto(); });
  island.addEventListener('mouseleave', () => {
    hovered = false;
    if (!queue.length && !notice) setOpen(false);
    scheduleAuto();
  });
  island.addEventListener('focusin', e => {
    if (!e.target.matches(':focus-visible')) return;
    focused = true; setOpen(true); scheduleAuto();
  });
  island.addEventListener('focusout', e => {
    if (island.contains(e.relatedTarget)) return;
    focused = false; scheduleAuto();
  });
  // ---------- Menu bar: the eyebrow and its menu ----------
  // Item for item as StatusMenu.items(for:). Toggles keep the menu open here so the checkmark is seen to flip.
  const mbBtn = $('#mb-btn'), mbMenu = $('#mb-menu');
  const SOUNDS = ['Tink', 'Pop', 'Chime', 'Drop', 'HUD', 'Power Up'];
  const ck = '<svg class="ck" viewBox="0 0 12 12" aria-hidden="true"><path d="M2 6.4 4.8 9.2 10 2.8"/></svg>';
  let winkT = 0, checkT = 0;

  // The activity grid, as ActivityGrid builds it: 26 weeks that end with this week, Monday first, a day's level
  // from its prompts (1 to 4, in equal steps up to the busiest day). The days are made up, and the same on every
  // load: quiet early months, busier recent ones, lighter weekends. "Today" is the Thursday on the menu bar clock.
  const activityHTML = (() => {
    const DAY = 864e5, WEEKS = 26, today = Date.UTC(2026, 10, 19);
    const first = today - 3 * DAY - 7 * (WEEKS - 1) * DAY; // Monday of the first week
    const WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const MO = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    let seed = 20261119;
    const rnd = () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
    const count = (n, noun) => `${n.toLocaleString('en-US')} ${noun}${n === 1 ? '' : 's'}`;
    const weeks = [];
    for (let c = 0; c < WEEKS; c++) {
      const week = [];
      for (let r = 0; r < 7; r++) {
        const t = first + (c * 7 + r) * DAY;
        if (t > today) { week.push(null); continue; }
        const ramp = (c * 7 + r) / (WEEKS * 7), weekend = r > 4, a = rnd(), b = rnd(), d = rnd(), e = rnd();
        const off = a < (weekend ? .9 - .4 * ramp : .66 - .6 * ramp);
        const prompts = off ? 0 : Math.max(1, Math.round((weekend ? .35 : 1) * (4 + 62 * ramp * ramp) * (.25 + .75 * b)));
        week.push({ date: new Date(t), prompts, tools: prompts ? Math.round(prompts * (5 + 5 * d)) : 0, sessions: prompts ? Math.max(1, Math.round(prompts / (3 + 3 * e))) : 0, today: t === today });
      }
      weeks.push(week);
    }
    const days = weeks.flat().filter(Boolean);
    const busiest = Math.max(...days.map(x => x.prompts)), total = days.reduce((n, x) => n + x.prompts, 0);
    // Amber #F89A22 in four steps over a fixed dark grey (48); an empty day is a faint grey square.
    const mix = (to, k) => Math.round(48 + (to - 48) * k);
    const color = l => l ? `rgb(${[0xF8, 0x9A, 0x22].map(v => mix(v, [.32, .55, .78, 1][l - 1])).join(',')})` : `rgb(${mix(255, .14)},${mix(255, .14)},${mix(255, .14)})`;
    const level = p => p ? Math.min(4, Math.max(1, Math.ceil(4 * p / busiest))) : 0;
    const detail = x => { const n = `${WD[x.date.getUTCDay()]}, ${MO[x.date.getUTCMonth()]} ${x.date.getUTCDate()}`; return x.prompts ? `${n}: ${count(x.prompts, 'prompt')} · ${count(x.tools, 'tool call')} · ${count(x.sessions, 'session')}` : `${n}: No activity`; };
    // A month name over the week its first day is in, at least three columns from the one before.
    const months = [];
    weeks.forEach((week, c) => {
      const starts = week.find(x => x && x.date.getUTCDate() === 1) || (c === 0 ? week[0] : null);
      if (!starts) return;
      const last = months[months.length - 1];
      if (last && c - last.c < 3) { if (last.c === 0 && starts.date.getUTCDate() === 1) months[months.length - 1] = { c, t: MO[starts.date.getUTCMonth()] }; return; }
      months.push({ c, t: MO[starts.date.getUTCMonth()] });
    });
    const headline = `${count(total, 'prompt')} in the last ${WEEKS} weeks`;
    const top = days.reduce((m, x) => x.prompts > m.prompts ? x : m);
    const label = `Activity, the last ${WEEKS} weeks: ${count(total, 'prompt')} on ${count(days.filter(x => x.prompts).length, 'day')}. Busiest: ${detail(top).split(' · ')[0]}.`;
    return `<div class="mi-a"><div class="ag" role="img" aria-label="${esc(label)}"><div class="ag-x"><div class="ag-in">
      <div class="ag-m">${months.map(m => `<span style="left:${28 + m.c * 11}px">${m.t}</span>`).join('')}</div>
      <div class="ag-g"><div class="ag-w"><span>Mon</span><span></span><span>Wed</span><span></span><span>Fri</span><span></span><span></span></div>${
        weeks.map(w => `<div>${w.map(x => x ? `<i${x.today ? ' class="today"' : ''} style="background:${color(level(x.prompts))}" data-d="${esc(detail(x))}" title="${esc(detail(x))}"></i>` : '<span></span>').join('')}</div>`).join('')}</div></div></div>
      <div class="ag-f"><span class="t" data-h="${esc(headline)}">${esc(headline)}</span><span class="lg">Less${[0, 1, 2, 3, 4].map(l => `<i style="background:${color(l)}"></i>`).join('')}More</span></div>
    </div></div>`;
  })();

  function menuItems() {
    const n = queue.filter(sl => sl._it.kind !== 'alert' && !sl.dataset.gone).length;
    const status = menu.paused ? 'Paused' : n === 0 ? 'No pending approvals' : n === 1 ? '1 pending approval' : `${n} pending approvals`;
    const forPhone = Object.keys(D.state.where).filter(k => D.state.where[k] === 'phone' && D.hostOf(k) === D.host).length;
    return [
      ['header', 'Remote'], ['phone', 'iPhone 18 Pro Max'],
      ...(forPhone ? [['text', forPhone === 1 ? '1 iPhone session running' : forPhone + ' iPhone sessions running']] : []),
      ['button', 'pauseRemote', 'Pause Remote'], ['button', 'unpair', 'Disconnect iPhone…'], ['button', 'rebuild', 'Rebuild Index'], ['sep'],
      ['header', 'Notch'], ['text', status],
      ['toggle', 'paused', 'Pause (ask in Terminal)'], ['toggle', 'playSound', 'Play Sound'],
      ...(menu.playSound ? [['sounds']] : []),
      ['toggle', 'showFinished', 'Show Finished Sessions'], ['toggle', 'windowFocus', 'Exact Window Focus'],
      ['sep'], ['toggle', 'launchAtLogin', 'Launch at Login'], ['sep'],
      ['header', 'Activity'], ['activity'], ['sep'],
      ['button', 'uninstall', 'Uninstall Unibrow…'], ['sep'],
      ['text', 'Unibrow ' + APP_VERSION],
      ['button', 'update', menu.checking ? 'Checking for Updates…' : 'Check for Updates…', { off: menu.checking }],
      ['button', 'about', 'About Unibrow'], ['button', 'quit', 'Quit Unibrow', { key: '⌘Q' }],
    ];
  }

  function renderMenu() {
    if (!menu.open) return;
    const key = document.activeElement && mbMenu.contains(document.activeElement) ? document.activeElement.dataset.k : null;
    mbMenu.innerHTML = menuItems().map(([type, a, b, o = {}]) => {
      switch (type) {
        case 'header': return `<div class="mi-h" role="presentation">${esc(a)}</div>`;
        case 'text': return `<div class="mi" role="menuitem" aria-disabled="true">${esc(a)}</div>`;
        case 'note': return `<div class="mi" role="menuitem" aria-disabled="true" aria-label="${esc(a)}, ${esc(b)}"><svg class="ph" viewBox="0 0 10 14" aria-hidden="true"><rect x="1.3" y=".9" width="7.4" height="12.2" rx="2"/><path d="M4 2.9h2"/></svg>${esc(a)}<span class="mi-badge">${esc(b)}</span></div>`;
        case 'phone': return `<div class="mi" role="menuitem" aria-disabled="true" aria-label="${esc(a)}, connected"><svg class="ph" viewBox="0 0 10 14" aria-hidden="true"><rect x="1.3" y=".9" width="7.4" height="12.2" rx="2"/><path d="M4 2.9h2"/></svg>${esc(a)}<i class="mi-on" aria-hidden="true"></i></div>`;
        case 'sep': return '<div class="mi-sep" role="separator"></div>';
        case 'toggle': return `<button type="button" class="mi" role="menuitemcheckbox" aria-checked="${menu[a]}" data-k="${a}" tabindex="-1">${ck}${esc(b)}</button>`;
        case 'button': return `<button type="button" class="mi" role="menuitem" data-k="${a}" tabindex="-1"${o.off ? ' aria-disabled="true"' : ''}>${esc(b)}${o.key ? `<span class="kbd" aria-hidden="true">${o.key}</span>` : ''}</button>`;
        case 'activity': return activityHTML;
        case 'sounds': return `<div class="mi-s" role="group" aria-label="Sound"><svg class="note" viewBox="0 0 12 12" aria-hidden="true"><path d="M4.2 1.9 10 .8v7.1a1.9 1.6 0 1 1-1.1-1.45V3.1L5.3 3.8v5.3A1.9 1.6 0 1 1 4.2 7.65z"/></svg>${
          SOUNDS.map(t => `<button type="button" class="cap" role="menuitemradio" aria-checked="${t === menu.sound}" data-k="sound:${t}" tabindex="-1"><svg viewBox="0 0 10 10" aria-hidden="true"><path d="M1.6 5.4 4 7.8 8.4 2.4"/></svg>${t}</button>`).join('')}</div>`;
      }
    }).join('');
    if (key) mbMenu.querySelector(`[data-k="${key}"]`)?.focus();
    // On a narrow screen the grid scrolls sideways: start at the newest week.
    const a = mbMenu.querySelector('.ag-x');
    if (a) a.scrollLeft = a.scrollWidth;
  }

  const menuTargets = () => [...mbMenu.querySelectorAll('button:not([aria-disabled="true"])')];
  const mood = () => { mbBtn.dataset.mood = menu.paused ? 'paused' : 'watching'; };

  function openMenu(focusFirst) {
    if (menu.open) return;
    menu.open = true;
    mbMenu.hidden = false;
    mbBtn.setAttribute('aria-expanded', 'true');
    renderMenu();
    // One wink as the menu opens: the left eye closes for 350 ms. Not while paused, not with reduced motion.
    if (!menu.paused && !reduce) {
      clearTimeout(winkT);
      mbBtn.dataset.mood = 'winking';
      winkT = setTimeout(mood, 350);
    }
    if (focusFirst) menuTargets()[0]?.focus();
    scheduleAuto();
  }

  function closeMenu(refocus) {
    if (!menu.open) return;
    menu.open = false;
    mbMenu.hidden = true;
    mbBtn.setAttribute('aria-expanded', 'false');
    if (refocus) mbBtn.focus();
    scheduleAuto();
  }

  mbBtn.addEventListener('click', e => { if (menu.open) closeMenu(); else openMenu(e.detail === 0); });
  mbBtn.addEventListener('keydown', e => {
    if (e.key === 'ArrowDown') { e.preventDefault(); openMenu(true); menuTargets()[0]?.focus(); }
  });
  mbMenu.addEventListener('click', e => {
    const b = e.target.closest('button[data-k]');
    if (!b || b.getAttribute('aria-disabled') === 'true') return;
    const k = b.dataset.k;
    if (k.startsWith('sound:')) { menu.sound = k.slice(6); narrate(`Sound: ${menu.sound}.`); return renderMenu(); }
    if (k in menu) {
      menu[k] = !menu[k];
      if (k !== 'paused') narrate(`${b.textContent.trim()} is ${menu[k] ? 'on' : 'off'}.`);
      if (k === 'paused') { clearTimeout(winkT); mood(); mbBtn.setAttribute('aria-label', menu.paused ? 'Unibrow menu, paused' : 'Unibrow menu'); }
      update(); scheduleAuto();
      return;
    }
    if (k === 'update') {
      menu.checking = true; renderMenu();
      clearTimeout(checkT);
      checkT = setTimeout(() => { menu.checking = false; renderMenu(); narrate('Unibrow is up to date.'); }, 1400);
      return;
    }
    closeMenu(true);
    narrate({ quit: 'Quit Unibrow: Claude Code asks in the terminal again, as always.', about: 'About Unibrow: version ' + APP_VERSION + '.',
      uninstall: 'In the app, this opens the uninstall dialog. Nothing is removed in this demo.',
      pauseRemote: 'In the app, this stops syncing with the iPhone. Nothing is deleted; resume any time.',
      unpair: 'In the app, this disconnects the iPhone. Nothing is disconnected in this demo.',
      rebuild: 'In the app, this rebuilds the index of projects and sessions the iPhone reads.' }[k]);
  });
  // Pointing at a day shows it on the line under the grid, in place of the total.
  const showDay = e => {
    const line = mbMenu.querySelector('.ag-f .t');
    if (!line) return;
    const cell = e.type !== 'mouseout' && e.target.closest?.('.ag-g i');
    if (cell) line.textContent = cell.dataset.d;
    else if (e.type === 'mouseout' || e.target.closest?.('.ag')) line.textContent = line.dataset.h;
  };
  ['mouseover', 'mouseout', 'click'].forEach(t => mbMenu.addEventListener(t, showDay));
  mbMenu.addEventListener('keydown', e => {
    const t = menuTargets(), i = t.indexOf(document.activeElement);
    const go = j => { e.preventDefault(); t[(j + t.length) % t.length]?.focus(); };
    if (e.key === 'ArrowDown' || e.key === 'ArrowRight') go(i + 1);
    else if (e.key === 'ArrowUp' || e.key === 'ArrowLeft') go(i < 0 ? -1 : i - 1);
    else if (e.key === 'Home') go(0);
    else if (e.key === 'End') go(-1);
    else if (e.key === 'Tab') closeMenu();
  });
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && menu.open) { e.preventDefault(); closeMenu(true); } });
  document.addEventListener('pointerdown', e => {
    if (menu.open && !mbMenu.contains(e.target) && !mbBtn.contains(e.target)) closeMenu();
  });

  pauseBtn.addEventListener('click', () => { userPaused = !userPaused; scheduleAuto(); syncLive(); });
  replayBtn.addEventListener('click', () => { userPaused = false; D.restart(true); syncLive(); });
  document.addEventListener('visibilitychange', () => { scheduleAuto(); syncLive(); });

  new IntersectionObserver(([e]) => {
    inView = e.isIntersecting;
    if (inView && !started) { started = true; sync(); D.start(); }
    scheduleAuto(); syncLive();
  }, { threshold: .3 }).observe(stage);
  // ---------- The link with the scenario (demo.js) and, through it, with the iPhone ----------
  // A session the host runs for the iPhone has no window and no label on the desktop: the Unibrow menu counts it
  // ("1 iPhone session running"), and its requests come to the notch like any other.
  D.view({ canAuto: () => !reduce && inView && !document.hidden && !paused() });
  D.on(ev => {
    // What happens on a host that is not shown (an answer given in the iPhone's Inbox) is in the state; it is drawn when that host is chosen.
    if (ev.host && ev.type !== 'host' && ev.host !== D.host.id) return;
    const term = ev.request && terms[ev.request.project];
    switch (ev.type) {
      case 'reset': case 'host': sync(); break;
      case 'notice': {
        const n = ev.notice;
        if (n.kind === 'failed') arrive(n.id, false, alertOf(n));
        else if (n.kind === 'update') { const t = terms[n.session]; if (t) { const e = (D.state.log[n.session] || []).filter(x => x.t === 'reply').pop(); tAnswer(t, [['hl', '● ' + (e ? e.text : '')], ['', '  ⎿ ' + n.text]], 'stop'); } showFinished(n); }
        else { if (terms[n.session]) tDone(terms[n.session], [['hl', '● ' + n.text]]); showFinished(n); }
        break;
      }
      case 'add': arrive(ev.key); break;
      case 'dismiss': {
        // One notice for both sides: dismissed here or on the iPhone, it goes from the notch.
        const slot = queue.find(sl => sl.dataset.notice === ev.id && !sl.dataset.gone);
        if (slot) { remote = true; resolve(slot); remote = false; }
        showFinished();
        if (!queue.length && !notice && !hovered && !focused) setOpen(false);
        if (ev.source === 'phone') narrate('Dismissed on the iPhone: it is gone here too.');
        scheduleAuto();
        break;
      }
      case 'answer': {
        // Answered somewhere else (on the iPhone, or in the terminal of a host without a display): the card goes here too.
        if (ev.source === 'notch') break;
        const slot = queue.find(sl => sl.dataset.key === ev.key && !sl.dataset.gone);
        if (!slot) break;
        remote = true;
        if (ev.request.kind === 'question' && ev.how !== 'deny') {
          tAnswer(term, [['', `  ⎿ ${ev.extra.answer || ev.request.options[ev.extra.pick || 0][0]}`]]); resolve(slot);
        } else if (ev.how === 'deny') {
          tAnswer(term, [['', ev.request.kind === 'plan' ? '  ⎿ Plan rejected: keep planning' : '  ⎿ Denied']], ev.request.kind === 'command' ? 'stop' : 'work'); resolve(slot);
        } else { tAnswer(term, termOf(ev.key).yes); resolve(slot); }
        remote = false;
        narrate(ev.source === 'phone'
          ? (ev.how === 'deny' ? 'Denied on the iPhone: the card is gone here too.' : 'Approved on the iPhone with Face ID: the card is gone here too.')
          : 'Answered in the terminal: the card on the iPhone is gone too.');
        break;
      }
      case 'auto-host': {
        // The story answers this one on the host, where the visitor can see it happen.
        if (headless() || ev.handled) break;
        const slot = queue.find(sl => sl.dataset.key === ev.key && !sl.dataset.gone);
        if (!slot) break;
        ev.handled = true;
        setOpen(true);
        if (D.requests[ev.key].kind === 'question') autoT.push(setTimeout(() => press(q(`[data-act=opt][data-i="${ev.pick || 0}"]`, slot)), 700), setTimeout(() => act('submit')(slot), 2300));
        else autoT.push(setTimeout(() => more(slot), 500), setTimeout(() => act(ev.how)(slot), 2300));
        break;
      }
      case 'send': {
        const t = terms[ev.project];
        if (t) { tAnswer(t, [['me', '> ' + ev.text]]); spotlight(ev.project); narrate('Sent from the iPhone: the message is in the session on the host.'); }
        break;
      }
      case 'new': narrate('New session from the iPhone: it runs on the host with no window. The Unibrow menu counts it.'); break;
      case 'stop': if (terms[ev.project]) tAnswer(terms[ev.project], [['', '  ⎿ Interrupted · What should Claude do instead?']], 'stop'); break;
      case 'takeover': {
        const t = terms[ev.id];
        if (!t) break;
        t.el.classList.add('away'); t.state = 'stop'; t.stat.hidden = true;
        narrate(`Take over: Claude Code stops in ${headless() ? 'the terminal' : t.app}, and the session goes on for the iPhone.`);
        break;
      }
      case 'open': {
        const t = terms[ev.id];
        if (t) {
          t.el.classList.remove('away'); t.app = 'Terminal'; t.el.querySelector('.wa').textContent = 'Terminal';
          t.secs = 0; tWork(t);
          if (!ev.quiet) { spotlight(ev.id); narrate('Open on Host: the iPhone stops running the session, and it continues in Terminal.'); }
        } else if (!ev.quiet) narrate('Open on Host: the session opens in Terminal on the host.');
        break;
      }
      case 'touch': renderStatus(); break;
    }
    renderMenu();
  });
  document.addEventListener('unibrow:device', () => { scheduleAuto(); syncLive(); });

  bindTerms();
  renderStatus();

})();
