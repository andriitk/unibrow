/* One scenario, one state, for every demo on the page.
   The host on the left (notch, island, iMac, or a terminal on a host without a display) and the iPhone on the
   right are two views of this store. Neither keeps its own list of requests: an answer given in one view is an
   answer here, and the other view shows it. All data is fictional.

   UnibrowDemo.on(fn)                         every change arrives as fn({ type, … })
   UnibrowDemo.answer(key, how, source, x)    how: allow | always | deny | submit; source: notch | term | phone
   UnibrowDemo.send(project, text, source)    a message typed on the iPhone
   UnibrowDemo.newSession(project, text)      start a session from the iPhone, in a project the host knows
   UnibrowDemo.takeOver(project)              move a terminal session to the iPhone
   UnibrowDemo.openOnHost(id)                 hand a session back to the host: it continues in Terminal
   UnibrowDemo.play(n)                        play step n of the story (1 to 6)
   UnibrowDemo.restart()                      the scenario from its first request */
window.UnibrowDemo = (() => {
  'use strict';

  // The three sessions that run on the host.
  const sessions = {
    'payments-api': { title: 'Add VAT fields to invoices', emoji: '🧾', app: 'Terminal', branch: 'main', path: '~/Developer/payments-api',
      prompt: 'add VAT fields to invoices', intro: 'I’ll add the fields to the invoice model, write the migration, then run it on staging.',
      steps: [['doc', 'Read model.ts', '● Read src/invoices/model.ts', 'src/invoices/model.ts'], ['pencil', 'Edit model.ts', '● Update(src/invoices/model.ts)', 'src/invoices/model.ts', [12, 2]], ['docplus', 'Write 0042_vat_fields.sql', '● Write(db/migrations/0042_vat_fields.sql)', 'db/migrations/0042_vat_fields.sql', [9, 0]]],
      mid: 'The fields are in the model and the migration is written. Next I want to run it on staging.',
      next: 'Also add the VAT fields to the invoice PDF', reply: 'On it. I’ll add the two fields to the PDF template and run the invoice tests again.' },
    'aurora-web': { title: 'Dashboard charts', emoji: '📊', app: 'Ghostty', branch: 'feature/charts', path: '~/Developer/aurora-web',
      prompt: 'build the dashboard charts', intro: 'I’ll start with the line chart, then the legend and the filters.',
      steps: [['doc', 'Read index.ts', '● Read src/charts/index.ts', 'src/charts/index.ts'], ['pencil', 'Edit Legend.tsx', '● Update(src/charts/Legend.tsx)', 'src/charts/Legend.tsx', [18, 4]]],
      mid: 'The legend is in place. Next is the line chart itself.',
      next: 'Use the brand colours for the series', reply: 'Will do. I’ll take the colours from the theme file and apply them to every series.' },
    'ml-pipeline': { title: 'Speed up the evaluator', emoji: '⚡', app: 'Cursor', branch: 'perf/eval', path: '~/Developer/ml-pipeline',
      prompt: 'speed up the evaluator', intro: 'I’ll measure the evaluator first, then look at caching and batching.',
      steps: [['doc', 'Read runner.py', '● Read eval/runner.py', 'eval/runner.py'], ['term', 'Run pytest eval -q', '● Bash(pytest eval -q)']],
      mid: 'The evaluator spends most of its time on embeddings. I’ll write a plan before changing anything.',
      next: 'Run it on the 1k sample when you are done', reply: 'Sure. When the changes are in, I’ll run the 1k sample and report the time.' }
  };

  // What Claude Code asks, in the order it asks. `title` is the iPhone card's title, `call` / `ask` / `choices` are
  // what the terminal prints, `yes` is the terminal's line after a yes, `done` the iPhone's.
  const sneaky = 'pip install reque​sts';
  const requests = {
    bash: { kind: 'command', project: 'payments-api', tool: 'Bash', title: 'Run outside the sandbox?', live: 'Claude Code asks to run a command',
      body: 'npm run db:migrate -- --env staging && \\\n  npm run db:seed -- --only vat_rates && \\\n  npm test -- invoices && \\\n  git status --short',
      rule: 'npm run db:migrate *', outside: true,
      call: '● Bash(npm run db:migrate -- --env staging && …)', ask: 'Do you want to proceed?', choices: ['Yes', 'Yes, and don’t ask again', 'No'],
      yes: '  ⎿ Migrated staging · 14 tests pass', done: 'Ran the migration on staging' },
    edit: { kind: 'edit', project: 'aurora-web', tool: 'Edit', title: 'Allow Edit?', live: 'Claude Code asks to use Edit',
      body: 'src/charts/LineChart.tsx', rule: 'Edit in src/charts',
      rm: 'const data = useMemo(() => rows, [rows]);', add: 'const data = useMemo(() => rows.filter(r => r.vat != null), [rows]);',
      call: '● Update(src/charts/LineChart.tsx)', ask: 'Do you want to make this edit?', choices: ['Yes', 'Yes, allow all edits this session', 'No'],
      yes: '  ⎿ Updated with 1 addition and 1 removal', done: 'Edited LineChart.tsx' },
    question: { kind: 'question', project: 'aurora-web', title: 'Claude Code asks', live: 'Claude Code has a question',
      q: 'Which chart library should the dashboard use?', options: [['Recharts', 'Simple, widely used'], ['visx', 'Low-level, built on D3']],
      call: null, ask: 'Which chart library should the dashboard use?', choices: ['Recharts', 'visx', 'Type something'] },
    hidden: { kind: 'command', project: 'ml-pipeline', tool: 'Bash', title: 'Run this command?', live: 'Claude Code asks to run a command',
      body: sneaky,
      call: '● Bash(pip install reque\\u{200B}sts)', ask: 'Do you want to proceed?', choices: ['Yes', 'Yes, and don’t ask again', 'No'],
      yes: '  ⎿ Successfully installed', done: 'Ran pip install' },
    plan: { kind: 'plan', project: 'ml-pipeline', tool: 'Plan', title: 'Approve the plan?', live: 'Claude Code has a plan to review',
      body: '# Speed up the evaluator\n1. Cache embeddings by document hash\n2. Batch model calls in groups of 32\n3. Add a retry budget for timeouts\n4. Compare run time on the 1k sample',
      pre: '> plan how to speed up the evaluator', call: '● Plan: Speed up the evaluator', ask: 'Ready to code?', choices: ['Yes', 'No, keep planning'],
      yes: '  ⎿ Plan approved', done: 'Plan approved' }
  };

  const reduce = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;
  let subs = [], timers = [], state;
  const fresh = () => ({
    started: false, pending: [],
    // Per project: what happened after the session's opening lines, and whether it is running, stopped or done.
    log: { 'payments-api': [], 'aurora-web': [], 'ml-pipeline': [] },
    status: { 'payments-api': 'running', 'aurora-web': 'running', 'ml-pipeline': 'running' },
    // Where each session runs: in a terminal on the host, or for the iPhone (no window on the host).
    where: { 'payments-api': 'terminal', 'aurora-web': 'terminal', 'ml-pipeline': 'terminal' },
    // The session started from the iPhone, once there is one: { project, title, emoji, where }.
    fresh: null,
    step: 0, done: {}, auto: true,
    focus: 'payments-api', engaged: 0
  });
  state = fresh();

  const emit = ev => { subs.slice().forEach(fn => { try { fn(ev); } catch (e) { setTimeout(() => { throw e; }); } }); return ev; };
  const later = (fn, ms) => { const t = setTimeout(fn, ms); timers.push(t); return t; };

  function add(key) {
    if (state.pending.includes(key)) return;
    state.pending.push(key);
    state.focus = requests[key].project;
    emit({ type: 'add', key, request: requests[key] });
    if (!state.done[1]) mark(1);
  }
  // ---------- The story: six steps. It plays by itself until a person takes over, and any step can be replayed.
  const NEW = { project: 'aurora-web', id: 'new', title: 'Add a dark theme to the charts', emoji: '🌗', text: 'Add a dark theme to the charts',
    reply: 'I’ll add a dark palette to the theme file, then switch the charts over to it.' };
  const mark = n => { state.step = n; state.done[n] = true; emit({ type: 'step', step: n }); direct(); };
  let headless = () => false, canAuto = () => true;
  const stepCount = () => (headless() ? 5 : 6);
  // What still has to happen before step n can play.
  const play = {
    1() { add('bash'); },
    2() { if (!state.pending.includes('bash')) { add('bash'); return later(play[2], 1300); }
      if (!api.auto({ act: 'answer', key: 'bash', how: 'allow' })) api.answer('bash', 'allow', 'phone'); },
    3() { if (!state.pending.includes('edit')) { add('edit'); return later(play[3], 2600); }
      if (!emit({ type: 'auto-host', key: 'edit', how: 'allow', handled: false }).handled) api.answer('edit', 'allow', 'notch'); },
    4() { if (state.fresh) { state.fresh = null; delete state.log.new; emit({ type: 'gone', id: 'new' }); }
      if (!api.auto({ act: 'new', project: NEW.project, text: NEW.text })) api.newSession(NEW.project, NEW.text, 'phone'); },
    5() { if (state.where['ml-pipeline'] === 'phone') { state.where['ml-pipeline'] = 'terminal'; emit({ type: 'open', id: 'ml-pipeline', quiet: true }); }
      if (!api.auto({ act: 'takeover', project: 'ml-pipeline' })) api.takeOver('ml-pipeline', 'phone'); },
    6() { if (state.where['ml-pipeline'] !== 'phone') { api.takeOver('ml-pipeline', 'phone'); return later(play[6], 1600); }
      if (!api.auto({ act: 'open', id: 'ml-pipeline' })) api.openOnHost('ml-pipeline', 'phone'); }
  };
  const GAP = { 1: 900, 2: 3400, 3: 2600, 4: 3600, 5: 5200, 6: 4600 };
  let dirT = 0;
  // After a step is done, the next one that has not happened yet; after the last, the story starts again.
  function direct() {
    clearTimeout(dirT);
    if (!state.started || !state.auto || reduce) return;
    const next = [1, 2, 3, 4, 5, 6].find(n => n <= stepCount() && !state.done[n]);
    dirT = setTimeout(() => {
      if (!canAuto() || api.busy()) return direct();
      if (next) play[next](); else api.restart();
    }, next ? GAP[next] : 6500);
  }

  const api = {
    sessions, requests, fresh: NEW,
    // The host view says whether the host shown has a display, and whether autoplay may run now.
    host(opts) { if (opts.headless) headless = opts.headless; if (opts.canAuto) canAuto = opts.canAuto; },
    get steps() { return stepCount(); },
    headless: () => headless(),
    get state() { return state; },
    on(fn) { subs.push(fn); return () => { subs = subs.filter(x => x !== fn); }; },
    start() { if (state.started) return; state.started = true; if (reduce) play[1](); else direct(); },
    restart(manual) { timers.forEach(clearTimeout); timers = []; const auto = state.auto; state = fresh(); state.auto = manual ? true : auto; emit({ type: 'reset' }); api.start(); },
    // Play one step now (the captions under the demo are buttons). Autoplay goes on from there.
    play(n) {
      if (!play[n] || n > stepCount()) return;
      timers.forEach(clearTimeout); timers = []; clearTimeout(dirT);
      state.started = true; state.auto = true; state.engaged = 0;
      if (n === 1) { state = fresh(); state.started = true; emit({ type: 'reset' }); }
      for (let k = n; k <= 6; k++) delete state.done[k];
      play[n]();
    },
    pause(v) { state.auto = !v; emit({ type: 'touch' }); direct(); },
    kick: () => direct(),
    pendingFor(id) { return state.pending.filter(k => requests[k].project === id); },
    statusOf(id) { return api.pendingFor(id).length ? 'needs' : state.status[id]; },

    // Someone answered: in the notch, in the terminal, or on the iPhone. `extra.pick` is the option of a question.
    answer(key, how, source, extra) {
      const i = state.pending.indexOf(key);
      if (i < 0) return false;
      const r = requests[key], yes = how !== 'deny';
      state.pending.splice(i, 1);
      state.focus = r.project;
      const picked = r.kind === 'question' && yes ? r.options[(extra && extra.pick) || 0][0] : null;
      const text = extra && extra.answer ? extra.answer : picked;
      state.log[r.project].push(r.kind === 'question'
        ? { t: 'res', key, ok: yes, term: yes ? `  ⎿ ${text}` : '  ⎿ Declined', phone: yes ? `Answered: ${text}` : 'Declined' }
        : { t: 'res', key, ok: yes, term: yes ? r.yes : (r.kind === 'plan' ? '  ⎿ Plan rejected: keep planning' : '  ⎿ Denied'), phone: yes ? r.done : (r.kind === 'plan' ? 'Keeps planning' : 'Denied. Nothing was run.') });
      state.status[r.project] = yes || r.kind === 'plan' || r.kind === 'question' ? 'running' : 'stopped';
      emit({ type: 'answer', key, how, source, extra: extra || {}, request: r });
      // Step 2 is an answer from the iPhone, step 3 an answer on the host. Under reduced motion nothing plays by
      // itself, so the next request simply follows the answer.
      mark(source === 'phone' ? 2 : 3);
      if (reduce && !state.pending.length) { const k = ['bash', 'edit', 'question', 'hidden', 'plan'].find(x => !state.log[requests[x].project].some(e => e.key === x)); if (k) later(() => add(k), 1800); }
      direct();
      return true;
    },
    // Autoplay asks whether an iPhone on the page wants to give this answer itself (with its Face ID moment).
    auto(what) { return !!emit(Object.assign({ type: 'auto', handled: false }, what)).handled; },

    // A message from the iPhone lands in the session on the host; the reply streams back.
    send(project, text, source) {
      const s = api.session(project);
      text = String(text || '').trim() || s.next;
      const reply = { t: 'reply', text: s.reply, shown: reduce ? s.reply.length : 0, done: reduce };
      state.log[project].push({ t: 'me', text }, reply);
      state.status[project] = 'running'; state.focus = project;
      emit({ type: 'send', project, text, source });
      if (reduce) { state.log[project].push({ t: 'end', text: 'Crunched for 12s' }); state.status[project] = 'done'; emit({ type: 'sent', project }); return; }
      const step = () => {
        const at = s.reply.indexOf(' ', reply.shown + 1);
        reply.shown = at < 0 ? s.reply.length : at;
        if (reply.shown < s.reply.length) { emit({ type: 'stream', project, reply }); later(step, 70); return; }
        reply.done = true;
        state.log[project].push({ t: 'end', text: 'Crunched for 12s' });
        state.status[project] = api.pendingFor(project).length ? 'running' : 'done';
        emit({ type: 'sent', project });
      };
      later(step, 1300);
    },
    stop(project, source) {
      if (state.status[project] !== 'running') return;
      state.status[project] = 'stopped';
      state.log[project].push({ t: 'res', ok: false, term: '  ⎿ Interrupted · What should Claude do instead?', phone: 'Stopped' });
      emit({ type: 'stop', project, source });
    },
    // A session started on the iPhone runs on the host with no window: it is "run for the iPhone".
    newSession(project, text, source) {
      state.fresh = { project, id: 'new', title: NEW.title, emoji: NEW.emoji, where: 'phone' };
      state.log.new = []; state.status.new = 'running'; state.where.new = 'phone';
      emit({ type: 'new', project, id: 'new', source });
      mark(4);
      api.send('new', text || NEW.text, source);
      direct();
    },
    // Take over: the terminal's Claude Code stops, and the session goes on for the iPhone.
    takeOver(id, source) {
      if (state.where[id] === 'phone') return;
      state.where[id] = 'phone'; state.focus = id;
      emit({ type: 'takeover', id, source }); mark(5); direct();
    },
    // Open on Host: the iPhone stops running the session and it opens in Terminal.
    openOnHost(id, source) {
      if (state.where[id] !== 'phone' || headless()) return;
      state.where[id] = 'terminal'; state.focus = id;
      if (id === 'new' && state.fresh) state.fresh.where = 'terminal';
      emit({ type: 'open', id, source }); mark(6); direct();
    },
    session(id) { return id === 'new' ? Object.assign({ app: 'Terminal', branch: sessions[NEW.project].branch, path: sessions[NEW.project].path, prompt: NEW.text, intro: '', steps: [], next: 'Keep the light theme as the default', reply: NEW.reply }, state.fresh || NEW) : sessions[id]; },
    projectOf(id) { return id === 'new' ? NEW.project : id; },
    // While a person is using one of the views, autoplay waits.
    touch(ms) { state.engaged = Date.now() + (ms || 8000); emit({ type: 'touch' }); direct(); },
    busy() { return Date.now() < state.engaged; }
  };
  return api;
})();
if (typeof module !== 'undefined') module.exports = window.UnibrowDemo;
