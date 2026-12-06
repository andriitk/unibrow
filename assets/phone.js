/* The iPhone demo: the app's screens rebuilt in HTML, driven by one small state object.
   Everything shown is fictional demo data. The screens follow the app (Projects, Sessions, a session,
   Inbox, Hosts, Settings, Usage, Purchase, the Lock Screen activity and the Dynamic Island).
   It is one view of the shared scenario in demo.js (the host demo is the other).
   Markup: <div class="phone" data-phone> … a still of the Inbox … </div>, and optionally a list of
   moments: <div data-phone-moments> <button role="tab" data-moment="chat">…</button> … </div>.
   Without this script the still stays. */
(() => {
  'use strict';

  // ---------- Drawing helpers ----------
  const P = {
    back: '<path d="m15 5-7 7 7 7"/>',
    chev: '<path d="m9 5 7 7-7 7"/>',
    down: '<path d="m6 9 6 6 6-6"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
    compose: '<path d="M12 4H7a3 3 0 0 0-3 3v10a3 3 0 0 0 3 3h10a3 3 0 0 0 3-3v-5"/><path d="M18.4 3.6a1.6 1.6 0 0 1 2.2 2.2L12 14.5l-3 .7.7-3z"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    up: '<path d="M12 19V6M6.5 11.5 12 6l5.5 5.5"/>',
    x: '<path d="M6 6l12 12M18 6 6 18"/>',
    check: '<path d="m5 12.5 4.5 4.5L19 7"/>',
    gear: '<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/>',
    folder: '<path fill="currentColor" stroke="none" d="M3 7.2A2.2 2.2 0 0 1 5.2 5h3.6c.6 0 1.2.3 1.6.7l.9 1h7.5A2.2 2.2 0 0 1 21 8.900V10H3z"/><path fill="currentColor" stroke="none" d="M3 11.2h18v5.600A2.200 2.200 0 0 1 18.800 19H5.200A2.200 2.200 0 0 1 3 16.800z"/>',
    tray: '<path fill="currentColor" stroke="none" d="M6.3 5h11.400l3.300 7.500v4.300A2.200 2.200 0 0 1 18.800 19H5.200A2.200 2.200 0 0 1 3 16.800v-4.300zm1.300 2-2.300 5.300h3.900a2.800 2.800 0 0 0 5.600 0h3.900L16.400 7z"/>',
    display: '<rect x="3" y="4.500" width="18" height="11.500" rx="2" fill="currentColor" stroke="none"/><path d="M9 20h6M12 16v4"/>',
    laptop: '<rect x="4.500" y="5.500" width="15" height="10" rx="1.500"/><path d="M2.500 18.500h19"/>',
    mini: '<rect x="3" y="8.500" width="18" height="7" rx="2.200"/><path d="M6.500 12.200h3"/><circle cx="17.300" cy="12.200" r=".4" fill="currentColor"/>',
    branch: '<circle cx="7" cy="6" r="2"/><circle cx="7" cy="18" r="2"/><circle cx="17" cy="8" r="2"/><path d="M7 8v8M17 10c0 3-3.500 3.500-7 4.500"/>',
    term: '<rect x="3" y="5" width="18" height="14" rx="2.500"/><path d="m7 10 2.500 2L7 14M12 14.500h4"/>',
    doc: '<path d="M7 3.500h7l4 4V19a1.500 1.500 0 0 1-1.500 1.500h-9.500A1.500 1.500 0 0 1 5.500 19V5A1.500 1.500 0 0 1 7 3.500z"/><path d="M9 12h6M9 15.500h6"/>',
    pencil: '<path d="M4 20l1-4L16.500 4.500a1.800 1.800 0 0 1 2.600 0l.4.400a1.800 1.800 0 0 1 0 2.600L8 19z"/>',
    copy: '<rect x="8.500" y="8.500" width="11" height="11" rx="2.200"/><path d="M5.500 15.500h-.500a1.500 1.500 0 0 1-1.500-1.500V5a1.500 1.500 0 0 1 1.500-1.500H14A1.500 1.500 0 0 1 15.500 5v.500"/>',
    faceid: '<path d="M4 8.500V6.500A2.500 2.500 0 0 1 6.500 4h2M15.500 4h2A2.500 2.500 0 0 1 20 6.500v2M20 15.500v2a2.500 2.500 0 0 1-2.500 2.500h-2M8.500 20h-2A2.500 2.500 0 0 1 4 17.500v-2"/><path d="M9 9.500v1.300M15 9.500v1.300M12 9.500v3.200h-.900M9 15.200c1.800 1.400 4.200 1.400 6 0"/>',
    sync: '<path d="M19.500 9A8 8 0 0 0 5.200 7.500M4.500 15a8 8 0 0 0 14.300 1.500"/><path d="M5 3.500v4h4M19 20.500v-4h-4"/>',
    hand: '<path d="M8 12V6.200a1.300 1.300 0 0 1 2.600 0V11m0-.500V4.800a1.300 1.300 0 0 1 2.600 0V11m0-.500V5.800a1.300 1.300 0 0 1 2.600 0V12m0-1.500V8.300a1.300 1.300 0 0 1 2.600 0V14a6.500 6.500 0 0 1-6.500 6.500c-2.500 0-4-1-5.300-3L4.300 13.700a1.400 1.400 0 0 1 2.300-1.500L8 14"/>',
    chat: '<path d="M4 6.500A2.500 2.500 0 0 1 6.500 4h7A2.500 2.500 0 0 1 16 6.500v4A2.500 2.500 0 0 1 13.500 13H9l-3 2.500V13A2.500 2.500 0 0 1 4 10.500z"/><path d="M18.500 9A2.500 2.500 0 0 1 21 11.500v4a2.500 2.500 0 0 1-2 2.450V20.500L16 18h-3.500"/>',
    seal: '<path d="M12 3l2.200 1.700 2.800-.200.900 2.600 2.300 1.600-.900 2.600.900 2.600-2.300 1.600-.900 2.600-2.800-.200L12 19.600l-2.200-1.700-2.800.200-.900-2.600-2.300-1.600.900-2.600-.900-2.600 2.300-1.600.900-2.600 2.800.200z"/><path d="m8.800 11.500 2.300 2.300 4.200-4.600"/>',
    lock: '<rect x="5" y="10.500" width="14" height="9.500" rx="2.200"/><path d="M8 10.500V8a4 4 0 0 1 8 0v2.500"/>',
    half: '<circle cx="12" cy="12" r="8.500"/><path d="M12 3.500v17a8.500 8.500 0 0 1 0-17z" fill="currentColor"/>',
    sun: '<circle cx="12" cy="12" r="3.800"/><path d="M12 2.500v2.300M12 19.200v2.300M2.500 12h2.300M19.200 12h2.300M5.300 5.300l1.600 1.600M17.100 17.100l1.600 1.600M5.300 18.700l1.600-1.600M17.100 6.900l1.600-1.600"/>',
    moon: '<path d="M19.500 14.500A8 8 0 0 1 9.500 4.500a8 8 0 1 0 10 10z"/>',
    stop: '<rect x="7" y="7" width="10" height="10" rx="2.200" fill="currentColor" stroke="none"/>',
    dots: '<circle cx="5.500" cy="12" r="1.600" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="1.600" fill="currentColor" stroke="none"/><circle cx="18.500" cy="12" r="1.600" fill="currentColor" stroke="none"/>',
    bolt: '<path fill="currentColor" stroke="none" d="M13.500 2.500 5 13.500h5.500l-1 8 8.500-11h-5.500z"/>',
    warn: '<path fill="currentColor" stroke="none" d="M12 3.200 22 20H2zm-1 6.300v5h2v-5zm0 6.500v2h2v-2z"/>',
    mail: '<rect x="3.500" y="5.500" width="17" height="13" rx="2.200"/><path d="m4 7 8 6 8-6"/>',
    github: '<path fill="currentColor" stroke="none" d="M12 .3a12 12 0 0 0-3.800 23.400c.6.100.800-.300.800-.600v-2c-3.300.700-4-1.600-4-1.600-.600-1.400-1.400-1.800-1.400-1.800-1-.700.100-.700.100-.700 1.200 0 1.900 1.200 1.900 1.200 1 1.800 2.800 1.300 3.500 1 0-.800.400-1.300.700-1.600-2.700-.300-5.500-1.300-5.500-6 0-1.200.500-2.300 1.300-3.100-.200-.400-.600-1.600 0-3.200 0 0 1-.300 3.400 1.200a11.500 11.500 0 0 1 6 0c2.300-1.500 3.300-1.200 3.300-1.200.700 1.600.300 2.800.200 3.200.800.800 1.300 1.900 1.300 3.100 0 4.700-2.800 5.700-5.500 6 .500.400.900 1.100.900 2.200v3.300c0 .300.200.700.800.600A12 12 0 0 0 12 .300"/>'
  };
  const ic = (name, cls = '') => `<svg class="pi ${cls}" viewBox="0 0 24 24" aria-hidden="true">${P[name]}</svg>`;
  const ART = { ask: [20, 23], question: [28, 21], done: [20, 20], error: [20, 20], update: [28, 23] };
  // The notch drawings the site already carries (symbols #m-ask … in the page), k screen px per cell.
  const art = (slot, k = 2) => `<svg class="mascot" width="${ART[slot][0] * k}" height="${ART[slot][1] * k}" viewBox="0 0 ${ART[slot][0]} ${ART[slot][1]}" aria-hidden="true"><use href="#m-${slot}"/></svg>`;
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  // ---------- Demo data (fictional). Requests, sessions and their state live in the shared store (demo.js). ----------
  const D = (typeof window !== 'undefined' && window.UnibrowDemo) || require('./demo.js');
  const HOSTS = [
    { id: 'studio', name: 'Studio MacBook Pro', model: 'MacBook Pro (14-inch, 2024)', glyph: 'laptop' },
    { id: 'closet', name: 'Closet Mac mini', model: 'Mac mini (2024) · no display', glyph: 'mini' }
  ];
  const PROJECTS = [
    { id: 'payments-api', forge: true, time: 'just now' },
    { id: 'aurora-web', forge: false, time: 'just now' },
    { id: 'ml-pipeline', forge: true, time: '2 min ago' },
    { id: 'docs-site', forge: false, time: '3 d ago', idle: true }
  ];
  const EARLIER = {
    'payments-api': ['🚦', 'Rate limiter for refunds', '25 Nov', 'Done: refunds now share the limiter with payouts.'],
    'aurora-web': ['🧭', 'Dashboard filters', '2 Dec', 'The filters keep their state in the URL now.'],
    'ml-pipeline': ['🧪', 'Fix the flaky eval test', '30 Nov', 'Done: the test waits for the cache to warm up.']
  };
  const top = s => (s.stack.length ? s.stack[s.stack.length - 1] : '');
  const arg = k => k.slice(k.indexOf(':') + 1);

  const fresh = () => ({
    tab: 'inbox', stack: [], sheet: null, cover: null, islandOpen: false, hostMenu: false, menu: false,
    host: 'studio', theme: 'light', alerts: 'phone', purchased: true, buying: false, usageSide: 'used',
    finished: true, picked: {}, draft: '', faceid: null
  });

  // ---------- Pieces ----------
  const statusBar = (time = '9:41') => `<div class="p-status" aria-hidden="true"><b>${time}</b><span class="p-sig"><i></i><i></i><i></i><i></i></span><svg class="p-wifi" viewBox="0 0 20 15"><path d="M10 13.500 12.600 10.400a3.600 3.600 0 0 0-5.200 0z"/><path d="M4.800 7.600a7.300 7.300 0 0 1 10.400 0l1.600-1.900a9.800 9.800 0 0 0-13.600 0z"/><path d="M1.300 3.700a12.300 12.300 0 0 1 17.400 0L20 2.100a14.400 14.400 0 0 0-20 0z" opacity="1"/></svg><span class="p-batt"><i></i></span></div>`;

  function tabBar(s) {
    const n = pending().length + (s.finished ? 1 : 0);
    const t = (id, icon, label) => `<button type="button" class="p-tab${s.tab === id ? ' on' : ''}" data-tab="${id}"${s.tab === id ? ' aria-current="page"' : ''}>${ic(icon)}<span>${label}</span>${id === 'inbox' && n ? `<em aria-label="${n} waiting">${n}</em>` : ''}</button>`;
    return `<nav class="p-tabs" aria-label="Unibrow tabs">${t('projects', 'folder', 'Projects')}${t('inbox', 'tray', 'Inbox')}${t('hosts', 'display', 'Hosts')}</nav>`;
  }
  const host = s => HOSTS.find(h => h.id === s.host);
  const glass = (inner, attrs = '') => `<button type="button" class="p-glass" ${attrs}>${inner}</button>`;
  const pending = () => D.state.pending;
  const ringOf = st => ({ needs: 'needs', running: 'running' }[st] || '');
  // The sessions of a project: the one started from this iPhone (if any), then the one that runs in a terminal.
  const sessionIds = project => (D.state.fresh && D.state.fresh.project === project ? ['new'] : []).concat(project);

  function projects(s) {
    const h = host(s), closet = s.host === 'closet';
    const rows = (closet ? PROJECTS.slice(1, 3) : PROJECTS).map(p => {
      const ids = p.idle || closet ? [] : sessionIds(p.id);
      const n = ids.reduce((k, id) => k + D.pendingFor(id).length, 0), run = ids.filter(id => D.statusOf(id) === 'running').length;
      const ring = n ? 'needs' : run ? 'running' : '';
      const words = [n ? `<span class="c-needs">${n} need${n === 1 ? 's' : ''} you</span>` : '', run ? `<span class="c-run">${run} running</span>` : ''].join('');
      const branch = D.sessions[p.id] ? D.sessions[p.id].branch : '';
      return `<button type="button" class="p-row" ${p.idle || closet ? 'data-dead' : `data-go="sessions:${p.id}"`}>
        <span class="p-tile ${ring}">${ic(p.forge ? 'github' : 'folder')}</span>
        <span class="p-row-main"><span class="p-row-top"><b>${p.id}</b><time>${p.time}</time></span>
        <span class="p-row-sub">${branch ? `<span class="p-branch">${ic('branch')}${branch}</span>` : ''}${words}</span></span>${ic('chev', 'p-chev')}</button>`;
    }).join('');
    return `<div class="p-scr" data-glow="${!closet && pending().length ? 'needs' : 'amber'}">
      <div class="p-bar"><button type="button" class="p-glass p-hostbtn" data-act="hostmenu" aria-expanded="${s.hostMenu}" aria-label="Host: ${esc(h.name)}">${ic(h.glyph)}<i class="p-dot"></i><b>${esc(h.name)}</b>${ic('down', 'sm')}</button><span class="p-glass p-round" aria-hidden="true">${ic('search')}</span></div>
      ${s.hostMenu ? `<div class="p-pop" role="menu" aria-label="Paired hosts">${HOSTS.map(x => `<button type="button" role="menuitemradio" aria-checked="${x.id === s.host}" data-host="${x.id}">${ic(x.glyph)}<span><b>${esc(x.name)}</b><small><i class="p-dot"></i>Online</small></span>${x.id === s.host ? ic('check', 'acc') : ''}</button>`).join('')}<button type="button" role="menuitem" class="p-pop-add" data-tab="hosts">${ic('plus')}Pair Another Host</button></div>` : ''}
      <div class="p-body"><h3 class="p-large">Projects</h3>
        <div class="p-group">${rows}</div>
        <p class="p-foot">Swipe right to pin, or touch and hold. Pins stay on this iPhone. The branch is the one Claude Code recorded in the latest session on ${esc(h.name)}.</p>
      </div>${tabBar(s)}</div>`;
  }

  const lastLine = id => {
    const p = D.pendingFor(id)[0], log = D.state.log[id] || [], last = log[log.length - 1], se = D.session(id);
    if (p) return 'Approve: ' + (D.requests[p].kind === 'question' ? D.requests[p].q : D.requests[p].body.split('\n')[0].replace(' && \\', ''));
    if (last) return last.t === 'me' ? last.text : last.t === 'reply' ? last.text.slice(0, last.shown) || 'Thinking…' : last.t === 'end' ? se.reply : last.phone;
    return se.steps.length ? se.steps[se.steps.length - 1][1] + '…' : 'Thinking…';
  };
  function sessions(s, project) {
    const row = (go, emoji, ring, title, time, line, mark) => `<button type="button" class="p-row chat" ${go ? `data-go="${go}"` : 'data-dead'}>
      <span class="p-ava ${ring}" aria-hidden="true">${emoji}</span>
      <span class="p-row-main"><span class="p-row-top"><b>${esc(title)}</b><time class="${ring ? 'acc' : ''}">${time}</time></span>
      <span class="p-row-line ${ring === 'needs' ? 'c-needs' : ''}">${esc(line)}</span></span>${mark || ''}${ic('chev', 'p-chev')}</button>`;
    const by = { needs: '', running: '', rest: '' };
    sessionIds(project).forEach(id => {
      const st = D.statusOf(id), se = D.session(id), k = st === 'needs' ? 'needs' : st === 'running' ? 'running' : 'rest';
      by[k] += row('chat:' + id, se.emoji, ringOf(st), se.title, '9:41', lastLine(id), st === 'needs' ? `<span class="p-mark needs">${ic('hand')}</span>` : st === 'running' ? `<span class="p-mark run">${ic('bolt')}</span>` : '');
    });
    const e = EARLIER[project];
    const sec = (cls, icon, label, rows) => rows ? `<h4 class="p-sec ${cls}">${icon ? ic(icon) : ''}${label}</h4><div class="p-group">${rows}</div>` : '';
    const n = D.pendingFor(project).length, run = sessionIds(project).filter(id => D.statusOf(id) === 'running').length;
    return `<div class="p-scr" data-glow="${n ? 'needs' : 'amber'}">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to Projects" class="p-glass p-round"')}<span class="p-glass p-pair"><button type="button" data-go="compose:${project}" aria-label="New session">${ic('compose')}</button><span aria-hidden="true">${ic('search')}</span></span></div>
      <div class="p-body"><h3 class="p-large">${project}</h3>
        <p class="p-path">${ic(PROJECTS.find(p => p.id === project).forge ? 'github' : 'folder')}${D.sessions[project].path}</p>
        <p class="p-words">${n ? `<span class="c-needs">${n} need${n === 1 ? 's' : ''} you</span>` : ''}${run ? `<span class="c-run">${run} running</span>` : ''}</p>
        ${sec('c-needs', 'hand', 'Needs you', by.needs)}${sec('c-run', '', 'Running', by.running)}
        ${sec('', '', 'Earlier', by.rest + row('', e[0], '', e[1], e[2], e[3]))}
      </div>${tabBar(s)}</div>`;
  }

  // One request, as the app's card shows it: what is asked, the exact command or change, Deny and Approve.
  function requestCard(s, key, where) {
    const r = D.requests[key], se = D.sessions[r.project];
    const place = where === 'inbox' ? `${esc(se.title)} · ${r.project} · just now` : 'just now';
    const head = `<div class="p-card-h">${art(r.kind === 'question' ? 'question' : 'ask')}<div><b>${r.title}</b><small>${place}</small></div></div>`;
    const warn = r.warn ? `<span class="p-warn">${ic('warn')}${r.warn}</span>` : '';
    if (r.kind === 'question') {
      const pick = s.picked[key];
      return `<article class="p-card" data-req="${key}">${head}
      <p class="p-card-note">Your answer goes to Claude Code and the session continues.</p>
      <p class="p-q">${esc(r.q)}</p>
      <div class="p-opts" role="radiogroup" aria-label="${esc(r.q)}">${r.options.map((o, i) => `<button type="button" role="radio" aria-checked="${pick === i}" data-pick="${key}:${i}"><i></i>${o[0]}</button>`).join('')}</div>
      <div class="p-card-acts"><button type="button" class="p-deny" data-deny="${key}">Decline</button><button type="button" class="p-approve" data-approve="${key}" data-how="submit" ${pick === undefined ? 'disabled' : ''}>${ic('faceid')}Send</button></div></article>`;
    }
    const shown = r.body.replace(/​/g, '\\u{200B}');
    const well = r.kind === 'edit'
      ? `<div class="p-well"><span class="p-well-cap">${ic('pencil')}${r.tool}</span><code>${esc(r.body)}</code><code class="rm">− ${esc(r.rm)}</code><code class="add">+ ${esc(r.add)}</code></div>`
      : `<div class="p-well"><span class="p-well-cap">${ic(r.kind === 'plan' ? 'doc' : 'term')}${r.tool}</span><code class="pre">${esc(shown)}</code></div>`;
    return `<article class="p-card" data-req="${key}">${head}${warn}${well}
      <div class="p-card-acts"><button type="button" class="p-deny" data-deny="${key}">${r.kind === 'plan' ? 'Keep Planning' : 'Deny'}</button><button type="button" class="p-approve" data-approve="${key}" data-how="allow">${ic('faceid')}Approve</button></div>
      ${r.rule ? `<button type="button" class="p-again" data-approve="${key}" data-how="always"><b>Don’t ask again this session</b><code>${esc(r.rule)}</code></button>` : ''}</article>`;
  }

  const logItem = e => e.t === 'me' ? `<p class="p-me">${esc(e.text)}</p>`
    : e.t === 'reply' ? `<p class="p-say"${e.done ? '' : ' data-reply-live'}>${esc(e.text.slice(0, e.shown))}</p>`
    : e.t === 'end' ? `<div class="p-end"><span class="p-copy" aria-hidden="true">${ic('copy')}</span><span class="p-crunch">✻ ${e.text}</span></div>`
    : `<div class="p-step">${ic(e.ok ? 'term' : 'x')}<span><b>${esc(e.phone)}</b></span>${e.ok ? ic('check', 'ok') : ''}</div>`;

  function chat(s, id) {
    const st = D.statusOf(id), se = D.session(id), where = D.state.where[id], compose = id === 'compose';
    const items = `<p class="p-me">${esc(se.prompt.charAt(0).toUpperCase() + se.prompt.slice(1))}</p>${se.intro ? `<p class="p-say">${esc(se.intro)}</p>` : ''}`
      + se.steps.map(x => `<div class="p-step">${ic(x[0])}<span><b>${esc(x[1])}</b></span></div>`).join('');
    const log = (D.state.log[id] || []).map(logItem).join('');
    const cards = D.pendingFor(id).map(k => requestCard(s, k, 'chat')).join('');
    const working = st === 'running';
    const line = working ? `<p class="p-line"><span class="p-dots"><i></i><i></i><i></i></span>Brewing…</p>` : '';
    const stateLine = { needs: '<span class="c-needs">Needs you</span>', running: '<span class="c-run">Running</span>' }[st] || `<span>${st === 'stopped' ? 'Stopped' : 'Finished'}</span>`;
    const move = where === 'phone'
      ? (D.headless() ? '' : `<button type="button" role="menuitem" data-act="open" data-id="${id}">${ic('display')}<span><b>Open on Host</b><small>The phone stops running this session and it opens in Terminal.</small></span></button>`)
      : `<button type="button" role="menuitem" data-act="takeover" data-id="${id}">${ic('hand')}<span><b>Take over</b><small>Continue this terminal session on the phone</small></span></button>`;
    const menu = s.menu && move ? `<div class="p-pop p-menu" role="menu" aria-label="Session">${move}</div>` : '';
    return `<div class="p-scr p-chat" data-glow="${st === 'needs' ? 'needs' : 'amber'}" data-edge="bottom" data-live="${working}">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to the sessions" class="p-glass p-round"')}
        <button type="button" class="p-glass p-title" ${move ? `data-act="menu" aria-expanded="${s.menu}" aria-label="${esc(se.title)}: session menu"` : `data-dead aria-label="${esc(se.title)}"`}><span class="p-ava sm ${ringOf(st)}" aria-hidden="true">${se.emoji}</span><span><b>${esc(se.title)}</b>${stateLine}</span><i class="p-where">${where === 'phone' ? ic('laptop') + 'iPhone' : esc(se.app)}</i></button>
        <button type="button" class="p-glass p-ctx" data-sheet="usage" aria-label="Usage: conversation memory 38 % full"><svg viewBox="0 0 24 24" class="p-ring" aria-hidden="true"><circle cx="12" cy="12" r="8.500"/><circle cx="12" cy="12" r="8.500" pathLength="100" stroke-dasharray="38 100"/></svg>38%</button></div>${menu}
      <div class="p-body p-stream" data-stream>${items}${log}${cards}${line}</div>
      ${composer(s, id, working && !s.draft)}</div>`;
  }
  const composer = (s, id, stop) => `<form class="p-composer" data-send="${id}"><span class="p-glass p-round" aria-hidden="true">${ic('plus')}</span><span class="p-glass p-field"><input class="p-input" type="text" name="m" autocomplete="off" enterkeyhint="send" aria-label="Message Claude Code" placeholder="${esc(id.indexOf('compose') ? D.session(id).next : D.fresh.text)}" value="${esc(s.draft)}">${stop ? `<button type="button" class="p-stop" data-act="stop" data-id="${id}" aria-label="Stop the turn">${ic('stop')}</button>` : `<button type="submit" class="p-send" aria-label="Send the message">${ic('up')}</button>`}</span></form>`;

  // "New session": started from the phone, in a project the host already knows.
  function compose(s, project) {
    return `<div class="p-scr p-chat" data-glow="amber" data-edge="bottom">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to the sessions" class="p-glass p-round"')}
        <span class="p-glass p-title"><span class="p-ava sm" aria-hidden="true">${ic('compose')}</span><span><b>New session</b><span>${project}</span></span></span><span></span></div>
      <div class="p-body p-stream" data-stream><div class="p-empty"><span class="p-empty-art">${art('question', 3)}</span><b>New session</b><span>Starts in ${project} on ${esc(host(s).name)}, with that project’s own rules and tools.</span></div></div>
      ${composer(s, 'compose:' + project, false)}</div>`;
  }

  function inbox(s) {
    const n = pending().length, f = s.finished ? 1 : 0;
    const summary = [n ? `${n} need${n === 1 ? 's' : ''} you` : '', f ? '1 finished' : ''].filter(Boolean).join(' · ');
    const cards = pending().map(k => requestCard(s, k, 'inbox')).join('');
    const fin = f ? `<h4 class="p-sec">Finished</h4><article class="p-notice">${art('done')}<div><small>aurora-web · Dashboard filters<time>8 min ago</time></small><b>Claude Code finished</b><span>The filters keep their state in the URL now.</span></div><button type="button" class="p-x" data-act="dismiss" aria-label="Dismiss">${ic('x')}</button></article>` : '';
    const empty = !n && !f ? `<div class="p-empty"><span class="p-empty-art">${art('done', 3)}</span><b>Nothing needs you</b><span>Approvals, questions, plans and finished sessions from all your hosts show up here.</span></div>` : '';
    return `<div class="p-scr" data-glow="${n ? 'needs' : 'amber'}">
      <div class="p-bar"></div>
      <div class="p-body"><h3 class="p-large">Inbox</h3>${summary ? `<p class="p-summary ${n ? 'c-needs' : ''}">${summary}</p>` : ''}${cards}${fin}${empty}</div>${tabBar(s)}</div>`;
  }

  function hosts(s) {
    const card = h => `<button type="button" class="p-row host" data-host="${h.id}" aria-pressed="${h.id === s.host}">${ic(h.glyph, 'p-hostglyph')}
      <span class="p-row-main"><b>${esc(h.name)}</b><span class="p-badge run"><i class="p-dot"></i>Online</span><small>${esc(h.model)}</small></span>${h.id === s.host ? ic('check', 'acc') : ''}${ic('chev', 'p-chev')}</button>`;
    return `<div class="p-scr" data-glow="running">
      <div class="p-bar"><span></span>${glass(ic('gear', 'acc'), 'data-go="settings" aria-label="Settings" class="p-glass p-round"')}</div>
      <div class="p-body"><h3 class="p-large">Hosts</h3>
        <div class="p-group">${HOSTS.map(card).join('')}</div>
        <p class="p-foot">One iPhone per host. Pairing starts in Unibrow on the host.</p>
        <div class="p-group"><div class="p-row add" aria-hidden="true"><span class="p-addmark">${ic('plus')}</span><b>Pair another host</b></div></div>
      </div>${tabBar(s)}</div>`;
  }

  function settings(s) {
    const tile = (id, icon, label) => `<button type="button" role="radio" aria-checked="${s.theme === id}" data-theme="${id}">${ic(icon)}<span>${label}</span>${s.theme === id ? `<i>${ic('check')}</i>` : ''}</button>`;
    const alert = (id, title, text) => `<button type="button" class="p-set-row" role="radio" aria-checked="${s.alerts === id}" data-alerts="${id}"><span><b>${title}</b><small>${text}</small></span>${s.alerts === id ? ic('check', 'acc') : ''}</button>`;
    const bought = s.purchased;
    return `<div class="p-scr" data-glow="amber">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to Hosts" class="p-glass p-round"')}</div>
      <div class="p-body"><h3 class="p-large">Settings</h3>
        <h4 class="p-sec plain">Purchase</h4>
        <div class="p-group"><div class="p-set-row lead"><span class="p-symtile ${bought ? 'ok' : ''}">${ic(bought ? 'seal' : 'lock')}</span><span><b>${s.buying ? 'Purchasing…' : bought ? 'Purchased' : 'Not purchased'}</b><small>${bought ? 'Sessions and requests are open on every host you pair.' : 'A one-time purchase opens sessions and requests on every host you pair.'}</small></span></div>
          ${bought ? '' : '<button type="button" class="p-set-row link" data-sheet="purchase">See What’s Included</button>'}
          <button type="button" class="p-set-row link" data-act="restore">Restore Purchases</button></div>
        <h4 class="p-sec plain">Appearance</h4>
        <div class="p-tiles" role="radiogroup" aria-label="Appearance">${tile('system', 'half', 'System')}${tile('light', 'sun', 'Light')}${tile('dark', 'moon', 'Dark')}</div>
        <h4 class="p-sec plain">Notifications</h4>
        <div class="p-group" role="radiogroup" aria-label="Which requests alert">
          ${alert('all', 'All sessions', 'Sessions you run from this iPhone and sessions in a terminal on your macOS host.')}
          ${alert('phone', 'Sessions from this iPhone only', 'Only sessions you run from this iPhone. A terminal session asks on the macOS host.')}
          ${alert('off', 'Off', 'No banner and no sound.')}</div>
        <p class="p-foot">An alert is a banner with a sound when Claude Code needs you. The Inbox, the number on the app icon and the Live Activity do not depend on it.</p>
        <h4 class="p-sec plain">About</h4>
        <div class="p-group"><a class="p-set-row link" data-href="privacy/">Privacy Policy</a><a class="p-set-row link" data-href="terms/">Terms of Use</a><a class="p-set-row link" data-href="support/">Support</a><div class="p-set-row kv"><b>Version</b><small>1.0</small></div></div>
        <p class="p-about"><b>Unibrow</b>Unibrow is an independent app. It is not affiliated with, endorsed by or sponsored by Anthropic.<br>Illustrations by GetIllustrations.com</p>
      </div>${tabBar(s)}</div>`;
  }

  function usageSheet(s) {
    const left = s.usageSide === 'left';
    const bar = (label, pct, note, reset) => `<div class="p-meter"><div><b>${label} · ${left ? 100 - pct : pct} % ${left ? 'left' : 'used'}</b><em>${note}</em></div><span class="p-track"><i style="width:${left ? 100 - pct : pct}%"></i></span><small>${reset}</small></div>`;
    const lv = [0, 1, 0, 2, 3, 1, 0, 2, 4, 3, 1, 0, 1, 2, 2, 0, 3, 4, 4, 2, 0, 1, 3, 2, 1, 0, 0, 2, 3, 3, 4, 1, 0, 2, 1, 3, 4, 2, 2, 0, 1, 1, 3, 4, 3, 2, 0, 0, 2, 4, 4, 3, 1, 0, 1, 2, 3, 2, 4, 3, 0, 1, 2, 2, 3, 4, 4, 1, 0, 2, 3, 3, 2, 4, 3, 1, 0, 3, 4, 2, 3, 4, 2, 1];
    return `<div class="p-sheet" role="dialog" aria-label="Usage"><span class="p-grab" aria-hidden="true"></span>
      <div class="p-sheet-h"><b>Usage</b><button type="button" class="p-glass p-done" data-close>Done</button></div>
      <div class="p-sheet-b"><h4 class="p-sec plain">This conversation</h4>
        <div class="p-group pad"><div class="p-meter"><div><b>Conversation memory 38 % full</b><em>Plenty of room</em></div><span class="p-track ok"><i style="width:38%"></i></span><small>76k of 200k tokens</small></div></div>
        <p class="p-foot">When it is full, Claude Code summarises the conversation to make room.</p>
        <h4 class="p-sec plain">Max plan</h4>
        <div class="p-group pad"><div class="p-seg" role="radiogroup" aria-label="Show"><button type="button" role="radio" aria-checked="${!left}" data-side="used">Used</button><button type="button" role="radio" aria-checked="${left}" data-side="left">Left</button></div>
          ${bar('5-hour limit', 42, 'On pace', 'resets in 2 h 10 min')}${bar('Weekly limit', 31, 'On pace', 'resets on Monday')}</div>
        <h4 class="p-sec plain">Last 12 weeks</h4>
        <div class="p-group pad"><div class="p-grid" aria-label="Activity over the last 12 weeks, busiest in the last three">${lv.map(v => `<i data-l="${v}"></i>`).join('')}</div></div>
      </div></div>`;
  }

  function purchaseSheet(s) {
    const item = (icon, t, d) => `<li>${ic(icon)}<span><b>${t}</b><small>${d}</small></span></li>`;
    return `<div class="p-sheet full" role="dialog" aria-label="Purchase">
      <div class="p-sheet-h"><button type="button" class="p-glass p-round" data-close aria-label="Close">${ic('x')}</button><b>Purchase</b><span></span></div>
      <div class="p-sheet-b"><div class="p-buy-h"><img src="${ICON}" alt="" width="52" height="52"><b>Keep Claude Code working while you’re away</b></div>
        <p class="p-buy-sub">A one-time purchase for every host you pair. No subscription, no account.</p>
        <ul class="p-buy-list">${item('hand', 'Answer when it asks', 'A session that needs permission no longer waits until you’re back. Approve with Face ID.')}${item('chat', 'See what it is doing', 'Read any session in your projects and follow a running one live as it works.')}${item('compose', 'Start the next task', 'Start a new session or send a message to an open one, in any project on your host.')}${item('display', 'One purchase, every host', 'It covers every macOS host you pair. A second or a new host costs nothing more.')}</ul>
        <p class="p-foot flat">We run no servers. Your sessions travel through your own private iCloud.</p>
        <button type="button" class="p-buy" data-act="buy" ${s.buying ? 'disabled' : ''}>${s.buying ? 'Purchasing…' : 'Buy for $14.99'}</button>
        <p class="p-buy-note">Charged once to your Apple Account. Nothing renews.</p>
        <button type="button" class="p-link" data-act="restore">Restore Purchases</button>
        <p class="p-buy-legal"><a data-href="terms/">Terms of Use</a><a data-href="privacy/">Privacy Policy</a></p>
      </div></div>`;
  }

  function liveCard(s, mode) {
    const key = pending()[0];
    if (!key) return `<div class="p-live ${mode}"><div class="p-live-top">${art('done')}<span class="p-count ok">${ic('check')}</span></div><small>payments-api · Add VAT fields to invoices</small><b>Nothing is waiting</b><button type="button" class="p-live-open" data-act="unlock">Open</button></div>`;
    const r = D.requests[key], n = pending().length;
    return `<div class="p-live ${mode}"><div class="p-live-top">${art(r.kind === 'question' ? 'question' : 'ask')}<span class="p-count">${n}</span></div>
      <small>${r.project} · ${esc(D.sessions[r.project].title)}${n > 1 ? ` · +${n - 1} more` : ''}</small><b>${r.live}</b>
      ${r.kind === 'question' ? `<span class="p-live-q">${esc(r.q)}</span><button type="button" class="p-live-open" data-act="unlock" data-to="inbox">Open</button>`
        : `<code>${esc(r.body.split('\n')[0].replace(' && \\', '').replace(/\u200B/g, '\\u{200B}'))}</code><div class="p-live-acts"><button type="button" class="p-live-deny" data-deny="${key}">Deny</button><button type="button" class="p-live-ok" data-approve="${key}" data-how="allow">Approve</button></div>`}</div>`;
  }
  const lock = s => `<div class="p-scr p-lock"><div class="p-lock-clock" aria-hidden="true"><span>Mon 28 Dec</span><b>9:41</b></div>${pending().length ? `<button type="button" class="p-alert" data-act="unlock" data-to="inbox"><img src="${ICON}" alt="" width="38" height="38"><span><b>Claude Code needs you</b><small>Open the Inbox to answer.</small></span><time>now</time></button>` : ''}${liveCard(s, 'lockcard')}<button type="button" class="p-home" data-act="home" aria-label="Go to the Home Screen"></button></div>`;
  const island = s => {
    const key = pending()[0], r = key && D.requests[key];
    return `<div class="p-scr p-homescr"><div class="p-icons" aria-hidden="true">${'<i></i>'.repeat(20)}</div><div class="p-dock" aria-hidden="true"><i></i><i></i><i></i><button type="button" class="p-appicon" data-act="unlock" tabindex="-1"><img src="${ICON}" alt="" width="60" height="60"></button></div>
      ${s.islandOpen ? `<div class="p-di open">${liveCard(s, 'di')}</div><button type="button" class="p-di-scrim" data-act="island" aria-label="Close the activity"></button>`
        : `<button type="button" class="p-di" data-act="island" aria-label="${r ? r.live + ': open the activity' : 'Nothing is waiting'}">${art(r ? (r.kind === 'question' ? 'question' : 'ask') : 'done', 1)}<span class="p-count${r ? '' : ' ok'}">${r ? pending().length : ic('check')}</span></button>`}
      <button type="button" class="p-home" data-act="unlock" aria-label="Open Unibrow"></button></div>`;
  };
  const faceid = s => s.faceid ? `<div class="p-faceid ${s.faceid}" role="status"><span>${ic(s.faceid === 'ok' ? 'check' : 'faceid')}</span><b>Face ID</b></div>` : '';

  function screenKey(s) { return s.cover || top(s) || s.tab; }
  function screen(s) {
    const k = screenKey(s), name = k.split(':')[0];
    if (name === 'sessions') return sessions(s, arg(k));
    if (name === 'chat') return chat(s, arg(k));
    if (name === 'compose') return compose(s, arg(k));
    return ({ projects, inbox, hosts, settings, lock, island })[name](s);
  }
  // Which of the page's captions (the list beside the phone, if there is one) the phone is showing now.
  function momentOf(s) {
    if (s.sheet === 'purchase') return 'purchase';
    if (s.sheet === 'usage') return 'usage';
    const k = screenKey(s), name = k.split(':')[0];
    if (name === 'chat') return D.pendingFor(arg(k)).length ? 'approve' : 'chat';
    return ({ projects: 'sessions', sessions: 'sessions', compose: 'chat', inbox: 'inbox', hosts: 'hosts', settings: 'settings', lock: 'lock', island: 'lock' })[name];
  }
  let ICON = 'assets/icon-256.png';
  // The still that is in the page before this script runs, and stays without it: the Inbox with two requests.
  const still = (icon, shot) => {
    if (icon) ICON = icon;
    const s = fresh(); D.state.pending.push('bash', 'edit');
    if (shot === 'sessions') { s.tab = 'projects'; s.stack = ['sessions:payments-api']; }
    if (shot === 'chat') { s.tab = 'projects'; s.stack = ['chat:payments-api']; }
    if (shot === 'lock') s.cover = 'lock';
    const h = (shot === 'lock' ? '' : statusBar()) + `<div class="p-layer">${screen(s)}</div>`;
    D.state.pending.length = 0; return h;
  };

  if (typeof document === 'undefined') { module.exports = { still }; return; }

  // ---------- The live phone ----------
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  document.querySelectorAll('[data-phone]').forEach(root => {
    const ui = root.querySelector('.phone-ui'); if (!ui) return;
    const base = root.dataset.base || '';
    ICON = base + 'assets/icon-256.png';
    const scope = root.closest('[data-phone-scope]') || document;
    const moments = [...scope.querySelectorAll('[data-moment]')];
    const live = scope.querySelector('[data-phone-live]');
    const linked = 'linked' in root.dataset;
    let s = fresh(), timers = [], lastKey = null, lastDepth = 0;
    const later = (fn, ms) => { const t = setTimeout(fn, reduce ? Math.min(ms, 60) : ms); timers.push(t); return t; };
    const clear = () => { timers.forEach(clearTimeout); timers = []; };

    ui.innerHTML = `${statusBar()}<span class="p-island-hw" aria-hidden="true"></span><div class="p-layer"></div><div class="p-over"></div>`;
    const layer = ui.querySelector('.p-layer'), over = ui.querySelector('.p-over'), bar = ui.querySelector('.p-status');
    root.classList.add('live');

    function theme() {
      const t = s.theme === 'system' ? (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light') : s.theme;
      root.dataset.theme = t;
    }
    function paint(how) {
      theme();
      const key = screenKey(s), depth = s.cover ? 9 : s.stack.length;
      const html = screen(s);
      const old = layer.lastElementChild;
      const typing = old && document.activeElement && document.activeElement.classList.contains('p-input') && ui.contains(document.activeElement);
      const caret = typing ? document.activeElement.selectionStart : 0;
      const keep = old && key === lastKey ? [...old.querySelectorAll('.p-body')].map(b => b.scrollTop) : null;
      if (old && key !== lastKey && !reduce) {
        const dir = how || (depth > lastDepth ? 'push' : depth < lastDepth ? 'pop' : 'fade');
        const next = document.createElement('div');
        next.innerHTML = html;
        const el = next.firstElementChild;
        [...layer.children].forEach(c => { if (c !== old) c.remove(); });
        el.classList.add('in-' + dir); old.classList.add('out-' + dir); old.inert = true;
        layer.appendChild(el);
        setTimeout(() => old.remove(), 420);
        setTimeout(() => el.classList.remove('in-' + dir), 440);
      } else {
        layer.innerHTML = html;
        if (keep) layer.querySelectorAll('.p-body:not([data-stream])').forEach((b, i) => { b.scrollTop = keep[i] || 0; });
        if (typing) { const inp = layer.querySelector('.p-input'); if (inp) { inp.focus({ preventScroll: true }); try { inp.setSelectionRange(caret, caret); } catch (e) {} } }
      }
      lastKey = key; lastDepth = depth;
      root.dataset.cover = s.cover || '';
      bar.classList.toggle('light', !!s.cover);
      bar.classList.toggle('hide', s.cover === 'lock');
      // Sheets and Face ID live above the screens.
      const want = s.sheet || '';
      if (over.dataset.sheet !== want) {
        over.dataset.sheet = want;
        over.innerHTML = want ? `<button type="button" class="p-scrim" data-close aria-label="Close"></button>${want === 'usage' ? usageSheet(s) : purchaseSheet(s)}<div class="p-fid"></div>` : '<div class="p-fid"></div>';
      } else if (want) {
        const sh = over.querySelector('.p-sheet'), at = sh.querySelector('.p-sheet-b').scrollTop;
        const tmp = document.createElement('div'); tmp.innerHTML = want === 'usage' ? usageSheet(s) : purchaseSheet(s);
        tmp.firstElementChild.classList.add('still'); sh.replaceWith(tmp.firstElementChild);
        over.querySelector('.p-sheet-b').scrollTop = at;
      }
      over.querySelector('.p-fid').innerHTML = faceid(s);
      layer.inert = !!s.sheet || !!s.faceid;
      const stream = layer.querySelector('.p-scr:last-child [data-stream]');
      if (stream) stream.scrollTop = stream.scrollHeight;
      const m = momentOf(s);
      moments.forEach(b => { const on = b.dataset.moment === m; b.setAttribute('aria-selected', String(on)); b.tabIndex = on ? 0 : -1; });
      // On a narrow screen the list is a row of chips that scrolls sideways: keep the current one in sight, without moving the page.
      const cur = moments.find(b => b.dataset.moment === m), row = cur && cur.parentElement;
      if (row && row.scrollWidth > row.clientWidth + 4) row.scrollTo({ left: cur.offsetLeft - (row.clientWidth - cur.offsetWidth) / 2, behavior: reduce ? 'auto' : 'smooth' });
      scope.querySelectorAll('[data-moment-text]').forEach(p => { p.hidden = p.dataset.momentText !== m; });
    }
    const say = t => { if (live) { live.textContent = ''; setTimeout(() => { live.textContent = t; }, 30); } };

    // Approve asks for Face ID, every time; Deny is one tap. The answer goes to the store, which every view follows.
    function resolve(key, how) {
      if (!pending().includes(key) || s.faceid) return;
      const extra = { pick: s.picked[key] };
      if (how === 'deny') { D.answer(key, 'deny', 'phone', extra); return say('Denied'); }
      s.faceid = 'scan'; paint();
      // Face ID is a step of the answer, not decoration: it is shown for its full time under reduced motion too.
      const hold = (fn, ms) => timers.push(setTimeout(fn, ms));
      hold(() => { s.faceid = 'ok'; paint(); hold(() => { s.faceid = null; delete s.picked[key]; if (!D.answer(key, how, 'phone', extra)) paint(); say('Approved'); }, 520); }, 760);
    }
    function send(form) {
      const id = form.dataset.send, text = s.draft; s.draft = '';
      if (id.indexOf('compose:') === 0) { s.stack[s.stack.length - 1] = 'chat:new'; D.newSession(arg(id), text, 'phone'); }
      else D.send(id, text, 'phone');
      paint();
    }
    const home = () => { s.cover = null; s.sheet = null; s.menu = false; s.hostMenu = false; s.islandOpen = false; };
    const go = {
      hosts() { home(); s.tab = 'hosts'; s.stack = []; },
      sessions() { home(); s.tab = 'projects'; s.host = 'studio'; s.stack = ['sessions:payments-api']; },
      chat() { home(); s.tab = 'projects'; s.host = 'studio'; s.stack = ['sessions:payments-api', 'chat:payments-api']; },
      approve() { if (!pending().length) D.play(1); const p = D.requests[pending()[0] || 'bash'].project; home(); s.tab = 'projects'; s.stack = ['sessions:' + p, 'chat:' + p]; },
      inbox() { if (!pending().length) D.play(1); home(); s.tab = 'inbox'; s.stack = []; },
      lock() { if (!pending().length) D.play(1); home(); s.cover = 'lock'; },
      usage() { go.chat(); s.sheet = 'usage'; },
      settings() { home(); s.tab = 'hosts'; s.stack = ['settings']; },
      purchase() { go.settings(); s.purchased = false; s.buying = false; s.sheet = 'purchase'; }
    };
    function moment(m) { clear(); go[m](); paint(m === 'lock' ? 'fade' : undefined); }

    // The store changed (here, on the host, or by the story playing): show it.
    D.on(ev => {
      if (ev.type === 'touch' || ev.type === 'step' || ev.type === 'auto-host') return;
      if (ev.type === 'stream') { const p = layer.querySelector('.p-scr:last-child [data-reply-live]'); if (p && screenKey(s) === 'chat:' + ev.project) { p.textContent = ev.reply.text.slice(0, ev.reply.shown); const st = p.closest('[data-stream]'); st.scrollTop = st.scrollHeight; } return; }
      if (ev.type === 'auto') {
        // The story asks this iPhone to do the step itself, so the visitor sees where it is done.
        if (!linked || ev.handled || s.faceid) return;
        ev.handled = true; clear(); home();
        if (ev.act === 'answer') { s.tab = 'inbox'; s.stack = []; paint(); later(() => resolve(ev.key, ev.how), 900); }
        else if (ev.act === 'new') { s.tab = 'projects'; s.host = 'studio'; s.stack = ['sessions:' + ev.project]; paint();
          later(() => { s.stack.push('compose:' + ev.project); s.draft = ''; paint(); }, 800);
          later(() => { s.draft = ev.text; paint(); }, 1700);
          later(() => { const f = layer.querySelector('.p-scr:last-child form[data-send]'); if (f && top(s).indexOf('compose:') === 0) send(f); }, 2500); }
        else { s.tab = 'projects'; s.host = 'studio'; s.stack = ['sessions:' + D.projectOf(ev.project || ev.id), 'chat:' + (ev.project || ev.id)]; paint();
          later(() => { s.menu = true; paint(); }, 900);
          later(() => { s.menu = false; if (ev.act === 'takeover') D.takeOver(ev.project, 'phone'); else D.openOnHost(ev.id, 'phone'); paint(); }, 2000); }
        return;
      }
      if (ev.type === 'reset') { clear(); s.faceid = null; s.picked = {}; s.menu = false; if (top(s) === 'chat:new' || top(s).indexOf('compose:') === 0) s.stack = []; if (linked && !D.busy()) { home(); s.tab = 'inbox'; s.stack = []; } }
      if (ev.type === 'gone' && top(s) === 'chat:new') s.stack.pop();
      if (ev.type === 'add') say(ev.request.live);
      if (s.cover === 'island' && s.islandOpen && !pending().length) s.islandOpen = false;
      paint();
    });

    ui.addEventListener('input', e => { if (e.target.classList.contains('p-input')) { const was = !!s.draft; s.draft = e.target.value; if (was !== !!s.draft) paint(); } });
    ui.addEventListener('submit', e => { e.preventDefault(); if (e.target.matches('form[data-send]')) send(e.target); });
    ui.addEventListener('click', e => {
      const b = e.target.closest('button, a[data-href]'); if (!b || !ui.contains(b) || b.disabled) return;
      const d = b.dataset;
      if (e.isTrusted) { clear(); D.touch(); }
      if (d.href) { location.href = base + d.href; return; }
      if ('dead' in d || b.type === 'submit') return;
      if (s.hostMenu && !('host' in d) && d.act !== 'hostmenu') s.hostMenu = false;
      if (s.menu && d.act !== 'menu') s.menu = false;
      if ('close' in d) { s.sheet = null; s.buying = false; }
      else if ('back' in d) { s.stack.pop(); s.draft = ''; }
      else if (d.tab) { s.tab = d.tab; s.stack = []; }
      else if (d.go) { s.stack.push(d.go); s.draft = ''; }
      else if (d.sheet) s.sheet = d.sheet;
      else if (d.host) { s.host = d.host; s.hostMenu = false; }
      else if (d.theme) s.theme = d.theme;
      else if (d.alerts) s.alerts = d.alerts;
      else if (d.side) s.usageSide = d.side;
      else if (d.pick) { const [k, i] = d.pick.split(':'); s.picked[k] = +i; }
      else if (d.approve && s.cover) {
        // On the Lock Screen and in the Dynamic Island, Approve opens the app: a yes needs Face ID.
        s.cover = null; s.islandOpen = false; s.tab = 'inbox'; s.stack = []; paint('fade');
        return later(() => resolve(d.approve, d.how || 'allow'), 520);
      }
      else if (d.approve) return resolve(d.approve, d.how || 'allow');
      else if (d.deny) return resolve(d.deny, 'deny');
      else if (d.act === 'hostmenu') s.hostMenu = !s.hostMenu;
      else if (d.act === 'menu') s.menu = !s.menu;
      else if (d.act === 'takeover') { D.takeOver(d.id, 'phone'); say('Taken over: the session continues on the iPhone'); }
      else if (d.act === 'open') { D.openOnHost(d.id, 'phone'); say('Opened on the host: the session continues in Terminal'); }
      else if (d.act === 'stop') D.stop(d.id, 'phone');
      else if (d.act === 'dismiss') s.finished = false;
      else if (d.act === 'island') s.islandOpen = !s.islandOpen;
      else if (d.act === 'home') { s.cover = 'island'; s.islandOpen = false; }
      else if (d.act === 'unlock') { s.cover = null; s.islandOpen = false; if (d.to) { s.tab = d.to; s.stack = []; } }
      else if (d.act === 'restore') { s.buying = true; paint(); return later(() => { s.buying = false; s.purchased = true; if (s.sheet === 'purchase') s.sheet = null; say('Purchased'); paint(); }, 900); }
      else if (d.act === 'buy') { s.buying = true; paint(); return later(() => { s.buying = false; s.purchased = true; s.sheet = null; say('Purchased'); paint(); }, 1300); }
      paint();
      // Keep the keyboard where the person was: the same control if it still exists, else the screen.
      if (!ui.contains(document.activeElement) || document.activeElement === document.body) {
        const again = [...ui.querySelectorAll('button, a')].find(x => !x.disabled && !x.closest('[inert]') && x.dataset && Object.keys(d).length && Object.keys(d).every(k => x.dataset[k] === d[k]));
        (again || ui.querySelector('.p-over .p-sheet button, .p-layer .p-scr:last-child button') || ui).focus({ preventScroll: true });
      }
    });
    ui.addEventListener('keydown', e => {
      if (e.key === 'Escape' && (s.sheet || s.hostMenu || s.islandOpen || s.menu)) { s.sheet = null; s.hostMenu = false; s.islandOpen = false; s.menu = false; paint(); }
    });
    // While a person is on the phone, the story waits.
    root.addEventListener('pointerenter', () => D.touch(4000));
    root.addEventListener('pointermove', () => { if (!D.busy()) D.touch(4000); });
    root.addEventListener('focusin', () => D.touch());
    document.addEventListener('unibrow:device', () => { s.menu = false; paint(); });
    // The side button locks and wakes the phone.
    root.querySelectorAll('[data-phone-side]').forEach(b => b.addEventListener('click', () => { clear(); D.touch(); if (s.cover === 'lock') s.cover = null; else { home(); s.cover = 'lock'; } paint('fade'); }));

    moments.forEach((b, i) => {
      b.addEventListener('click', () => { D.touch(); moment(b.dataset.moment); });
      b.addEventListener('keydown', e => {
        const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
        const to = e.key === 'Home' ? 0 : e.key === 'End' ? moments.length - 1 : step ? (i + step + moments.length) % moments.length : null;
        if (to === null) return;
        e.preventDefault(); moments[to].focus(); D.touch(); moment(moments[to].dataset.moment);
      });
    });
    if (matchMedia) matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => { if (s.theme === 'system') theme(); });

    const first = root.dataset.start && go[root.dataset.start] ? root.dataset.start : 'inbox';
    if (first === 'inbox') { s.tab = 'inbox'; } else go[first]();
    paint();
    // Alone on a page (no host beside it), the phone starts the story itself once it is seen.
    if (!document.getElementById('stage')) new IntersectionObserver((es, io) => { if (es[0].isIntersecting) { D.start(); io.disconnect(); } }, { threshold: .3 }).observe(root);
    root.unibrowPhone = { moment, state: () => s };
  });
})();
