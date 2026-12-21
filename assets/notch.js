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
  const stripEl = $('#strip'), countEl = $('#count'), reqsEl = $('#reqs'), alertsEl = $('#alerts'), finEl = $('#fin'), peekEl = $('#peek'), wingArt = $('.wing-l');
  const live = $('#demo-live'), statusEl = $('#demo-status'), pauseBtn = $('#demo-pause'), replayBtn = $('#demo-replay');

  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const ic = (id, cls = '') => `<svg class="icon ${cls}" aria-hidden="true"><use href="#${id}"/></svg>`;
  const glyph = (cls = '') => `<svg class="glyph ${cls}" aria-hidden="true"><use href="#g-ub"/></svg>`;
  // A state's mark (marks.js): the closed notch, the strip, the headings of the list and an agent's row have the same one.
  const Marks = window.UnibrowMarks;
  const stateMark = s => `<ub-mark s="${s}"></ub-mark>`;
  // Invisible and bidi characters are shown escaped, as the app does: \u{200B}.
  const vis = s => esc(s).replace(/[\u200B-\u200F\u202A-\u202E\u2060-\u2064\uFEFF]/g,
    c => `<span class="esc">\\u{${c.codePointAt(0).toString(16).toUpperCase()}}</span>`);
  const chip = (text, icon, warn) => `<span class="chip${warn ? ' warn' : ''}">${icon ? ic(icon) : ''}${esc(text)}</span>`;
  // 1.0.0 (open core #81): every card names where its event comes from, the orange "✳ Claude Code" (SourceChip);
  // a subagent's request says who asks next to its title, `Bash ↳ 🤖 general-purpose` (SubagentAttribution), with
  // the robot drawn cell by cell (RobotGlyph); the hover tells the task.
  const SRC = '<span class="chip src" title="Event from Claude Code"><b aria-hidden="true">✳</b>Claude Code</span>';
  const robot = '<svg class="robot" viewBox="0 0 9 6" aria-hidden="true"><use href="#i-robot"/></svg>';
  const turn = ic('i-turn', 'turn');
  const via = (type, task) => `<span class="via" title="Subagent ${esc(type)}: ${esc(task || 'task unknown (started before the app)')}">${turn}${robot}${esc(type)}</span>`;
  const appBtn = app => `<button type="button" class="app" data-act="jump" data-app="${esc(app)}" aria-label="Show ${esc(app)}">${esc(app)} ${ic('i-arrow')}</button>`;
  // The drawing on the wing, in the peek and on every row: needs you, a question, done, an error, an update.
  const mark = (slot, cls = '') => UnibrowGeezers.html(slot, 1, cls);
  const head = (it, slot = it.id && D.requests[it.id] ? D.artOf(it.id) : 'ask') => `<div class="req-h">${mark(slot)}<b>${esc(it.title)}</b>${it.agent ? via(it.agent, it.task) : ''}<span class="sp"></span>${appBtn(it.app)}<span class="age" data-age></span></div>
    <div class="req-c"><span class="tool">${ic(it.icon)}</span>${SRC}${it.branch ? chip(it.branch, 'i-branch') : ''}${chip(it.session, 'i-terminal')}</div>`;
  const json = obj => esc(JSON.stringify(obj, null, 2)).replace(/^( *)(&quot;[^&]+&quot;):/gm, '$1<span class="k">$2</span>:');
  const diff = (rm, add) => rm.map(l => `<span class="rm">− ${esc(l)}</span>`).join('') + add.map(l => `<span class="add">+ ${esc(l)}</span>`).join('');

  // "Always" on a card (AlwaysAllowPanel): the button only opens what can be allowed for good, in words and as the rule.
  // The buttons that grant are next to what they grant. A rule that covers far more than this call is orange.
  const SCOPES = { session: ['This session', 'Until this Claude Code session ends. Nothing is saved.'],
    project: ['This project', 'For you, in every session of this project. Claude Code saves it in .claude/settings.local.json.'] };
  const spoken = a => a.gives.map(g => [g.title, g.detail, g.rule].filter(Boolean).join(', ')).join('; ');
  const alwaysHTML = it => `<div class="aw" id="aw-${it.id}" role="group" aria-label="Allow now, and don’t ask again for" hidden>
        <p class="aw-t" aria-hidden="true">Allow now, and don’t ask again for</p>
        ${it.always.gives.map((g, i) => `<div class="aw-h"><b${g.broad ? ' class="broad"' : ''}>${esc(g.title)}</b>${i ? '' : `<span class="aw-b">${it.always.scopes.map(k =>
    `<button type="button" class="a a-q" data-act="grant" data-scope="${k}" title="${esc(SCOPES[k][1])}" aria-label="${SCOPES[k][0]}: ${esc(spoken(it.always))}">${SCOPES[k][0]}</button>`).join('')}</span>`}</div>
        ${g.detail ? `<p class="aw-d">${esc(g.detail)}</p>` : ''}
        <code class="aw-r">${vis(g.rule)}</code>`).join('')}
      </div>`;

  // ----- Card templates (mirror RequestCard, QuestionCard, ElicitationCard, AlertSection, FinishedSection)
  const tpl = {
    perm: it => `<div class="req">${head(it)}
      <div class="req-body clamp${it.code && it.noun === 'command' ? ' cmd-field' : ''}">${it.headline}</div>
      ${it.caption ? `<div class="req-sub">${esc(it.caption)}</div>` : ''}
      ${it.notes ? `<div class="notes">${it.notes.map(n => chip(...n)).join('')}</div>` : ''}
      ${it.detail ? `<div class="detail" id="d-${it.id}" hidden tabindex="0" aria-label="Full ${it.noun}">${it.detail}</div>` : ''}
      <div class="acts">
        ${it.detail ? `<button type="button" class="a ${it.show ? 'a-q' : 'a-quiet'}" data-act="more" aria-expanded="false" aria-controls="d-${it.id}"><span>${it.show || 'Details'}</span>${ic('i-chevron')}</button>` : ''}
        <span class="sp"></span>
        <button type="button" class="a a-deny" data-act="deny">${it.plan ? 'Keep Planning' : 'Deny'}</button>
        ${it.always ? `<button type="button" class="a a-q" data-act="always" aria-expanded="false" aria-controls="aw-${it.id}" aria-label="Always allow" title="Choose what Claude may do without asking again">Always${ic('i-chevron')}</button>` : ''}
        <button type="button" class="a a-ok" data-act="allow">${it.plan ? 'Approve' : 'Allow'}</button>
      </div>
      ${it.always ? alwaysHTML(it) : ''}</div>`,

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
        <div class="swrow"><button type="button" class="set-sw" role="switch" aria-checked="false" aria-labelledby="f-${it.id}-n" data-act="switch"></button><span aria-hidden="true">Yes</span></div>
        <div class="fdesc">Posts in the team channel</div></div>
      <div class="hr"></div>
      <div class="acts"><button type="button" class="a a-quiet" data-act="term">${ic('i-arrow')}Answer in ${esc(it.app)}</button><span class="sp"></span>
        <button type="button" class="a a-quiet" data-act="cancel">Cancel</button>
        <button type="button" class="a a-deny" data-act="decline">Decline</button>
        <button type="button" class="a a-ok" data-act="submit">Submit</button></div></div>`,

    alert: it => `<div class="alert${it.fail ? ' fail' : ''}">${mark(it.fail ? (it.notice ? D.noticeArt({ kind: 'failed', session: it.project }) : 'error') : 'ask', 'row')}
      <div class="al-main"><div class="req-h"><span class="pj">${projMark(it.project)}</span><b>${esc(it.project)}</b>${SRC}${chip(it.branch, 'i-branch')}${chip(it.session, 'i-terminal')}<span class="sp"></span>${appBtn(it.app)}<span class="age" data-age></span></div>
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
  // What Always offers for a request, in the app's words (AlwaysAllow.Permission): an edit offers what Claude Code proposes
  // for it, accepting all edits for this session; a page, its site; a command, the rule, or the exact line without one.
  function alwaysOf(r) {
    if (r.kind === 'plan') return null;
    if (r.kind === 'edit') return { scopes: ['session'], gives: [{ title: 'Accept all edits', detail: 'In the project and added folders, also with mkdir, touch, cp, mv, sed, rm and rmdir', rule: 'acceptEdits', broad: true }] };
    const scopes = ['session', 'project'];
    if (r.kind === 'fetch') { const site = new URL(r.body).host; return { scopes, gives: [{ title: `Fetch any page on ${site}`, rule: `WebFetch(domain:${site})` }] }; }
    // A line of several commands gets a rule for each one that needs it (`allow`); one answer grants them together.
    return { scopes, gives: (r.allow || [r.rule || r.body]).map(rule => {
      const broad = rule.endsWith(' *');
      return { title: broad ? `Any ${rule.slice(0, -2)} command` : 'This exact command', detail: r.outside ? 'Also outside the sandbox, where this one runs' : '', rule, broad };
    }) };
  }
  function itemOf(key) {
    const r = D.requests[key], se = D.sessions[r.project], t = terms[r.project];
    const it = { id: key, project: r.project, branch: se.branch, session: se.sid, app: t ? t.app : se.app, age: r.age || 0, agent: r.agent, task: r.task };
    if (r.kind === 'question') return Object.assign(it, { kind: 'question', header: r.header, question: r.q, options: r.options });
    Object.assign(it, { kind: 'perm', icon: ICON[r.tool], title: r.tool, always: alwaysOf(r), caption: r.caption });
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
  const projMark = id => { const hub = D.onGitHub(id); return `<svg class="icon${hub ? ' mark-' + repoMark() : ''}" aria-hidden="true"><use href="#${hub ? (repoMark() === 'github' ? 'i-github' : 'i-repo') : 'i-folder'}"/></svg>`; };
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
      if (!waiting().length && !notice) return;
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
  const menu = { open: false, paused: false, playSound: true, sound: 'Tink', look: 'smoke', kinds: { needs: true, failed: true, update: true, finished: true }, windowFocus: false, launchAtLogin: true, checking: false };
  // The kinds of notices the notch shows (NoticeFilter). Requests always show; the iPhone has its own choice.
  const kindOf = it => it.kind !== 'alert' ? null : it.fail ? 'failed' : 'needs';
  const shows = slot => menu.kinds[kindOf(slot._it)] !== false;
  const waiting = () => queue.filter(shows);
  const notesHere = () => D.noticesHere().filter(n => menu.kinds[n.kind]);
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

  let stillT = 0;
  function setOpen(v) {
    // With nothing to show there is only the notch: nothing to open.
    if (island.dataset.state === 'idle') v = false;
    if (v) island.classList.remove('peeking');
    // Open and still: the clip that let it grow goes, or the cards of Clear Liquid Glass could not blur what is behind them.
    clearTimeout(stillT);
    if (v) stillT = setTimeout(() => island.classList.add('still'), reduce ? 0 : 650);
    else if (island.classList.contains('still')) { island.classList.remove('still'); void island.offsetWidth; }
    island.classList.toggle('open', v);
    wings.setAttribute('aria-expanded', String(v));
    panel.inert = !v;
    checkOverflow();
  }
  function checkOverflow() { requestAnimationFrame(() => panel.classList.toggle('over', panel.scrollHeight - panel.scrollTop > panel.clientHeight + 4)); }

  function update() {
    const n = waiting().length;
    const failed = waiting().some(sl => sl._it.fail && !sl.dataset.gone);
    // NotchHost.indicator: a failure first, then what needs you, then done, then an update.
    const state = failed ? 'fail' : n ? 'ask' : notice === 'finished' ? 'done' : notice === 'update' ? 'update' : 'idle';
    const prev = Number(countEl.dataset.n || 0);
    if (state === 'ask' && n > prev) { countEl.classList.remove('bump'); void countEl.offsetWidth; countEl.classList.add('bump'); }
    countEl.dataset.n = n;
    // The closed notch says how many, whatever the state: the mark and the number, in the state's colour.
    const c = counts(), ear = { fail: ['failed', c.fail], ask: ['needs-you', c.need], done: ['finished', c.fin], update: ['working', c.work] }[state];
    if (ear) setHTML(countEl, stateMark(ear[0]) + ear[1]);
    island.dataset.state = state;
    const who = state === 'fail' ? 'error' : state === 'idle' ? 'ask' : state;
    if (wingArt.firstElementChild.getAttribute('r') !== who) wingArt.firstElementChild.outerHTML = mark(who);
    if (state === 'idle') { island.classList.remove('peeking'); setOpen(false); }
    wings.setAttribute('aria-disabled', String(state === 'idle'));
    wings.setAttribute('aria-label', {
      fail: `Claude Code, ${c.fail} failed`, ask: `Claude Code, ${n} waiting`, done: `Claude Code, ${c.fin} finished`,
      update: `Claude Code replied, ${c.work} still working`, idle: 'Claude Code, nothing waiting' }[state]);
    reqsEl.querySelectorAll('.group').forEach(g => {
      const c = g.querySelectorAll('.slot').length;
      g.querySelector('.n').textContent = c > 1 ? `(${c})` : '';
    });
    renderStrip();
    checkOverflow();
    renderMenu();
  }

  function mount(el, host) {
    if (!reduce) el.classList.add('enter');
    host.appendChild(el);
    if (!reduce) requestAnimationFrame(() => requestAnimationFrame(() => el.classList.remove('enter')));
  }

  // An arrival (open core after #83, IslandMode.band): the band beside the camera says the status words at once, the
  // resting drawing and pill are gone, and the row under it (PeekRow) brings the one drawing: the row's own, then
  // "project · what" and one line of it. Then the list opens, as it does on hover.
  function showPeek(p) {
    if (island.classList.contains('open')) return;
    peekEl.innerHTML = `<span class="rm">${mark(p.slot)}</span><div><div class="pk-t">${esc(p.title)}</div><div class="pk-b${p.code ? ' pk-mono' : ''}">${p.html ? p.body : esc(p.body)}</div></div>`;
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
    if (it.kind === 'alert') { if (shows(slot)) mount(slot, alertsEl); }
    else {
      let g = [...reqsEl.children].find(x => x.dataset.project === it.project);
      if (!g) {
        g = document.createElement('div');
        g.className = 'group'; g.dataset.project = it.project;
        g.innerHTML = `<div class="proj" data-mark="${D.onGitHub(it.project) ? 'repo' : 'folder'}">${projMark(it.project)}${esc(it.project)} <span class="n"></span></div>`;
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
    if (quiet || !shows(slot)) return;
    const own = it.id && D.requests[it.id] ? D.artOf(it.id) : 'ask';   // the drawing its card has (RowMark)
    showPeek(it.kind === 'alert' ? { slot: it.fail ? (it.notice ? D.noticeArt({ kind: 'failed', session: it.project }) : 'error') : 'ask', title: it.project, body: it.headline }
      : it.kind === 'form' ? { slot: own, title: `${it.project} · ${it.server}`, body: it.message }
      : it.kind === 'question' ? { slot: 'question', title: `${it.project} · Claude Code asks`, body: it.question }
      : { slot: own, title: `${it.project} · ${it.title}`, body: it.headline, code: true, html: true });
    if (paused()) say(`New in the notch: ${it.kind === 'alert' ? it.headline : (it.title || it.server || 'Claude Code asks')} in ${it.project}`);
    if (queue.length === 1) scheduleAuto();
  }

  // An update's working agents, one row each under its blue line (SubagentRows): `↳ 🤖 type  task  ✻ 2m`.
  // One that ended its turn and waits says so where the others have the mark ("waiting on 1 shell"). The ages stand in a column as wide as "59m".
  // `ago` is how long the agent has been at it when the update arrives; the time counts on from there.
  // After the agents, each background task the update waits on (a shell Claude Code left running): `↳ >_ Bash  what for  ✻ 1m`,
  // with the pixel terminal where an agent has the robot (TerminalGlyph).
  const termpx = '<svg class="robot" viewBox="0 0 9 6" aria-hidden="true"><use href="#i-termpx"/></svg>';
  const agentRows = n => !((n.agents || []).length + (n.tasks || []).length) ? '' : '<div class="ag-rows">' + (n.agents || []).map(([type, task, ago, waits]) =>
    `<div class="ag-row" data-t0="${Date.now() - (ago || 0) * 1000}" title="Subagent ${esc(type)}: ${esc(task)}, ${waits || 'working'}">${turn}${robot}<b>${esc(type)}</b><span class="ag-task">${esc(task)}</span><span class="sp"></span>${waits ? `<span class="ag-wait">${esc(waits)}</span>` : stateMark('working')}<span class="age" data-age></span></div>`).join('')
    + (n.tasks || []).map(([name, what, ago, command]) =>
    `<div class="ag-row" data-t0="${Date.now() - (ago || 0) * 1000}" title="Background ${esc(name)}: ${esc(what)}&#10;$ ${esc(command)}">${turn}${termpx}<b>${esc(name)}</b><span class="ag-task">${esc(what)}</span><span class="sp"></span>${stateMark('working')}<span class="age" data-age></span></div>`).join('') + '</div>';

  // The strip beside the camera while the notch is open (StatusStrip): up to two of needs you, failed, working,
  // finished, the most urgent first, left of the camera; the second right of it. Working counts the agents and
  // background tasks of the updates, so "3 working" matches the blue lines.
  // Set only when it changes: a mark that plays once does not start again for nothing.
  const setHTML = (el, html) => { if (el._html !== html) { el._html = html; el.innerHTML = html; } };
  const STATE = { need: 'needs-you', fail: 'failed', work: 'working', fin: 'finished' };
  const STRIP = [['need', n => n === 1 ? '1 needs you' : `${n} need you`], ['fail', n => `${n} failed`], ['work', n => `${n} working`], ['fin', n => `${n} finished`]];
  function counts() {
    const live = waiting().filter(sl => !sl.dataset.gone), notes = notesHere();
    return { need: live.filter(sl => !(sl._it && sl._it.fail)).length, fail: live.filter(sl => sl._it && sl._it.fail).length,
      work: notes.filter(n => n.kind === 'update').reduce((a, n) => a + Math.max(1, (n.agents || []).length + (n.tasks || []).length), 0), fin: notes.filter(n => n.kind === 'finished').length };
  }
  function renderStrip() {
    const c = counts(), items = STRIP.filter(([k]) => c[k] > 0).slice(0, 2);
    setHTML(stripEl, items.map(([k, f]) => `<span class="st st-${k}">${stateMark(STATE[k])}${f(c[k])}</span>`).join(''));
    stripEl.classList.toggle('two', items.length > 1);
    // An arrival's preview is as wide as its words need (StatusStrip.minWidth): the camera is in the middle, so both
    // sides get the room of the wider label.
    island.style.setProperty('--lw', Math.max(0, ...[...stripEl.children].map(e => e.offsetWidth)) + 'px');
  }

  // Finished sessions of this host, as FinishedSection shows them. `fresh` is the one that has just finished.
  function showFinished(fresh) {
    const all = notesHere(), list = all.filter(n => n.kind === 'finished'), ups = all.filter(n => n.kind === 'update');
    notice = list.length ? 'finished' : ups.length ? 'update' : null;
    const clearBtn = '<span class="sp"></span><button type="button" class="a a-quiet a-clear" data-act="clear">Clear</button>';
    // "Updates · still working": Claude Code replied, background agents or tasks go on. Blue, nothing to do.
    const upRows = !ups.length ? '' : `<div class="fin-h upd"><span class="hd">${stateMark('working')}Updates<small>still working</small></span>${clearBtn}</div>`
      + ups.map(n => { const se = D.sessions[n.session], t = terms[n.session]; return `<div class="slot" data-fin="${n.id}" data-project="${n.session}" data-t0="${Date.now()}"><div class="inner"><div class="fin-row">${mark(D.noticeArt(n), 'row')}
        <div class="al-main"><div class="req-h"><span class="pj">${projMark(n.session)}</span><b>${esc(n.project)}</b>${SRC}${chip(se.branch, 'i-branch')}${chip(se.sid, 'i-terminal')}<span class="sp"></span>${appBtn(t ? t.app : se.app)}<span class="age" data-age>now</span></div>
        <div class="upd-hl">${esc(n.line)}</div>${agentRows(n)}${n.reply ? `<div class="req-sub">${esc(n.reply)}</div>` : ''}</div>
        <button type="button" class="x" data-act="dismiss" aria-label="Dismiss">${ic('i-x')}</button></div></div></div>`; }).join('');
    finEl.innerHTML = upRows + (!list.length ? '' : `<div class="fin-h"><span class="hd">${stateMark('finished')}Finished<small>nothing to do</small></span>${ups.length ? '' : clearBtn}</div>`
      + list.map(n => { const se = D.sessions[n.session], t = terms[n.session]; return `<div class="slot" data-fin="${n.id}" data-project="${n.session}" data-t0="${Date.now()}"><div class="inner"><div class="fin-row">${mark(D.noticeArt(n), 'row')}
        <div class="al-main"><div class="req-h"><span class="pj">${projMark(n.session)}</span><b>${esc(n.project)}</b>${SRC}${chip(se.branch, 'i-branch')}${chip(se.sid, 'i-terminal')}<span class="sp"></span>${appBtn(t ? t.app : se.app)}<span class="age" data-age>now</span></div>
        <div class="req-sub">${esc(n.text)}</div></div>
        <button type="button" class="x" data-act="dismiss" aria-label="Dismiss">${ic('i-x')}</button></div></div></div>`; }).join(''));
    update();
    if (!fresh || !menu.kinds[fresh.kind]) return;
    showPeek(fresh.kind === 'update' ? { slot: D.noticeArt(fresh), title: `${fresh.project} · Update`, body: fresh.line } : { slot: D.noticeArt(fresh), title: `${fresh.project} · Done`, body: fresh.text });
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
    if (!waiting().length) {
      if (!hovered && !focused && !reduce) setOpen(false);
    }
    scheduleAuto();
  }

  function clearFinished() {
    const hadFocus = finEl.contains(document.activeElement);
    notesHere().filter(n => n.kind !== 'failed').forEach(n => D.dismiss(n.id, 'notch'));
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
    if (waiting().length && !headless()) tuckT = setTimeout(() => { if (waiting().length && !island.classList.contains('open')) setOpen(true); }, 900);
  }

  let statusKeep = 0;
  function renderStatus() {
    if (Date.now() < statusKeep) return;
    pauseBtn.querySelector('span').textContent = userPaused ? 'Play' : 'Pause';
    pauseBtn.querySelector('use').setAttribute('href', userPaused ? '#i-play' : '#i-pause');
    pauseBtn.hidden = reduce;
    statusEl.textContent = menu.paused ? 'Paused from the menu: the real app would now ask in the terminal. Turn Pause off to go on.'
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
      el.textContent = s < 3 ? 'now' : s < 60 ? `${s}s` : s < 3600 ? `${Math.floor(s / 60)}m` : `${Math.floor(s / 3600)}h`;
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

  function showAlways(b, open) {
    const el = document.getElementById(b.getAttribute('aria-controls'));
    b.setAttribute('aria-expanded', String(open));
    b.title = open ? 'Close without allowing anything' : 'Choose what Claude may do without asking again';
    el.hidden = !open;
    checkOverflow();
    // The list scrolls just enough to show what opened (RevealInList).
    const past = el.getBoundingClientRect().bottom + 30 - panel.getBoundingClientRect().bottom;
    if (open && past > 0) panel.scrollBy({ top: past, behavior: reduce ? 'auto' : 'smooth' });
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
    if (slot) slot._how = { allow: 'allow', grant: 'always', deny: 'deny', submit: 'submit', term: 'allow', decline: 'deny', cancel: 'deny' }[b.dataset.act] || slot._how;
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
      case 'always': {
        // Opens or closes the choices; grants nothing. One card shows them at a time.
        const open = b.getAttribute('aria-expanded') !== 'true';
        panel.querySelectorAll('[data-act=always][aria-expanded=true]').forEach(o => showAlways(o, false));
        showAlways(b, open);
        if (e.isTrusted) narrate(open ? 'Always shows what it would allow. Nothing is allowed until you choose.' : 'Closed without allowing anything.');
        break;
      }
      case 'grant': if (fresh) tAnswer(term, td.yes);
        resolve(slot, b.dataset.scope === 'session' ? `Allowed for this session: ${it.always.gives.map(g => `“${g.title}”`).join(' and ')}. Claude Code won’t ask again until it ends.`
          : `Allowed for this project: ${it.always.gives.map(g => `“${g.title}”`).join(' and ')}. Claude Code won’t ask again in it.`); break;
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
    if (!waiting().length && !notice) setOpen(false);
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
  // Item for item as StatusMenu.items(for:); Projects and Show in the Notch are further down. Toggles keep the menu open here so the checkmark is seen to flip.
  const mbBtn = $('#mb-btn'), mbMenu = $('#mb-menu');
  const SOUNDS = ['Tink', 'Pop', 'Chime', 'Drop', 'HUD', 'Power Up'];
  let winkT = 0, checkT = 0;

  // The activity grid (activity.js). One element for the menu's whole life: its Daily / Weekly / Cumulative stays chosen.
  const activity = window.UnibrowActivity('menu');

  // The place by its name, as ScreenCutout.placeName: a drawn notch is a notch too.
  const place = () => D.host.device === 'island' ? 'Island' : 'Notch';

  // "Show in the Notch" (NoticeFilterRow): a capsule per kind in the notch's own colour and words. The last kind that is
  // on stays on, and a click on it says so where the note about requests is.
  const KINDS = [['needs', 'Needs input', 'A background agent waits for your input.'], ['failed', 'Failed', 'A session stopped on an error.'],
    ['update', 'Updates', 'Claude Code replied, and its agents or tasks still work.'], ['finished', 'Finished', 'A session finished its turn. Nothing to do.']];
  let lastKindT = 0;
  const kindsHTML = () => `<div class="mi-n" role="group" aria-label="Show in the ${place()}"><div class="mi-nt"><span>Show in the ${place()}</span>${
    lastKindT ? '<b>One kind stays on</b>' : '<small>Requests always show</small>'}</div><div class="mi-nc">${
    KINDS.map(([k, title, help]) => `<button type="button" class="nc nc-${k}" role="menuitemcheckbox" aria-checked="${menu.kinds[k]}" data-k="kind:${k}" title="${esc(help)}" tabindex="-1"><i aria-hidden="true"><svg viewBox="0 0 10 10"><path d="M2.4 5.2 4.3 7.1 7.7 3.2"/></svg></i>${title}</button>`).join('')}</div></div>`;
  function toggleKind(k) {
    clearTimeout(lastKindT); lastKindT = 0;
    if (menu.kinds[k] && Object.values(menu.kinds).filter(Boolean).length === 1) {
      lastKindT = setTimeout(() => { lastKindT = 0; renderMenu(); }, 4000);
      say('One kind stays on');
      return renderMenu();
    }
    menu.kinds[k] = !menu.kinds[k];
    // Alerts leave the list or come back to their place in it; updates and finished rows are drawn again.
    queue.filter(sl => sl._it.kind === 'alert' && !sl.dataset.gone).forEach(sl => { if (shows(sl)) alertsEl.append(sl); else sl.remove(); });
    showFinished();
    const title = KINDS.find(x => x[0] === k)[1], at = place().toLowerCase();
    narrate(menu.kinds[k] ? `${title}: shown in the ${at} again.` : `${title}: hidden in the ${at}. The iPhone has its own choice.`);
  }

  // Claude Code Projects (ProjectsMenu, ProjectRows): the projects of this host's Claude Code sessions, the last used first. Where the
  // screen has room it is a list beside the menu, as in the app; on a narrow or touch screen it unfolds inside the menu.
  const APPS = [['Ghostty', 'term'], ['Terminal', 'term'], ['Cursor', 'edit'], ['PyCharm', 'edit'], ['Visual Studio Code', 'edit']];
  const OTHER = 'Other App…';
  const proj = { open: false, beside: false, unfolded: null, lit: null, last: null };
  const flyEl = document.createElement('div'), tipEl = document.createElement('div');
  flyEl.className = 'mb-fly'; flyEl.id = 'mb-projects'; flyEl.hidden = true;
  flyEl.setAttribute('role', 'menu'); flyEl.setAttribute('aria-label', 'Claude Code Projects');
  tipEl.className = 'mb-tip'; tipEl.hidden = true; tipEl.setAttribute('aria-hidden', 'true');
  mbMenu.after(flyEl, tipEl);
  const hovers = matchMedia('(hover: hover) and (pointer: fine)');
  // The app chosen last comes first the next time.
  const apps = () => APPS.filter(a => a[0] === proj.last).concat(APPS.filter(a => a[0] !== proj.last));
  const fullPath = p => p.path.replace(/^~/, '/Users/you');
  const projectOf = id => D.host.projects.find(p => p.id === id);
  const APP_ICON = { term: '<path d="M4.600 6.200 7.400 8.500 4.600 10.800M9 11.200h3.400"/>', edit: '<path d="M6.800 5.600 3.900 8.500l2.900 2.900M10.200 5.600l2.900 2.900-2.900 2.900"/>' };
  const tile = kind => `<svg class="pl-app pl-${kind}" viewBox="0 0 17 17" aria-hidden="true"><rect x=".5" y=".5" width="16" height="16" rx="4"/>${APP_ICON[kind]}</svg>`;
  const line = (k, icon, text, attrs, after = '') => `<button type="button" class="pl${k === proj.lit ? ' on' : ''}${k.startsWith('project:') ? '' : ' pl-in'}" role="menuitem" tabindex="-1" data-k="${k}" ${attrs}>${icon}<span>${esc(text)}</span>${after}</button>`;
  const projectIcon = p => { const hub = repoMark() === 'github'; return p.forge ? `<svg class="icon ${hub ? 'pl-hub' : ''}" aria-hidden="true"><use href="#${hub ? 'i-github' : 'i-repo'}"/></svg>` : ic('i-folder'); };
  const OTHER_ICON = '<svg class="pl-app pl-other" viewBox="0 0 17 17" aria-hidden="true"><circle cx="8.5" cy="8.5" r="6.500"/><path d="M5.600 8.500h.01M8.500 8.500h.01M11.400 8.500h.01"/></svg>';
  const projectLines = () => D.host.projects.map(p => {
    const open = p.id === proj.unfolded;
    return line('project:' + p.id, projectIcon(p), p.id, `aria-expanded="${open}" aria-label="${esc(p.id)}, ${p.forge ? 'repository' : 'folder'}, ${esc(fullPath(p))}"`, ic('i-chevron', 'pl-c'))
      + (open ? `<div class="pl-apps" role="group" aria-label="Open ${esc(p.id)} in"><p class="pl-path" aria-hidden="true">${fullPath(p).split(/(?<=\/)/).map(x => `<span>${esc(x)}</span>`).join('<wbr>')}</p>${
        apps().map(([name, kind]) => line('app:' + name, tile(kind), name, `aria-label="Open in ${name}"`)).join('')
        + line('app:' + OTHER, OTHER_ICON, OTHER, '')}</div>` : '');
  }).join('');
  const projectsHTML = () => `<button type="button" class="mi mi-sub${proj.open && proj.beside ? ' lit' : ''}" role="menuitem" aria-haspopup="menu" aria-expanded="${proj.open}" data-k="projects" tabindex="-1">${sym('folder')}Claude Code Projects${ic('i-chevron', proj.open && !proj.beside ? 'pl-c open' : 'pl-c')}</button>`
    + (proj.open && !proj.beside ? `<div class="mi-p" role="group" aria-label="Claude Code Projects">${projectLines()}</div>` : '');
  // What the tip beside the list says about a line (ProjectChoice.help).
  function tipFor(k) {
    if (k.startsWith('project:')) return fullPath(projectOf(k.slice(8)));
    const app = k.slice(4), kind = (APPS.find(a => a[0] === app) || [])[1];
    return !kind ? 'Choose any app. It stays in the list.' : kind === 'term' ? `Starts Claude Code there in ${app}.` : `Opens the project in ${app}. Start Claude Code in its terminal.`;
  }
  const lineEl = k => k && (proj.beside ? flyEl : mbMenu).querySelector(`.pl[data-k="${k}"]`);
  // Offsets, not client rects: the drawn screen may still be opening in perspective.
  const topOf = el => { let y = 0; for (let n = el; n && n !== stage; n = n.offsetParent) y += n.offsetTop - n.scrollTop; return y + el.scrollTop; };
  let tipT = 0;
  function light(k) {
    if (proj.lit === k) return;
    proj.lit = k;
    document.querySelectorAll('#stage .pl.on').forEach(x => x.classList.remove('on'));
    lineEl(k)?.classList.add('on');
    clearTimeout(tipT);
    if (!k) { tipEl.hidden = true; return; }
    // The pointer rests on the first line for a moment; from then on the tip follows it at once (MenuTip).
    if (tipEl.hidden) tipT = setTimeout(placeTip, 450); else placeTip();
  }
  function placeTip() {
    const el = lineEl(proj.lit), list = proj.beside ? flyEl : mbMenu, room = list.offsetLeft - 14;
    // Inside the menu an unfolded project has its path on the line under it: no tip says it twice.
    const said = !proj.beside && proj.lit === 'project:' + proj.unfolded;
    if (!proj.open || !el || said || room < 130) { tipEl.hidden = true; return; }
    tipEl.textContent = tipFor(proj.lit);
    tipEl.style.width = ''; tipEl.style.maxWidth = room + 'px';
    tipEl.hidden = false;
    // Text that wraps leaves its box too wide: as wide as its longest line.
    const text = document.createRange(); text.selectNodeContents(tipEl);
    if (tipEl.offsetWidth >= room) tipEl.style.width = Math.ceil(Math.max(...[...text.getClientRects()].map(x => x.width))) + 17 + 'px';
    const y = topOf(el) + el.offsetHeight / 2 - tipEl.offsetHeight / 2;
    tipEl.style.left = list.offsetLeft - 8 - tipEl.offsetWidth + 'px';
    tipEl.style.top = Math.min(Math.max(y, 4), stage.clientHeight - tipEl.offsetHeight - 4) + 'px';
  }
  // The edge past which the list goes on fades out.
  const fadeFly = () => { flyEl.classList.toggle('above', flyEl.scrollTop > 1); flyEl.classList.toggle('below', flyEl.scrollTop + flyEl.clientHeight < flyEl.scrollHeight - 1); };
  function placeFly() {
    if (!proj.open || !proj.beside) return;
    const row = mbMenu.querySelector('[data-k=projects]');
    flyEl.style.left = mbMenu.offsetLeft - 4 - flyEl.offsetWidth + 'px';
    // Level with the menu's line, and never past the bottom of the screen.
    flyEl.style.top = Math.max(mbMenu.offsetTop, Math.min(topOf(row) - 5, stage.clientHeight - flyEl.offsetHeight - 8)) + 'px';
    fadeFly();
  }
  function renderProjects() {
    if (!proj.beside) return renderMenu();
    const key = flyEl.contains(document.activeElement) ? document.activeElement.dataset.k : null, at = flyEl.scrollTop;
    flyEl.innerHTML = projectLines();
    flyEl.scrollTop = at;
    if (key) lineEl(key)?.focus({ preventScroll: true });
    placeFly();
  }
  // The menu is not built anew when the list beside it opens or closes: a click on another line may be under way.
  function drawRow() {
    if (!proj.beside) return renderMenu();
    const row = mbMenu.querySelector('[data-k=projects]');
    if (row) { row.setAttribute('aria-expanded', String(proj.open)); row.classList.toggle('lit', proj.open); }
  }
  function openProjects(focusFirst) {
    closeSettings();
    if (!proj.open) {
      proj.open = true; proj.unfolded = proj.lit = null;
      proj.beside = hovers.matches && mbMenu.offsetLeft >= 380;
      flyEl.hidden = !proj.beside;
      drawRow();
      if (proj.beside) renderProjects();
    }
    if (focusFirst) (proj.beside ? flyEl : mbMenu).querySelector('.pl')?.focus();
  }
  function closeProjects(refocus) {
    clearTimeout(flyT); clearTimeout(tipT);
    if (!proj.open) return;
    const had = flyEl.contains(document.activeElement);
    proj.open = false; proj.unfolded = proj.lit = null;
    flyEl.hidden = tipEl.hidden = true;
    drawRow();
    if (refocus || had) mbMenu.querySelector('[data-k=projects]')?.focus();
  }
  // One project at a time. Its apps come into view, and the project stays on the screen with them.
  function unfold(id) {
    proj.unfolded = proj.unfolded === id ? null : id;
    renderProjects();
    if (!tipEl.hidden) placeTip();
    if (!proj.unfolded) return;
    const box = proj.beside ? flyEl : mbMenu, first = lineEl('project:' + id), last = lineEl('app:' + OTHER);
    const top = topOf(first) - topOf(box), end = topOf(last) + last.offsetHeight - topOf(box);
    const by = Math.min(Math.max(0, end - box.clientHeight + 8), top - 6);
    if (by > 0) box.scrollBy({ top: by, behavior: reduce ? 'auto' : 'smooth' });
  }
  function openIn(app) {
    const p = projectOf(proj.unfolded), kind = (APPS.find(a => a[0] === app) || [])[1];
    closeMenu(true);
    if (kind) proj.last = app;
    narrate(opened(p, app, kind));
  }
  const opened = (p, app, kind) => !kind ? `In the app, you choose any app to open ${p.id} in. It stays in the list.`
    : kind === 'term' ? `In the app, ${app} opens in ${fullPath(p)} with claude running.`
    : `In the app, ${app} opens ${p.id}. Start Claude Code in its terminal.`;

  // Settings (SettingsMenu, SettingsPanel): one panel with everything there is to choose, in five groups. Beside the menu where
  // there is room, inside it elsewhere. A click changes it at once, and the menu stays open.
  const st = { open: false, beside: false, wide: 374 };
  const setEl = document.createElement('div');
  setEl.className = 'mb-fly mb-set'; setEl.id = 'mb-settings'; setEl.hidden = true;
  setEl.setAttribute('role', 'menu'); setEl.setAttribute('aria-label', 'Settings');
  flyEl.after(setEl);
  const tickSvg = '<svg viewBox="0 0 10 10" aria-hidden="true"><path d="M1.6 5.4 4 7.8 8.4 2.4"/></svg>';
  const capsule = (key, title, on, off) => `<button type="button" class="cap" role="menuitemradio" aria-checked="${on}" data-k="${key}" tabindex="-1"${off ? ' aria-disabled="true"' : ''}>${tickSvg}${title}</button>`;
  const switchHTML = (k, title, note) => `<button type="button" class="set-sw" role="menuitemcheckbox" aria-checked="${menu[k]}" aria-label="${title}" data-k="${k}" tabindex="-1"><span>${title}${note ? `<small>${note}</small>` : ''}</span><i aria-hidden="true"></i></button>`;
  const soundsHTML = () => `<div class="mi-nc${menu.playSound ? '' : ' off'}" role="group" aria-label="Sound">${SOUNDS.map(s => capsule('sound:' + s, s, s === menu.sound, !menu.playSound)).join('')}</div>`;
  const markRows = () => Marks.STATES.map(([s, name]) => `<div class="mk" role="group" aria-label="${name}"><p aria-hidden="true"><b>${name}</b><span data-mark-name="${s}">${Marks.chosen(s).n}</span></p>${
    Marks.all(s).map(m => { const on = Marks.chosen(s) === m; return `<button type="button" class="mk-c mk-${s}" role="menuitemradio" aria-checked="${on}" aria-label="${m.n}" data-k="mark:${s}:${m.k}" data-choice="${s}:${m.k}" tabindex="-1"><ub-mark s="${s}" k="${m.k}"${on ? '' : ' rest'}></ub-mark></button>`; }).join('')}</div>`).join('');
  const rule = '<div class="mi-sep" role="separator"></div>';
  const panelHTML = () => `<div class="sg">${switchHTML('paused', 'Pause', 'Claude Code asks in the terminal')}</div>
    <div class="sg">${switchHTML('playSound', 'Play Sound', 'When Claude Code needs you')}${soundsHTML()}</div>
    <div class="sg">${kindsHTML()}${rule}${lookHTML()}</div>
    <div class="sg" data-marks><div class="sg-t"><span>Marks</span><button type="button" data-k="marks-default" aria-label="Use Default Marks" tabindex="-1"${Marks.isDefault() ? ' aria-disabled="true"' : ''}>Use Defaults</button></div>${markRows()}</div>
    <div class="sg">${switchHTML('windowFocus', 'Exact Window Focus', "Raises the session's own window")}${rule}${switchHTML('launchAtLogin', 'Launch at Login')}</div>`;
  // The symbol before every line (StatusMenu.symbol): our own line drawings, one weight, in the column under the headers.
  const SYM = {
    phone: '<rect x="4.7" y="1.7" width="6.6" height="12.6" rx="1.7"/><path d="M7.2 3.800h1.6"/>',
    talk: '<path d="M10.6 5.600V4a1.6 1.6 0 0 0-1.6-1.600H3A1.6 1.6 0 0 0 1.4 4v3.400A1.6 1.6 0 0 0 3 9v2l1.8-1.7"/><path d="M8.4 5.800H13a1.6 1.6 0 0 1 1.6 1.600v2.800a1.6 1.6 0 0 1-1.6 1.600v1.800l-2-1.800H8.400a1.6 1.6 0 0 1-1.6-1.600V7.400a1.6 1.6 0 0 1 1.6-1.600Z"/>',
    pause: '<circle cx="8" cy="8" r="5.9"/><path d="M6.5 6v4M9.5 6v4"/>',
    unphone: '<path d="M4.7 5.200v7.400a1.7 1.7 0 0 0 1.7 1.700h3.200a1.7 1.7 0 0 0 1.6-1.200M11.3 10V3.400a1.7 1.7 0 0 0-1.7-1.700H6.400a1.7 1.7 0 0 0-1.2.500M3 2.800l10 10.6"/>',
    redo: '<path d="M13 8.600A5.1 5.1 0 1 1 8.6 3.500M6.9 1.400l2.3 2.1-2.2 2.2"/>',
    check: '<circle cx="8" cy="8" r="5.9"/><path d="m5.5 8.3 1.8 1.8 3.3-4"/>',
    bell: '<path d="M9.2 2.700A4 4 0 0 0 4 6.500c0 3.3-1.3 4.4-1.3 5.100h10.600c0-.5-.9-1.2-1.2-3M6.6 13.700a1.5 1.5 0 0 0 2.8 0"/><circle cx="12" cy="4.2" r="1.6" fill="currentColor"/>',
    plug: '<path d="M1.5 8h3M4.5 8c0-2.3 1.4-3.6 3.6-3.600h1.700v7.200H8.100C5.9 11.6 4.5 10.3 4.5 8ZM9.8 6.200h4M9.8 9.800h4"/>',
    folder: '<path d="M1.8 11.600V4.400a1.3 1.3 0 0 1 1.3-1.300h2.800l1.4 1.500h5.600a1.3 1.3 0 0 1 1.3 1.300v5.700a1.3 1.3 0 0 1-1.3 1.300H3.100a1.3 1.3 0 0 1-1.3-1.300ZM1.8 6.900h12.4"/>',
    gear: '<path d="M6.7 3.3L6.9 1.6L9.1 1.6L9.3 3.3L10.4 3.7L11.8 2.7L13.3 4.2L12.3 5.6L12.7 6.7L14.4 6.9L14.4 9.1L12.7 9.3L12.3 10.4L13.3 11.8L11.8 13.3L10.4 12.3L9.3 12.7L9.1 14.4L6.9 14.4L6.7 12.7L5.6 12.3L4.2 13.3L2.7 11.8L3.7 10.4L3.3 9.3L1.6 9.1L1.6 6.9L3.3 6.7L3.7 5.6L2.7 4.2L4.2 2.7L5.6 3.7Z"/><circle cx="8" cy="8" r="2"/>',
    trash: '<path d="M2.6 4.200h10.800M6 4.200V2.900a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v1.300M3.7 4.200l.6 8.600a1.3 1.3 0 0 0 1.3 1.200h4.800a1.3 1.3 0 0 0 1.3-1.200l.6-8.600M6.6 6.800l.2 4.600M9.4 6.800l-.2 4.6"/>',
    tag: '<path d="M8.6 2h4.200A1.2 1.2 0 0 1 14 3.200v4.200a1.3 1.3 0 0 1-.4.900l-5.2 5.200a1.3 1.3 0 0 1-1.8 0L2.5 9.400a1.3 1.3 0 0 1 0-1.800l5.2-5.200a1.3 1.3 0 0 1 .9-.400Z"/><circle cx="11.2" cy="4.8" r=".7" fill="currentColor"/>',
    update: '<path d="M2.9 6.700a5.3 5.3 0 0 1 9.7-1.300M13.1 9.300a5.3 5.3 0 0 1-9.7 1.300M12.9 2.700v2.900H10M3.1 13.300v-2.900H6"/>',
    info: '<circle cx="8" cy="8" r="5.9"/><path d="M7.1 7.500H8.200v3.300M6.9 10.900h2.6"/><circle cx="8" cy="5.2" r=".5" fill="currentColor"/>',
    power: '<path d="M8 1.700v5.600M5 3.400a5.5 5.5 0 1 0 6 0"/>',
  };
  const sym = k => `<svg class="sym" viewBox="0 0 16 16" aria-hidden="true">${SYM[k]}</svg>`;

  // The section "Your projects, one menu away": a film and nothing to press. A drawn pointer goes to a project in the menu's list
  // and presses it, its apps unfold, the pointer goes to an app and presses it, and the window grows out of that line and works.
  // Then the red button, and the next project. Each `yield` is how long the picture stays; the last step leads into the first.
  const shelf = document.getElementById('shelf');
  if (shelf) {
    const part = q => shelf.querySelector(q), host = D.hosts[0];
    const list = part('.pj-list'), win = part('.pj-win'), body = part('.pj-b'), front = part('.pj-front'), arrow = part('.pj-cur'), steps = [...shelf.querySelectorAll('.pj-steps li')];
    const row = (cls, k, icon, text, after = '') => `<span class="pl ${cls}" data-k="${k}">${icon}<span>${esc(text)}</span>${after}</span>`;
    list.innerHTML = host.projects.map(p => `<div class="pj-p" data-p="${p.id}">${row('', p.id, projectIcon(p), p.id, ic('i-chevron', 'pl-c'))}<div class="pj-a"><div>${
      APPS.map(([name, kind]) => row('pl-in', `${p.id}/${name}`, tile(kind), name)).join('') + row('pl-in', `${p.id}/`, OTHER_ICON, OTHER)}</div></div></div>`).join('');
    const rows = [...list.querySelectorAll('.pl')], at = k => rows.find(e => e.dataset.k === k);

    // ----- What is drawn
    const step = (n, text) => { steps.forEach((e, i) => e.classList.toggle('on', i === n - 1)); steps[2].lastElementChild.innerHTML = text || 'It opens there'; };
    const unfold = id => list.querySelectorAll('.pj-p').forEach(e => e.classList.toggle('unfolded', e.dataset.p === id));
    const light = row => rows.forEach(e => e.classList.toggle('on', e === row));
    const add = (cls, text) => { const s = document.createElement('span'); s.className = cls + (reduce ? '' : ' new'); s.textContent = text; body.querySelector('.tl').append(s); return s; };
    const SPIN = '<span class="spin"><i>·<br>✢<br>✳<br>✶<br>✻<br>✽<br>✻<br>✶<br>✳<br>✢</i></span><span class="tw"></span> <span class="tm"></span>';
    const status = (word, time) => { const s = body.querySelector('.ts'); s.hidden = false; s.classList.toggle('end', !time); s.querySelector('.tw').textContent = word; s.querySelector('.tm').textContent = time ? `(${time}s · esc to interrupt)` : ''; };

    // ----- The drawn pointer: one frame loop, only while it travels. The line under its tip is the lit one, also on the way.
    let x = 0, y = 0, raf = 0;
    const put = () => { arrow.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px)`; };
    const boxIn = e => { const a = shelf.getBoundingClientRect(), b = e.getBoundingClientRect(); return { e, l: b.left - a.left, t: b.top - a.top, r: b.right - a.left, b: b.bottom - a.top }; };
    const holds = b => x >= b.l && x <= b.r && y >= b.t && y < b.b;
    function travel(tx, ty) {
      const x0 = x, y0 = y, far = Math.hypot(tx - x0, ty - y0), ms = Math.min(1000, 380 + far * 1.5), bow = Math.min(16, far * .06), t0 = performance.now();
      const lines = rows.map(boxIn).filter(b => b.b - b.t > 12 && (b.e.matches('.pj-p > .pl') || b.e.closest('.unfolded'))), cover = win.classList.contains('open') && boxIn(win);
      cancelAnimationFrame(raf);
      const frame = now => {
        const t = Math.min(1, Math.max(0, (now - t0) / ms)), e = t < .5 ? 4 * t * t * t : 1 - (2 - 2 * t) ** 3 / 2;
        x = x0 + (tx - x0) * e + Math.sin(Math.PI * e) * bow; y = y0 + (ty - y0) * e; put();
        light(cover && holds(cover) ? null : lines.find(holds)?.e);
        raf = t < 1 ? requestAnimationFrame(frame) : 0;
      };
      raf = requestAnimationFrame(frame);
      return ms;
    }
    const toRow = (k, part) => { const b = boxIn(at(k)); return travel(b.l + (b.r - b.l) * part, (b.t + b.b) / 2); };
    const redAt = () => { const b = boxIn(win); return [b.l + 18, b.t + 17]; };
    const press = on => { arrow.classList.remove('tap'); void arrow.offsetWidth; arrow.classList.add('tap'); if (on) { const e = at(on); e.classList.add('press'); setTimeout(() => e.classList.remove('press'), 260); } };

    // ----- The two windows: what happens in them and how long each picture stays
    function* terminal() {
      const s = host.sessions['payments-api']; let line;
      body.innerHTML = `<div class="tl"></div><span class="ts" hidden>${SPIN}</span>`; add('me', `${s.path} $ claude`); yield 800;
      add('hd gap', '✻ Claude Code'); yield 650;
      line = add('me gap typing', '> '); yield 350;
      for (const c of s.prompt) { line.textContent += c; yield 30; }
      yield 300; line.classList.remove('typing'); status('Brewing…', 1); yield 900;
      let t = 2; for (const f of s.feed.slice(0, 3)) { add('hl', f); status('Brewing…', t++); yield 1100; }
      add('good', '  ⎿ 14 tests pass'); status('Brewing…', t); yield 900;
      status(`Brewed for ${t + 1}s`); yield 2600;
    }
    // The app opens the project in the editor and nothing more: Claude Code does not start there by itself.
    function* editor() {
      const files = [['src/', 0], ['charts/', 1], ['Legend.tsx', 2], ['LineChart.tsx', 2], ['public/', 0], ['package.json', 0]];
      const code = ['function Legend(p) {', '  return (', '    <ul id="legend">', '      {p.rows}', '    </ul>', '  );', '}'];
      const ink = l => esc(l).replace(/(&quot;.*?&quot;)|\b(function|return)\b/g, (m, q) => `<i class="${q ? 's' : 'k'}">${m}</i>`);
      body.innerHTML = `<div class="ed"><div class="ed-f">${files.map(([f, n]) => `<span style="--in:${n}">${f}</span>`).join('')}</div><pre class="ed-c"></pre></div>`; yield 1100;
      body.querySelectorAll('.ed-f span')[2].classList.add('on'); body.querySelector('.ed-c').innerHTML = `<b>Legend.tsx</b>\n${code.map(ink).join('\n')}<u></u>`; yield 4200;
    }
    const SCENES = [['payments-api', 'Ghostty', 'payments-api — claude', 'Claude Code <i>is running </i>in payments-api', terminal], ['aurora-web', 'Cursor', 'aurora-web', 'aurora-web is open in Cursor', editor]];

    function open([id, app, title, text]) {
      body.className = 'pj-b'; part('.pj-t').textContent = title; part('.wa').textContent = front.textContent = app; step(3, text);
      // Out of the pressed line. The window's place comes from offsets: closed, it is drawn a little smaller.
      const a = boxIn(win.parentElement), b = boxIn(at(`${id}/${app}`));
      win.style.transformOrigin = `${Math.round(b.l + 40 - a.l - win.offsetLeft)}px ${Math.round((b.t + b.b) / 2 - a.t - win.offsetTop)}px`;
      win.classList.add('open');
    }
    const close = () => { win.classList.remove('open'); front.textContent = 'Finder'; };
    function* film() {
      yield 500;
      for (;;) for (const s of SCENES) {
        const [id, app, , , work] = s;
        yield toRow(id, .6) + 200; press(id); yield 240; unfold(id); step(2); yield 650;
        yield toRow(`${id}/${app}`, .62) + 200; press(`${id}/${app}`); yield 240;
        open(s); yield* work();
        yield travel(...redAt()) + 200; press(); yield 240; close(); yield 450; unfold(null); step(1); yield 550;
      }
    }

    // ----- It plays while it is in view and the tab is in front, each time from step 1.
    let timer = 0, reel = null, seen = false;
    const rewind = () => { close(); unfold(null); light(null); step(1); [x, y] = redAt(); put(); };
    const next = () => { timer = setTimeout(next, reel.next().value); };
    function run() {
      const go = seen && !document.hidden; if (go === !!reel) return;
      clearTimeout(timer); cancelAnimationFrame(raf); shelf.classList.toggle('live', go); reel = null; rewind();
      if (go) { reel = film(); next(); }
    }
    if (reduce) { unfold('payments-api'); light(at('payments-api/Ghostty')); open(SCENES[0]); for (const _ of terminal()); }   // the last picture of the first scene
    else {
      let wide = shelf.clientWidth; rewind();
      new IntersectionObserver(([e]) => { if (!e.isIntersecting) seen = false; else if (e.intersectionRatio >= .5 || e.intersectionRect.height > innerHeight * .6) seen = true; run(); }, { threshold: [0, .25, .5] }).observe(shelf);
      document.addEventListener('visibilitychange', run);
      addEventListener('resize', () => { if (wide === shelf.clientWidth) return; wide = shelf.clientWidth; const s = seen; seen = false; run(); rewind(); seen = s; run(); });
    }
  }

  // "Stop switching windows" (home.css, .sw-): its film runs while it is in view.
  const art = document.querySelector('.sw-art')?.parentElement;
  if (art && !reduce) new IntersectionObserver(([e]) => art.classList.toggle('live', e.intersectionRatio >= .5), { threshold: [0, .5] }).observe(art);

  const settingsHTML = () => `<button type="button" class="mi mi-sub${st.open && st.beside ? ' lit' : ''}" role="menuitem" aria-haspopup="menu" aria-expanded="${st.open}" data-k="settings" tabindex="-1">${sym('gear')}Settings${ic('i-chevron', st.open && !st.beside ? 'pl-c open' : 'pl-c')}</button>`
    + (st.open && !st.beside ? `<div class="mi-set">${panelHTML()}</div>` : '');
  const fadeSet = () => { setEl.classList.toggle('above', setEl.scrollTop > 1); setEl.classList.toggle('below', setEl.scrollTop + setEl.clientHeight < setEl.scrollHeight - 1); };
  // Drawn again only when something else is chosen: the marks in it go on playing.
  function renderSettings() {
    if (!st.open || !st.beside) return;
    const key = setEl.contains(document.activeElement) ? document.activeElement.dataset.k : null, at = setEl.scrollTop;
    setHTML(setEl, panelHTML());
    setEl.scrollTop = at; fadeSet();
    if (key && !setEl.contains(document.activeElement)) setEl.querySelector(`[data-k="${key}"]`)?.focus({ preventScroll: true });
  }
  function drawSettingsRow() {
    if (!st.beside) return renderMenu();
    const row = mbMenu.querySelector('[data-k=settings]');
    if (row) { row.setAttribute('aria-expanded', String(st.open)); row.classList.toggle('lit', st.open); }
  }
  function placeSettings() {
    if (!st.open || !st.beside) return;
    setEl.style.left = mbMenu.offsetLeft - 4 - setEl.offsetWidth + 'px';
    setEl.style.top = Math.max(mbMenu.offsetTop, Math.min(topOf(mbMenu.querySelector('[data-k=settings]')) - 5, stage.clientHeight - setEl.offsetHeight - 8)) + 'px';
  }
  function openSettings(focusFirst) {
    closeProjects();
    if (!st.open) {
      st.open = true; st.beside = hovers.matches && mbMenu.offsetLeft >= st.wide;
      setEl.hidden = !st.beside;
      drawSettingsRow(); renderSettings(); placeSettings(); fadeSet();
      if (!st.beside) { const row = mbMenu.querySelector('[data-k=settings]'), by = topOf(row) - topOf(mbMenu) - 6; if (by > 0) mbMenu.scrollBy({ top: by, behavior: reduce ? 'auto' : 'smooth' }); }
    }
    if (focusFirst) (st.beside ? setEl : mbMenu).querySelector('[data-k=paused]')?.focus();
  }
  function closeSettings(refocus) {
    clearTimeout(setT);
    if (!st.open) return;
    const had = setEl.contains(document.activeElement);
    st.open = false; setEl.hidden = true; setHTML(setEl, '');
    drawSettingsRow();
    if (refocus || had) mbMenu.querySelector('[data-k=settings]')?.focus();
  }
  let setT = 0;
  Marks.on(s => {
    document.querySelectorAll('[data-k=marks-default]').forEach(b => { if (Marks.isDefault()) b.setAttribute('aria-disabled', 'true'); else b.removeAttribute('aria-disabled'); });
    if (menu.open) narrate(s ? `${Marks.STATES.find(x => x[0] === s)[1]}: ${Marks.chosen(s).n}.` : 'Marks: back to the defaults.');
  });

  // "Open Notch" (IslandLookRow): what the open list is made of. macOS 26 and later. Closed, it stays black, like the camera's
  // housing. The Black / Liquid Glass switch under the screen is the same choice.
  const LOOKS = [['black', 'Default'], ['smoke', 'Smoke Liquid Glass'], ['clear', 'Clear Liquid Glass']];
  const lookBox = document.getElementById('look');
  const lookHTML = () => `<div class="mi-n mi-l" role="group" aria-label="Open ${place()}"><div class="mi-nt"><span>Open ${place()}</span><small>Closed, it stays black</small></div><div class="mi-nc">${
    LOOKS.map(([k, title]) => capsule('look:' + k, title, k === menu.look)).join('')}</div></div>`;
  function setLook(k) {
    menu.look = k; island.dataset.look = k;
    document.querySelectorAll('.host-cards .ex-island').forEach(x => { x.dataset.look = k; });
    lookBox.querySelectorAll('input').forEach(i => { i.checked = (i.value === 'black') === (k === 'black'); });
    renderMenu();
  }
  lookBox.addEventListener('change', e => {
    setLook(e.target.value);
    const what = menu.look === 'black' ? 'black' : 'Liquid Glass';
    if (island.dataset.state === 'idle') return narrate(`The open ${place().toLowerCase()} is ${what} now. Nothing is waiting, so it stays closed.`);
    engagedUntil = Date.now() + 6000; setOpen(true); later(scheduleAuto, 6100);
    narrate(`The open ${place().toLowerCase()} is ${what}. Closed, it stays black.`);
  });

  function menuItems() {
    const n = queue.filter(sl => sl._it.kind !== 'alert' && !sl.dataset.gone).length;
    const status = menu.paused ? 'Paused' : n === 0 ? 'No pending approvals' : n === 1 ? '1 pending approval' : `${n} pending approvals`;
    const forPhone = Object.keys(D.state.where).filter(k => D.state.where[k] === 'phone' && D.hostOf(k) === D.host).length;
    return [
      ['header', 'Remote'], ['phone', 'iPhone 18 Pro Max'],
      ...(forPhone ? [['text', forPhone === 1 ? '1 iPhone session running' : forPhone + ' iPhone sessions running', 'talk']] : []),
      ['button', 'pauseRemote', 'Pause Remote', { sym: 'pause' }], ['button', 'unpair', 'Disconnect iPhone…', { sym: 'unphone' }], ['button', 'rebuild', 'Rebuild Index', { sym: 'redo' }], ['sep'],
      ['header', place()], ['text', status, menu.paused ? 'pause' : n ? 'bell' : 'check'], ['button', 'disconnect', 'Disconnect from Claude Code', { sym: 'plug' }],
      ['projects'], ['settings'], ['sep'],
      ['header', 'Activity'], ['activity'], ['sep'],
      ['button', 'uninstall', 'Uninstall Unibrow…', { sym: 'trash' }], ['sep'],
      ['text', 'Unibrow ' + APP_VERSION, 'tag'],
      ['button', 'update', menu.checking ? 'Checking for Updates…' : 'Check for Updates…', { off: menu.checking, sym: 'update' }],
      ['button', 'about', 'About Unibrow', { sym: 'info' }], ['button', 'quit', 'Quit Unibrow', { key: '⌘Q', sym: 'power' }],
    ];
  }

  function renderMenu() {
    if (!menu.open) return;
    const key = document.activeElement && mbMenu.contains(document.activeElement) ? document.activeElement.dataset.k : null;
    mbMenu.innerHTML = menuItems().map(([type, a, b, o = {}]) => {
      switch (type) {
        case 'header': return `<div class="mi-h" role="presentation">${esc(a)}</div>`;
        case 'text': return `<div class="mi" role="menuitem" aria-disabled="true">${b ? sym(b) : ''}${esc(a)}</div>`;
        case 'note': return `<div class="mi" role="menuitem" aria-disabled="true" aria-label="${esc(a)}, ${esc(b)}">${sym('phone')}${esc(a)}<span class="mi-badge">${esc(b)}</span></div>`;
        case 'phone': return `<div class="mi" role="menuitem" aria-disabled="true" aria-label="${esc(a)}, connected">${sym('phone')}${esc(a)}<i class="mi-on" aria-hidden="true"></i></div>`;
        case 'sep': return '<div class="mi-sep" role="separator"></div>';
        case 'button': return `<button type="button" class="mi" role="menuitem" data-k="${a}" tabindex="-1"${o.off ? ' aria-disabled="true"' : ''}>${o.sym ? sym(o.sym) : ''}${esc(b)}${o.key ? `<span class="kbd" aria-hidden="true">${o.key}</span>` : ''}</button>`;
        case 'projects': return projectsHTML();
        case 'activity': return '<div class="mi-a"></div>';
        case 'settings': return settingsHTML();
      }
    }).join('');
    mbMenu.querySelector('.mi-a').append(activity);
    renderSettings();
    if (key) mbMenu.querySelector(`[data-k="${key}"]`)?.focus({ preventScroll: true });
    // On a narrow screen the grid scrolls sideways: start at the newest week.
    const a = mbMenu.querySelector('.act-x');
    if (a) a.scrollLeft = a.scrollWidth;
  }

  const menuTargets = (box = mbMenu) => [...box.querySelectorAll('button:not([aria-disabled="true"])')];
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
    closeProjects(); closeSettings(); activity.rest();
    clearTimeout(lastKindT); lastKindT = 0;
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
  const onMenuClick = e => {
    const b = e.target.closest('button[data-k]');
    if (!b || b.getAttribute('aria-disabled') === 'true') return;
    const k = b.dataset.k, byKey = e.detail === 0;
    if (k.startsWith('act:')) return;   // the grid's own switch
    if (k === 'settings') return st.open && !st.beside ? closeSettings() : openSettings(byKey);
    if (k === 'marks-default') { Marks.reset(); if (byKey) b.closest('[data-marks]').querySelector('.mk-c').focus(); return; }   // it hides itself: the keyboard goes on from the first mark
    if (k.startsWith('mark:')) return Marks.choose(...k.split(':').slice(1));
    if (k.startsWith('look:')) { setLook(k.slice(5)); return narrate(`Open ${place()}: ${LOOKS.find(x => x[0] === menu.look)[1]}.`); }
    if (k === 'projects') return proj.open && !proj.beside ? closeProjects() : openProjects(byKey);
    if (k.startsWith('project:')) return unfold(k.slice(8));
    if (k.startsWith('app:')) return openIn(k.slice(4));
    if (k.startsWith('kind:')) return toggleKind(k.slice(5));
    if (k.startsWith('sound:')) { menu.sound = k.slice(6); narrate(`Sound: ${menu.sound}.`); return renderMenu(); }
    if (k in menu) {
      menu[k] = !menu[k];
      if (k !== 'paused') narrate(`${b.getAttribute('aria-label') || b.textContent.trim()} is ${menu[k] ? 'on' : 'off'}.`);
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
      disconnect: 'In the app, this takes its hooks out of Claude Code. Nothing is disconnected in this demo.',
      unpair: 'In the app, this disconnects the iPhone. Nothing is disconnected in this demo.',
      rebuild: 'In the app, this rebuilds the index of projects and sessions the iPhone reads.' }[k]);
  };
  mbMenu.addEventListener('click', onMenuClick);
  flyEl.addEventListener('click', onMenuClick);
  setEl.addEventListener('click', onMenuClick);
  // The list beside the menu opens under the pointer and closes a moment after it left for another line.
  let flyT = 0;
  const overMenu = e => {
    const on = e.target.closest('.pl');
    if (hovers.matches) light(on ? on.dataset.k : null);
    // In a panel: nothing that started on the way there (a line crossed) may swap it for the other one.
    if (flyEl.contains(e.target) || setEl.contains(e.target)) { clearTimeout(flyT); clearTimeout(setT); return; }
    const row = e.target.closest('button, .mi');
    if (!row || !hovers.matches) return;
    clearTimeout(flyT); clearTimeout(setT);
    if (row.dataset.k === 'settings') { if (!st.open && mbMenu.offsetLeft >= st.wide) setT = setTimeout(openSettings, proj.open ? 260 : 120); }
    else if (st.open && st.beside) setT = setTimeout(closeSettings, 260);
    if (row.dataset.k === 'projects') { if (!proj.open && mbMenu.offsetLeft >= 380) flyT = setTimeout(openProjects, st.open ? 260 : 120); }
    else if (proj.open && proj.beside) flyT = setTimeout(closeProjects, 260);
  };
  [mbMenu, flyEl].forEach(box => {
    box.addEventListener('mouseover', overMenu);
    box.addEventListener('mouseleave', e => { if (!e.relatedTarget?.closest?.('.pl') && !document.activeElement.matches('.pl:focus-visible')) light(null); });
    // The line the keys are on is the lit one.
    box.addEventListener('focusin', e => { if (e.target.matches('.pl:focus-visible')) light(e.target.dataset.k); else if (!e.target.matches('.pl')) light(null); });
    box.addEventListener('scroll', () => { if (box === mbMenu) { placeFly(); placeSettings(); } else fadeFly(); if (!tipEl.hidden) placeTip(); }, { passive: true });
  });
  // A new width changes where the list stands. (A phone's address bar changes only the height.)
  let width = innerWidth;
  addEventListener('resize', () => { if (innerWidth !== width) { width = innerWidth; closeProjects(); closeSettings(); } });
  const onMenuKey = e => {
    const fly = flyEl.contains(e.target), t = menuTargets(fly ? flyEl : mbMenu), i = t.indexOf(document.activeElement), k = t[i]?.dataset.k || '';
    const go = j => { e.preventDefault(); t[fly ? Math.min(Math.max(j, 0), t.length - 1) : (j + t.length) % t.length]?.focus(); };
    // Into the projects and back, as in a menu: right opens or unfolds, left folds or returns to the menu's line.
    if (e.key === 'ArrowRight' && k === 'settings') { e.preventDefault(); openSettings(true); }
    else if (e.key === 'ArrowLeft' && st.open && (k === 'settings' || k === 'paused')) { e.preventDefault(); closeSettings(true); }
    else if (e.key === 'ArrowRight' && (k === 'projects' || k.startsWith('project:'))) {
      e.preventDefault();
      if (k === 'projects') openProjects(true); else if (k.slice(8) !== proj.unfolded) unfold(k.slice(8));
    } else if (e.key === 'ArrowLeft' && (/^(project|app):/.test(k) || k === 'projects' && proj.open)) {
      e.preventDefault();
      if (k.startsWith('app:') || k.slice(8) === proj.unfolded) { const id = proj.unfolded; unfold(id); lineEl('project:' + id)?.focus(); } else closeProjects(true);
    } else if (fly && (e.key === 'End' || e.key === 'Home')) go(e.key === 'Home' ? 0 : t.length - 1);
    else if (e.key === 'ArrowDown' || e.key === 'ArrowRight') go(i + 1);
    else if (e.key === 'ArrowUp' || e.key === 'ArrowLeft') go(i < 0 ? -1 : i - 1);
    else if (e.key === 'Home') go(0);
    else if (e.key === 'End') go(-1);
    else if (e.key === 'Tab') closeMenu();
  };
  mbMenu.addEventListener('keydown', onMenuKey);
  flyEl.addEventListener('keydown', onMenuKey);
  // In the panel beside the menu: the arrows go through it; in the marks, up and down go between the states. Left from a
  // switch goes back to the menu's line.
  setEl.addEventListener('mouseover', overMenu);
  setEl.addEventListener('scroll', fadeSet, { passive: true });
  setEl.addEventListener('keydown', e => {
    const t = menuTargets(setEl), i = t.indexOf(document.activeElement), mark = j => !!t[j]?.matches('.mk-c');
    const go = j => { e.preventDefault(); t[Math.min(Math.max(j, 0), t.length - 1)]?.focus(); };
    const first = t.findIndex(x => x.matches('.mk-c')), row = mark(i) ? Math.floor((i - first) / 5) : -1;
    if (e.key === 'ArrowLeft' && t[i]?.matches('.set-sw')) { e.preventDefault(); closeSettings(true); }
    else if (e.key === 'ArrowLeft') go(i - 1);
    else if (e.key === 'ArrowRight') go(i + 1);
    else if (e.key === 'ArrowDown') go(row < 0 ? i + 1 : row < 3 ? i + 5 : first + 20);
    else if (e.key === 'ArrowUp') go(row < 0 ? i - 1 : row > 0 ? i - 5 : first - 1);
    else if (e.key === 'Home') go(0);
    else if (e.key === 'End') go(t.length - 1);
    else if (e.key === 'Tab') closeMenu();
  });
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && menu.open) { e.preventDefault(); closeMenu(true); } });
  document.addEventListener('pointerdown', e => {
    if (menu.open && ![mbMenu, flyEl, setEl, mbBtn].some(x => x.contains(e.target))) closeMenu();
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
      case 'reset': case 'host': closeProjects(); closeSettings(); sync(); break;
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
        if (!waiting().length && !notice && !hovered && !focused) setOpen(false);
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
        // Always takes two presses: the first opens the choices, the second grants one, after a moment to read them.
        else if (ev.how === 'always') autoT.push(setTimeout(() => more(slot), 500), setTimeout(() => press(q('[data-act=always][aria-expanded=false]', slot)), 2000), setTimeout(() => press(q('[data-act=grant]', slot)), 4600));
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
  setLook(menu.look);
  renderStatus();

})();
