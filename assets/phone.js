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
    octx: '<path fill="currentColor" stroke="none" d="M8.2 2.5h7.6l5.7 5.700v7.600l-5.700 5.700H8.2l-5.700-5.700V8.2z"/><path stroke="var(--p-cut)" stroke-width="2.2" d="m9 9 6 6m0-6-6 6"/>',
    checkc: '<circle cx="12" cy="12" r="9.500" fill="currentColor" stroke="none"/><path stroke="var(--p-cut)" stroke-width="2.2" d="m7.600 12.400 3 3 5.800-6.200"/>',
    check: '<path d="m5 12.5 4.5 4.5L19 7"/>',
    gear: '<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/>',
    folder: '<path fill="currentColor" stroke="none" d="M3 7.2A2.2 2.2 0 0 1 5.2 5h3.6c.6 0 1.2.3 1.6.7l.9 1h7.5A2.2 2.2 0 0 1 21 8.900V10H3z"/><path fill="currentColor" stroke="none" d="M3 11.2h18v5.600A2.200 2.200 0 0 1 18.800 19H5.200A2.200 2.200 0 0 1 3 16.800z"/>',
    tray: '<path fill="currentColor" stroke="none" d="M6.3 5h11.400l3.300 7.500v4.300A2.200 2.200 0 0 1 18.800 19H5.200A2.200 2.200 0 0 1 3 16.800v-4.300zm1.300 2-2.300 5.300h3.900a2.800 2.800 0 0 0 5.600 0h3.900L16.400 7z"/>',
    // The tab bar's own three glyphs, drawn for it: a folder, a tray with papers, a display on its stand. Filled, as a tab bar shows them.
    tabfolder: '<g fill="currentColor" stroke="none"><path d="M1.5 6.7A2.7 2.7 0 0 1 4.2 4h4.5c.7 0 1.4.3 1.9.8L11.900 6h7.900a2.700 2.700 0 0 1 2.700 2.700v.6h-21z"/><path d="M1.500 10.600h21v7.200a2.700 2.700 0 0 1-2.700 2.700H4.200a2.700 2.700 0 0 1-2.700-2.700z"/></g>',
    tabtray: '<g fill="currentColor" stroke="none"><path fill-rule="evenodd" d="M6.500 3.900h11a1.700 1.700 0 0 1 1.560 1.030l3.240 7.470H1.700l3.240-7.470A1.700 1.700 0 0 1 6.500 3.900zM6.900 6h10.200v1.150H6.900zM6 8.400h12v1.150H6z"/><path d="M1.500 13.600h7.700a2.800 2.800 0 0 0 5.600 0h7.700v4.400a2.700 2.700 0 0 1-2.700 2.700H4.200a2.700 2.700 0 0 1-2.700-2.700z"/></g>',
    tabdisplay: '<g fill="currentColor" stroke="none"><path fill-rule="evenodd" d="M3.700 3.200h16.600a2.200 2.200 0 0 1 2.200 2.200v10a2.200 2.200 0 0 1-2.200 2.200H3.700a2.200 2.200 0 0 1-2.200-2.200v-10a2.200 2.200 0 0 1 2.200-2.200zM4.200 5.100a.800.800 0 0 0-.800.800v8.100a.800.800 0 0 0 .800.800h15.600a.800.800 0 0 0 .800-.800V5.900a.800.800 0 0 0-.800-.800z"/><rect x="3.400" y="5.100" width="17.200" height="9.700" rx=".8" opacity=".36"/><path d="M9.900 17.400h4.200v1.700h2.200a.900.900 0 0 1 0 1.800H7.700a.900.900 0 0 1 0-1.800h2.200z"/></g>',
    display: '<rect x="3" y="4.500" width="18" height="11.500" rx="2" fill="currentColor" stroke="none"/><path d="M9 20h6M12 16v4"/>',
    globe: '<circle cx="12" cy="12" r="8.500"/><path d="M3.500 12h17M12 3.500c2.600 2.400 3.900 5.200 3.900 8.500s-1.300 6.100-3.900 8.500c-2.600-2.400-3.900-5.200-3.900-8.500S9.400 5.900 12 3.500z"/>',
    laptopisland: '<path d="M6 6.500h12a1 1 0 0 1 1 1v7.500H5V7.500a1 1 0 0 1 1-1z"/><path d="M2.500 17.500h19"/><path d="M10.800 9h2.400" stroke-width="1.700"/>',
    imac: '<rect x="3.500" y="4" width="17" height="11.500" rx="1.800"/><path d="M3.500 12.800h17M10 15.500l-.6 4h5.200l-.6-4M8 19.500h8"/>',
    laptop: '<path d="M6 6.500h12a1 1 0 0 1 1 1v7.500H5V7.500a1 1 0 0 1 1-1z"/><path d="M2.500 17.500h19"/>',
    mini: '<rect x="3" y="8.500" width="18" height="7" rx="2.200"/><path d="M6.500 12h.01M9.300 12h.01M17 12h.500"/>',
    branch: '<circle cx="7" cy="6" r="2"/><circle cx="7" cy="18" r="2"/><circle cx="17" cy="8" r="2"/><path d="M7 8v8M17 10c0 3-3.500 3.500-7 4.500"/>',
    term: '<rect x="3" y="5" width="18" height="14" rx="2.500"/><path d="m7 10 2.500 2L7 14M12 14.500h4"/>',
    doc: '<path d="M7 3.500h7l4 4V19a1.500 1.500 0 0 1-1.500 1.500h-9.500A1.500 1.500 0 0 1 5.500 19V5A1.500 1.500 0 0 1 7 3.500z"/><path d="M9 12h6M9 15.500h6"/>',
    docplus: '<path d="M7 3.500h7l4 4V19a1.500 1.500 0 0 1-1.500 1.500h-9.500A1.500 1.500 0 0 1 5.500 19V5A1.500 1.500 0 0 1 7 3.500z"/><path d="M12 10.500v6M9 13.500h6"/>',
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
    handfill: '<path fill="currentColor" stroke="none" d="M8.600 3.800a1.300 1.300 0 0 1 2.600 0v6h.6V2.800a1.300 1.300 0 0 1 2.600 0v7h.6V4a1.300 1.300 0 0 1 2.600 0v9.200h.6V7.800a1.200 1.200 0 0 1 2.400 0v7.400a7 7 0 0 1-7 6.800h-.9c-2.400 0-4.200-1.100-5.600-3.200L3.300 13.600a1.500 1.500 0 0 1 2.500-1.700l2.200 2.700h.6z"/>',
    termfill: '<path fill="currentColor" stroke="none" d="M5.500 5h13A2.500 2.500 0 0 1 21 7.500v9a2.500 2.500 0 0 1-2.500 2.500h-13A2.500 2.500 0 0 1 3 16.500v-9A2.500 2.500 0 0 1 5.500 5zm1.300 4.400 2.700 2.200-2.700 2.200 1 1.200 4.100-3.400-4.100-3.400zm5 4.800v1.500h5v-1.500z"/>',
    shield: '<path fill="currentColor" stroke="none" d="M12 2.500 20 5.500v5.600c0 4.800-3.200 8.600-8 10.400-4.800-1.800-8-5.600-8-10.400V5.500zm-1 5v6h2v-6zm0 7.500v2h2v-2z"/>',
    flag: '<path d="M6 21V4M6 5h11l-2.200 4L17 13H6"/>',
    ext: '<path d="M8 16 16.500 7.500M9.500 7.500h7v7"/>',
    info: '<circle cx="12" cy="12" r="8.500"/><path d="M12 11v5.500M12 7.700v.2"/>',
    pace: '<path d="M4.600 17a8.500 8.500 0 1 1 14.800 0"/><path d="m12 13 4-4.500"/><circle cx="12" cy="13" r="1.300" fill="currentColor" stroke="none"/>',
    grid: '<rect x="4" y="4" width="7" height="7" rx="1.800"/><rect x="13" y="4" width="7" height="7" rx="1.800"/><rect x="4" y="13" width="7" height="7" rx="1.800"/><rect x="13" y="13" width="7" height="7" rx="1.800"/>',
    docs: '<path d="M9.500 3.500h6l4 4v9a1.500 1.500 0 0 1-1.500 1.500h-8.500A1.500 1.500 0 0 1 8 16.500V5a1.500 1.500 0 0 1 1.500-1.500z"/><path d="M5 7.500v11.500A1.500 1.500 0 0 0 6.500 20.500H15"/>',
    clip: '<rect x="5.500" y="5" width="13" height="16" rx="2.200"/><path d="M9 5V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v1M9 11h6M9 15h4"/>',
    phonein: '<rect x="4" y="3" width="10" height="18" rx="2.500"/><path d="M12.500 12H21M17.500 8.500 21 12l-3.500 3.500"/>',
    stopc: '<circle cx="12" cy="12" r="8.500"/><rect x="9" y="9" width="6" height="6" rx="1" fill="currentColor" stroke="none"/>',
    stop: '<rect x="7" y="7" width="10" height="10" rx="2.200" fill="currentColor" stroke="none"/>',
    dots: '<circle cx="5.500" cy="12" r="1.600" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="1.600" fill="currentColor" stroke="none"/><circle cx="18.500" cy="12" r="1.600" fill="currentColor" stroke="none"/>',
    bolt: '<path fill="currentColor" stroke="none" d="M13.500 2.500 5 13.500h5.500l-1 8 8.500-11h-5.500z"/>',
    warn: '<path fill="currentColor" stroke="none" d="M12 3.200 22 20H2zm-1 6.300v5h2v-5zm0 6.500v2h2v-2z"/>',
    mail: '<rect x="3.500" y="5.500" width="17" height="13" rx="2.200"/><path d="m4 7 8 6 8-6"/>',
    repo: '<path d="M5 19.500V5a2.500 2.500 0 0 1 2.500-2.500H19V17H7.500a2.500 2.500 0 0 0 0 5H19v-5"/><path d="M9.500 2.500v7l2.250-1.700L14 9.500v-7"/>',
    loop: '<path d="M4 12a8 8 0 0 1 13.700-5.600L20 8.500M20 4v4.500h-4.500M20 12a8 8 0 0 1-13.700 5.600L4 15.500M4 20v-4.500h4.500"/>',
    github: '<path fill="currentColor" stroke="none" d="M12 .3a12 12 0 0 0-3.800 23.400c.6.100.800-.300.800-.600v-2c-3.300.700-4-1.600-4-1.600-.600-1.400-1.400-1.800-1.400-1.800-1-.700.100-.700.100-.700 1.200 0 1.900 1.200 1.900 1.200 1 1.800 2.800 1.300 3.500 1 0-.800.400-1.300.700-1.600-2.700-.300-5.500-1.300-5.500-6 0-1.200.500-2.300 1.300-3.100-.200-.400-.600-1.600 0-3.200 0 0 1-.300 3.400 1.200a11.500 11.500 0 0 1 6 0c2.300-1.500 3.300-1.200 3.300-1.200.700 1.600.300 2.800.200 3.200.800.800 1.300 1.900 1.300 3.100 0 4.700-2.800 5.700-5.500 6 .500.400.900 1.100.900 2.200v3.300c0 .300.200.700.800.600A12 12 0 0 0 12 .300"/>'
  };
  const ic = (name, cls = '') => `<svg class="pi ${cls}" viewBox="0 0 24 24" aria-hidden="true">${P[name]}</svg>`;
  const ART = {"ask":[20,24],"done":[20,24],"error":[30,19],"update":[28,24],"question":[26,24],"run":[28,20],"test":[27,18],"gate":[20,19],"gate2":[28,19],"grow":[23,18],"write":[20,24],"write2":[25,18],"git":[27,20],"web":[24,20],"plan":[27,20],"done2":[26,24],"done3":[25,22],"error2":[20,24],"error3":[26,24],"update2":[27,20],"row-bash":[20,18],"row-plan":[25,20],"faq":[23,20],"faq-kut":[29,24],"faq-dyak":[27,20],"faq-zhar":[26,18],"hug":[27,19],"lost":[17,20],"p-kut":[20,19],"p-zhar":[20,18],"p-bublik":[16,19],"p-vershok":[17,19],"p-mokh":[19,20],"p-zhito":[19,18],"p-dyak":[16,20],"p-par":[18,19]};   // generated by geezers.py
  // The notch drawings the site already carries (symbols #m-ask … in the page), k screen px per cell.
  const art = (slot, k = 2) => `<svg class="mascot" width="${ART[slot][0] * k}" height="${ART[slot][1] * k}" viewBox="0 0 ${ART[slot][0]} ${ART[slot][1]}" aria-hidden="true"><use href="#m-${slot}"/></svg>`;
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  // ---------- Demo data (fictional). Requests, sessions and their state live in the shared store (demo.js). ----------
  const D = (typeof window !== 'undefined' && window.UnibrowDemo) || require('./demo.js');
  const HOSTS = D.hosts;
  // A project of any host, by its name (names are unique across the demo's hosts).
  const projectOf = id => D.hosts.reduce((f, h) => f || h.projects.find(p => p.id === id), null);
  const top = s => (s.stack.length ? s.stack[s.stack.length - 1] : '');
  const arg = k => k.slice(k.indexOf(':') + 1);

  const fresh = () => ({
    tab: 'inbox', stack: [], sheet: null, cover: null, islandOpen: false, hostMenu: false, menu: false,
    theme: 'dark', alerts: 'phone', kinds: ['needs'], kindHint: null, purchased: true, buying: false, usageSide: 'used',
    picked: {}, draft: '', faceid: null, open: {}, all: {}
  });

  // ---------- Pieces ----------
  // Time on the left, then signal, Wi-Fi and battery: three small drawings on one baseline.
  // Every time and date comes from the page's one clock (clock.js); a still picture made without it says 9:41.
  const CLOCK = { time: '9:41', start: '9:41', day: 'Thu 17 Dec' };
  const clock = (k, tag = 'span') => `<${tag} data-clock="${k}">${window.UnibrowClock ? UnibrowClock.text(k) : CLOCK[k]}</${tag}>`;
  const statusBar = () => `<div class="p-status" aria-hidden="true">${clock('time', 'b')}<span class="p-stat"><svg viewBox="0 0 18 12" width="18" height="12"><rect y="7.500" width="3" height="4.500" rx="1"/><rect x="5" y="5" width="3" height="7" rx="1"/><rect x="10" y="2.500" width="3" height="9.500" rx="1"/><rect x="15" width="3" height="12" rx="1"/></svg><svg viewBox="0 0 17 12" width="17" height="12"><path d="M8.500 2.300c2.300 0 4.400.900 6 2.400.200.200.500.200.700 0l.800-.900a.500.500 0 0 0 0-.700A10.800 10.800 0 0 0 8.500 0C5.700 0 3 1.100 1 3.100a.500.500 0 0 0 0 .700l.800.900c.200.200.500.200.700 0a8.700 8.700 0 0 1 6-2.400z"/><path d="M8.500 6.300c1.200 0 2.300.400 3.200 1.200.200.200.500.200.700 0l.800-.900a.500.500 0 0 0 0-.700 7 7 0 0 0-9.400 0 .500.500 0 0 0 0 .700l.800.900c.200.200.500.200.700 0 .900-.800 2-1.200 3.200-1.200z"/><path d="M10.700 9.100a.500.500 0 0 0 0-.700 3.300 3.300 0 0 0-4.400 0 .500.500 0 0 0 0 .700l1.800 2c.200.300.600.300.800 0z"/></svg><svg viewBox="0 0 28 13" width="28" height="13"><rect x=".5" y=".5" width="24" height="12" rx="3.800" fill="none" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="21" height="9" rx="2.400"/><path d="M26 4.300v4.400c.900-.300 1.500-1.200 1.500-2.200s-.600-1.900-1.500-2.200z" opacity=".45"/></svg></span></div>`;

  function tabBar(s) {
    const n = pending().length + D.noticesHere().length;
    const t = (id, icon, label) => `<button type="button" class="p-tab${s.tab === id ? ' p-on' : ''}" data-tab="${id}"${s.tab === id ? ' aria-current="page"' : ''}>${ic(icon)}<span>${label}</span>${id === 'inbox' && n ? `<em aria-label="${n} waiting">${n}</em>` : ''}</button>`;
    return `<div class="p-tabs" role="group" aria-label="Unibrow tabs">${t('projects', 'tabfolder', 'Projects')}${t('inbox', 'tabtray', 'Inbox')}${t('hosts', 'tabdisplay', 'Hosts')}</div>`;
  }
  const host = () => D.host;
  const glass = (inner, attrs = '') => `<button type="button" class="p-glass" ${attrs}>${inner}</button>`;
  // The Inbox of the demo is the chosen host's: item for item what that host shows.
  const pending = () => D.pendingHere();
  const ringOf = st => ({ needs: 'p-needs', running: 'p-running', background: 'p-bg' }[st] || '');
  // GitHub's mark for a project on GitHub, as in the app; or the site's neutral repository glyph (set on <html>).
  const repo = () => typeof document !== 'undefined' && document.documentElement.dataset.repoMark === 'neutral' ? 'repo' : 'github';
  // The sessions of a project: the one started from this iPhone (if any), then the one that runs in a terminal.
  const sessionIds = project => { const f = D.state.fresh[projectOf(project).host]; return (f && f.project === project ? [f.id] : []).concat(D.sessions[project] ? [project] : []); };

  function projects(s) {
    const h = host(s), here = D.pendingHere().length;
    const rows = h.projects.map(p => {
      const ids = sessionIds(p.id);
      const n = ids.reduce((k, id) => k + D.pendingFor(id).length, 0), run = ids.filter(id => D.statusOf(id) === 'running').length;
      const bg = ids.filter(id => D.statusOf(id) === 'background').length;
      // ProjectSummary.ring: orange if anything needs you, else green if running, else blue for background work.
      const ring = n ? 'p-needs' : run ? 'p-running' : bg ? 'p-bg' : '';
      const words = [n ? `<span class="c-needs">${n} need${n === 1 ? 's' : ''} you</span>` : '', run ? `<span class="c-run">${run} running</span>` : '', bg ? `<span class="c-upd">${bg} in background</span>` : ''].join('');
      const branch = D.sessions[p.id] ? D.sessions[p.id].branch : '';
      return `<button type="button" class="p-row" data-go="sessions:${p.id}">
        <span class="p-tile ${ring}" data-mark="${p.forge ? 'repo' : 'folder'}" data-project="${p.id}">${ic(p.forge ? repo() : 'folder')}</span>
        <span class="p-row-main"><span class="p-row-top"><b>${p.id}</b><time>${p.time}</time></span>
        <span class="p-row-sub">${branch ? `<span class="p-branch">${ic('branch')}${branch}</span>` : ''}${words}</span></span>${ic('chev', 'p-chev')}</button>`;
    }).join('');
    return `<div class="p-scr" data-glow="${here ? 'needs' : 'amber'}">
      <div class="p-bar"><button type="button" class="p-glass p-hostbtn" data-act="hostmenu" aria-expanded="${s.hostMenu}" aria-label="Host: ${esc(h.name)}">${ic(h.glyph)}<i class="p-dot"></i><b>${esc(h.name)}</b>${ic('down', 'sm')}</button><span class="p-glass p-round" aria-hidden="true">${ic('search')}</span></div>
      ${s.hostMenu ? `<div class="p-pop" role="menu" aria-label="Paired hosts">${HOSTS.map(x => `<button type="button" role="menuitemradio" aria-checked="${x.id === h.id}" data-host="${x.id}">${ic(x.glyph)}<span><b>${esc(x.name)}</b><small><i class="p-dot"></i>Online</small></span>${x.id === h.id ? ic('check', 'acc') : ''}</button>`).join('')}<button type="button" role="menuitem" class="p-pop-add" data-tab="hosts">${ic('plus')}Pair Another Host</button></div>` : ''}
      <div class="p-body"><h3 class="p-large">Projects</h3>
        <div class="p-group">${rows}</div>
        <p class="p-foot">Swipe right to pin, or touch and hold. Pins stay on this iPhone. The branch is the one Claude Code recorded in the latest session on ${esc(h.name)}.</p>
      </div>${tabBar(s)}</div>`;
  }

  // What the session waits for, in the app's words; the state line under a session's title.
  const waitWord = id => { const k = D.pendingFor(id)[0], kind = k && D.requests[k].kind; return kind === 'question' ? 'Question' : kind === 'plan' ? 'Plan to review' : 'Approval'; };
  const stateWord = id => {
    const st = D.statusOf(id);
    if (st === 'needs') return `<span class="c-needs">${waitWord(id)}</span>`;
    if (st === 'running') return '<span class="c-run">Running</span>';
    if (st === 'background') return '<span class="c-upd">Background work</span>';
    return D.state.where[id] === 'phone' ? '<span>Ready</span>' : '<span class="acc">In terminal</span>';
  };
  const firstLine = k => D.requests[k].body.split('\n')[0].replace(' && \\', '').replace(/​/g, '⟨U+200B⟩');
  const lastLine = id => {
    const p = D.pendingFor(id)[0], log = D.state.log[id] || [], last = log[log.length - 1], se = D.session(id);
    if (p) return D.requests[p].kind === 'question' ? D.requests[p].q : 'Approve: ' + (D.requests[p].kind === 'plan' ? 'the plan' : D.requests[p].kind === 'edit' ? D.requests[p].tool + ' ' + D.requests[p].body.split('/').pop() : D.requests[p].kind === 'fetch' ? 'WebFetch ' + D.requests[p].body.split('/')[2] : firstLine(p));
    if (last) return last.t === 'me' ? last.text : last.t === 'reply' ? last.text.slice(0, last.shown) || se.intro || se.prompt : last.t === 'end' ? se.reply : last.phone;
    return se.intro || se.prompt;
  };
  function sessions(s, project) {
    const row = (go, emoji, ring, title, time, line, mark) => `<button type="button" class="p-row p-chatrow" ${go ? `data-go="${go}"` : 'data-dead'}>
      <span class="p-ava ${ring}" aria-hidden="true">${emoji}</span>
      <span class="p-row-main"><span class="p-row-top"><b>${esc(title)}</b><time class="${ring ? 'acc' : ''}">${time}</time></span>
      <span class="p-row-2"><span class="p-row-line ${ring === 'p-needs' ? 'c-needs' : ''}">${esc(line)}</span>${mark || ''}</span></span>${ic('chev', 'p-chev')}</button>`;
    const by = { needs: '', running: '', host: '', rest: '' };
    sessionIds(project).forEach(id => {
      const st = D.statusOf(id), se = D.session(id), k = st === 'needs' ? 'needs' : st === 'running' ? 'running' : D.state.where[id] === 'terminal' ? 'host' : 'rest';
      by[k] += row('chat:' + id, se.emoji, ringOf(st), se.title, clock('start'), lastLine(id), st === 'needs' ? `<span class="p-mark p-mark-needs">${ic('handfill')}</span>` : st === 'running' ? `<span class="p-mark p-mark-run">${ic('bolt')}</span>` : '');
    });
    const e = D.hosts.find(h => h.id === projectOf(project).host).earlier[project];
    const sec = (cls, icon, label, rows) => rows ? `<h4 class="p-sec ${cls}">${icon ? ic(icon) : ''}${label}</h4><div class="p-group">${rows}</div>` : '';
    const n = sessionIds(project).reduce((k, id) => k + (D.pendingFor(id).length ? 1 : 0), 0), run = sessionIds(project).filter(id => D.statusOf(id) === 'running').length;
    return `<div class="p-scr" data-glow="${n ? 'needs' : 'amber'}">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to Projects" class="p-glass p-round"')}<span class="p-glass p-pair"><button type="button" data-go="compose:${project}" aria-label="New session">${ic('compose')}</button><span aria-hidden="true">${ic('search')}</span></span></div>
      <div class="p-body"><h3 class="p-large">${project}</h3>
        <p class="p-path" data-mark="${projectOf(project).forge ? 'repo' : 'folder'}" data-project="${project}">${ic(projectOf(project).forge ? repo() : 'folder')}${projectOf(project).path}</p>
        <p class="p-words">${n ? `<span class="c-needs">${n} need${n === 1 ? 's' : ''} you</span>` : ''}${run ? `<span class="c-run">${run} running</span>` : ''}</p>
        ${sec('c-needs', 'handfill', 'Needs you', by.needs)}${sec('c-run', 'bolt', 'Running', by.running)}${sec('', 'termfill', 'On the host', by.host)}
        ${sec('', '', 'Earlier', by.rest + row('', e[0], '', e[1], e[2], e[3]))}
      </div>${tabBar(s)}</div>`;
  }

  // One request, as the app's card shows it: what is asked, where it comes from, the exact command or change,
  // Deny and Approve. Approve asks for Face ID.
  function requestCard(s, key, where) {
    const r = D.requests[key], se = D.sessions[r.project];
    const place = where === 'inbox' ? `${esc(se.title)} · ${r.project} · just now` : 'just now';
    const head = `<div class="p-card-h">${art(D.artOf(r.key))}<div><b>${r.title}</b><small>${place}</small></div></div>`;
    const badges = (D.state.where[r.project] === 'terminal' ? `<span class="p-chip c-needs">${ic('termfill')}From ${esc(D.hostOf(key).name)} · Terminal</span>` : '') + (r.outside ? `<span class="p-chip c-danger">${ic('shield')}Runs outside sandbox</span>` : '');
    const labels = badges ? `<div class="p-chips">${badges}</div>` : '';
    if (r.kind === 'question') {
      const pick = s.picked[key];
      return `<article class="p-card" data-req="${key}">${head}${labels}
      <p class="p-card-note">Your answer goes to Claude Code and the session continues.</p>
      <p class="p-q">${esc(r.q)}</p>
      <div class="p-opts" role="radiogroup" aria-label="${esc(r.q)}">${r.options.map((o, i) => `<button type="button" role="radio" aria-checked="${pick === i}" data-pick="${key}:${i}"><i></i>${o[0]}</button>`).join('')}</div>
      <div class="p-card-acts"><button type="button" class="p-deny" data-deny="${key}">Decline</button><button type="button" class="p-approve" data-approve="${key}" data-how="submit" ${pick === undefined ? 'disabled' : ''}>${ic('faceid')}Send</button></div></article>`;
    }
    const shown = r.body.replace(/​/g, '⟨U+200B⟩');
    const lab = t => `<small class="p-well-l">${t}</small>`;
    const well = r.kind === 'fetch' ? `<div class="p-well"><span class="p-well-cap">${ic('globe')}${r.tool}</span>${lab('URL')}<code>${esc(r.body)}</code>${lab('Prompt')}<code>${esc(r.prompt)}</code></div>`
      : r.tool === 'Write' ? `<div class="p-well"><span class="p-well-cap">${ic('docplus')}${r.tool}</span>${lab('File')}<code>${esc(r.body)}</code>${lab('Content')}<code class="p-pre">${esc(r.content)}</code></div>`
      : r.kind === 'edit'
      ? `<div class="p-well"><span class="p-well-cap">${ic('pencil')}${r.tool}</span><code>${esc(r.body)}</code><code class="p-rm">− ${esc(r.rm)}</code><code class="p-ad">+ ${esc(r.add)}</code></div>`
      : r.kind === 'plan' ? `<p class="p-plan">${esc(shown.replace(/^# /, ''))}</p>`
      : `<div class="p-well"><span class="p-well-cap">${ic('termfill')}${r.tool}</span><code class="p-pre">${esc(shown)}</code></div>`;
    return `<article class="p-card" data-req="${key}">${head}${labels}${well}
      <div class="p-card-acts"><button type="button" class="p-deny" data-deny="${key}">${r.kind === 'plan' ? 'Keep planning' : 'Deny'}</button><button type="button" class="p-approve" data-approve="${key}" data-how="allow">${ic('faceid')}Approve</button></div>
      ${again(r, key)}</article>`;
  }
  // The grant for the session, as the app words it (ApprovalFlow.SessionAllowance): a command's rules, all edits for an
  // edit, nothing for a page.
  function again(r, key) {
    const rules = r.kind === 'command' ? r.allow || (r.rule ? [r.rule] : []) : [];
    if (!rules.length && r.kind !== 'edit') return '';
    return `<button type="button" class="p-again" data-approve="${key}" data-how="always"><b>${rules.length ? 'Don’t ask again this session' : 'Allow all edits this session'}</b>${
      rules.length ? `<code>${esc(rules.join(', '))}</code>` : ''}</button>`;
  }

  // A step of the session: what was done, the file or command under it, and the lines it changed.
  // Folded: the step in people's words, its path or command, an edit's counts. A tap unfolds it in place, as the app's
  // StepBlock does: an edit shows its lines (DiffLinesView), any other step its input and the first lines of its
  // output with "Show N more lines" (ToolStepDetails, 12 lines).
  const PREVIEW = 12;
  const json = o => '{\n' + Object.keys(o).sort().map(k => `  "${k}" : "${o[k]}"`).join(',\n') + '\n}';
  const inputOf = x => x.tool === 'Bash' ? x.cmd : x.tool === 'Read' ? json({ file_path: x.path }) : x.tool === 'Grep' ? json({ pattern: x.pattern, path: x.path }) : json({ url: x.url, prompt: x.prompt });
  function stepDetails(s, id, x) {
    if (x.diff) return `<div class="p-step-d"><div class="p-diff" tabindex="0" role="group" aria-label="Changed lines">${x.diff.map(r => `<span class="p-dl p-dl-${r[0]}"><i>${r[0] === 'add' ? '+' : r[0] === 'rm' ? '−' : ' '}</i>${esc(r[1]) || ' '}</span>`).join('')}</div></div>`;
    const out = x.out.join('\n').trim() ? x.out : [], all = s.all[id] || out.length <= PREVIEW, shown = all ? out : out.slice(0, PREVIEW);
    return `<div class="p-step-d"><small>Input</small><pre tabindex="0">${esc(inputOf(x))}</pre>${out.length ? `<small>Output</small><pre tabindex="0">${esc(shown.join('\n'))}</pre>` : ''}${all ? '' : `<button type="button" class="p-morelines" data-more="${id}">Show ${out.length - PREVIEW} more lines</button>`}</div>`;
  }
  function stepRow(s, id, x) {
    const i = D.stepInfo(x), open = !!s.open[id];
    return `<div class="p-step${open ? ' p-open' : ''}${s.unfold === id ? ' p-unfold' : ''}"><button type="button" class="p-step-h" data-step-id="${id}" aria-expanded="${open}">${ic(i.icon)}<span><b>${esc(i.title)}</b>${i.detail ? `<code>${esc(i.detail)}</code>` : ''}</span>${i.counts ? `<em class="p-delta"><i class="p-plus">+${i.counts[0]}</i> <i class="p-minus">−${i.counts[1]}</i></em>` : ''}${ic('chev', 'p-chev')}</button>${open ? stepDetails(s, id, x) : ''}</div>`;
  }
  const endRow = (icon, text, files) => `<div class="p-end"><span class="p-copy" aria-hidden="true">${ic('copy')}</span>${files ? `<span class="p-files">${ic('doc')}1 file <i class="p-plus">+${files[0]}</i> <i class="p-minus">−${files[1]}</i></span>` : ''}<span class="p-crunch">${icon}${text}</span></div>`;
  function logItem(s, id, e, n) {
    if (e.t === 'me') return `<p class="p-me">${esc(e.text)}</p>`;
    if (e.t === 'reply') return `<p class="p-say"${e.done ? '' : ' data-reply-live'}>${esc(e.text.slice(0, e.shown))}</p>`;
    if (e.t === 'end') return endRow('<i class="p-star">✻</i>', esc(e.text));
    const r = e.key && D.requests[e.key];
    if (!e.ok) return e.phone === 'Stopped' || (r && r.kind !== 'plan' && r.kind !== 'question') ? endRow(ic('stopc'), 'Stopped') : '';
    const step = r && D.stepOf(r);
    return step ? stepRow(s, id + ':a' + n, step) : '';
  }

  function chat(s, id) {
    const st = D.statusOf(id), se = D.session(id), where = D.state.where[id];
    // The still picture cannot scroll to the latest line, so it shows a shorter beginning.
    const steps = s.brief ? se.steps.slice(0, 2) : se.steps;
    const items = `${s.brief ? '' : `<p class="p-begin">${ic('flag')}Beginning of the session</p>`}${se.prompt ? `<p class="p-me">${esc(se.prompt.charAt(0).toUpperCase() + se.prompt.slice(1))}</p>` : ''}${se.intro ? `<p class="p-say">${esc(se.intro)}</p>` : ''}`
      + steps.map((x, i) => stepRow(s, id + ':' + i, x)).join('') + (se.mid && !s.brief ? `<p class="p-say">${esc(se.mid)}</p>` : '');
    const log = (D.state.log[id] || []).map((e, n) => logItem(s, id, e, n)).join('');
    const cards = D.pendingFor(id).map(k => requestCard(s, k, 'chat')).join('');
    const working = st === 'running';
    const line = st === 'needs' ? `<p class="p-line c-needs">${ic('handfill')}Waiting for you · ${waitWord(id)}</p>`
      : working ? `<p class="p-line"><span class="p-dots"><i></i><i></i><i></i></span>Thinking</p>`
      : st === 'background' ? `<p class="p-line c-upd">${ic('loop')}Background work · ${esc((D.noticesHere().find(n => n.session === id && n.kind === 'update') || { text: 'still running' }).text)}</p>` : '';
    const hostName = esc(D.hostOf(id).name);
    const item = (act, icon, t, d) => `<button type="button" role="menuitem" data-act="${act}" data-id="${id}">${ic(icon)}<span><b>${t}</b><small>${d}</small></span></button>`;
    const move = where === 'phone'
      ? (D.headless() ? '' : item('open', 'laptop', 'Open on Host', `Stops the phone run and opens it in Terminal on ${hostName}`))
      : item('takeover', 'phonein', 'Take over', 'Continue this terminal session on the phone');
    const menu = s.menu ? `<div class="p-pop p-menu" role="menu" aria-label="Session">${item('quiet', 'docs', 'Files', 'Created or changed by this session')}${item('quiet', 'grid', 'Skills &amp; tools', 'Skills, commands, MCP servers, agents')}<hr>${move}${item('quiet', 'branch', 'Fork', 'New session with this history; this one stays as is')}<hr>${item('quiet', 'clip', 'Copy session ID', 'To resume it in a terminal later')}</div>` : '';
    return `<div class="p-scr p-chat" data-glow="${st === 'needs' ? 'needs' : 'amber'}" data-edge="bottom" data-live="${working}">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to the sessions" class="p-glass p-round"')}
        <span class="p-glass p-title"><span class="p-ava p-ava-sm ${ringOf(st)}" aria-hidden="true">${se.emoji}</span><span><b>${esc(se.title)}</b>${stateWord(id)}</span></span>
        <span class="p-glass p-tools"><button type="button" class="p-ctx" data-sheet="usage" aria-label="Usage: conversation memory 38 % full"><svg viewBox="0 0 24 24" class="p-ring" aria-hidden="true"><circle cx="12" cy="12" r="8.500"/><circle cx="12" cy="12" r="8.500" pathLength="100" stroke-dasharray="38 100"/></svg>38%</button><button type="button" class="p-more" data-act="menu" aria-expanded="${s.menu}" aria-label="Session menu">${ic('dots')}</button></span></div>${menu}
      <div class="p-body p-stream" data-stream>${items}${log}${cards}${line}</div>
      ${composer(s, id, working && !s.draft)}</div>`;
  }
  const composer = (s, id, stop) => `<form class="p-composer" data-send="${id}"><span class="p-glass p-round p-add" aria-hidden="true">${ic('plus')}</span><span class="p-glass p-field"><input class="p-input" type="text" name="m" autocomplete="off" enterkeyhint="send" aria-label="Message Claude Code" placeholder="Message Claude Code" value="${esc(s.draft)}">${stop ? `<button type="button" class="p-stop" data-act="stop" data-id="${id}" aria-label="Stop the turn">${ic('stop')}</button>` : `<button type="submit" class="p-send${s.draft ? ' p-ready' : ''}" aria-label="Send the message">${ic('up')}</button>`}</span></form>`;

  // "New session": started from the phone, in a project the host already knows.
  function compose(s, project) {
    return `<div class="p-scr p-chat" data-glow="amber" data-edge="bottom">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to the sessions" class="p-glass p-round"')}
        <span class="p-glass p-title"><span class="p-ava p-ava-sm p-ava-new" aria-hidden="true">${ic('compose')}</span><span><b>New session</b><span>${project}</span></span></span><span class="p-glass p-round p-more" aria-hidden="true">${ic('dots')}</span></div>
      <div class="p-body p-new"><h3 class="p-large">${project}</h3>
        <p class="p-path" data-mark="${projectOf(project).forge ? 'repo' : 'folder'}" data-project="${project}">${ic(projectOf(project).forge ? repo() : 'folder')}${projectOf(project).path}</p>
        <p class="p-foot p-flat">Claude Code starts a new session in this folder on ${esc(host(s).name)}. Approvals come to this iPhone.</p></div>
      ${composer(s, 'compose:' + project, false)}</div>`;
  }

  function inbox(s) {
    const n = pending().length, list = D.noticesHere(), f = list.filter(x => x.kind === 'finished').length, other = list.length - f;
    // InboxWords: "2 need you · 1 finished", then the other notices; "Finished" while every notice is one, else "Recent".
    const parts = [n ? `${n} need${n === 1 ? 's' : ''} you` : '', f ? `${f} finished` : ''].filter(Boolean);
    if (other) parts.push(parts.length ? `${other} more` : `${other} recent`);
    const summary = parts.join(' · ');
    const cards = pending().map(k => requestCard(s, k, 'inbox')).join('');
    // InboxTab: every kind has its colour, its drawing and its headline; the one line under it is the host's.
    const KIND = { finished: ['', 'done', 'Claude Code finished'], failed: [' p-notice-bad', 'error', 'Session stopped'], update: [' p-notice-upd', 'update', 'Claude Code update'] };
    const one = x => `<article class="p-notice${KIND[x.kind][0]}">${art(D.noticeArt(x))}<div><small>${x.project} · ${esc(x.title)}<time>${x.ago}</time></small><b>${KIND[x.kind][2]}</b><span>${esc(x.kind === 'failed' ? x.headline : x.text)}</span></div><button type="button" class="p-x" data-act="dismiss" data-id="${x.id}" aria-label="Dismiss">${ic('x')}</button></article>`;
    const fin = list.length ? `<h4 class="p-sec p-plain">${other ? 'Recent' : 'Finished'}</h4>${list.map(one).join('')}` : '';
    const empty = !n && !list.length ? `<div class="p-empty"><span class="p-empty-art">${art('done', 4)}</span><b>Nothing needs you</b><span>Approvals, questions, plans and finished sessions from all your hosts show up here.</span></div>` : '';
    return `<div class="p-scr" data-glow="${n ? 'needs' : 'amber'}">
      <div class="p-bar p-bar-none"></div>
      <div class="p-body"><h3 class="p-large">Inbox</h3>${summary ? `<p class="p-summary ${n ? 'c-needs' : ''}">${summary}</p>` : ''}${cards}${fin}${empty}</div>${tabBar(s)}</div>`;
  }

  function hosts(s) {
    const card = h => `<button type="button" class="p-row p-hostrow" data-go="host:${h.id}">${ic(h.glyph, 'p-hostglyph')}
      <span class="p-row-main"><b>${esc(h.name)}</b><span class="p-row-sub"><span class="p-badge"><i class="p-dot"></i>Online</span><small>${esc(h.model)}</small></span></span>${ic('chev', 'p-chev')}</button>`;
    return `<div class="p-scr" data-glow="running">
      <div class="p-bar"><span></span>${glass(ic('gear', 'acc'), 'data-go="settings" aria-label="Settings" class="p-glass p-round"')}</div>
      <div class="p-body"><h3 class="p-large">Hosts</h3>
        <div class="p-group">${HOSTS.map(card).join('')}</div>
        <p class="p-foot">One iPhone per host. Pairing starts in Unibrow on the host.</p>
        <div class="p-group p-gap"><div class="p-row p-addrow" aria-hidden="true"><span class="p-addmark">${ic('plus')}</span><b>Pair another host</b></div></div>
      </div>${tabBar(s)}</div>`;
  }

  // A host's own screen: what it is and when it was seen. Choosing the current host is not done here
  // (that is the host button on Projects).
  function hostDetail(s, id) {
    const h = HOSTS.find(x => x.id === id), kv = (k, v) => `<div class="p-set-row p-kv"><span>${k}</span><small>${v}</small></div>`;
    return `<div class="p-scr" data-glow="running">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to Hosts" class="p-glass p-round"')}<b class="p-navt">${esc(h.name)}</b></div>
      <div class="p-body"><div class="p-hosthero">${ic(h.glyph, 'acc')}<b>${esc(h.name)}</b><span class="p-badge"><i class="p-dot"></i>Online</span></div>
        <div class="p-group">${kv('Model', esc(h.model))}${kv('Chip', esc(h.chip))}${kv('Last seen', 'Just now')}${kv('Paired', h.paired)}${kv('Unibrow', esc(CFGV.launch))}</div>
        <div class="p-group p-gap"><button type="button" class="p-set-row p-danger" data-act="quiet">Disconnect</button></div>
        <p class="p-foot">This iPhone forgets ${esc(h.name)} and deletes its keys; ${esc(h.name)} deletes its data from iCloud. Pairing again needs a new code from the host.</p>
      </div>${tabBar(s)}</div>`;
  }

  function settings(s) {
    const tile = (id, icon, label) => `<button type="button" role="radio" aria-checked="${s.theme === id}" data-theme="${id}">${ic(icon)}<span>${label}</span>${s.theme === id ? `<i>${ic('check')}</i>` : ''}</button>`;
    const alert = (id, title, text) => `<button type="button" class="p-set-row" role="radio" aria-checked="${s.alerts === id}" data-alerts="${id}"><span><b>${title}</b><small>${text}</small></span>${s.alerts === id ? ic('check', 'acc') : ''}</button>`;
    // The kinds group of 1.0.1 (the app's SettingsScreen.kindsSection): its titles, lines, order and switches.
    const KINDS = [['needs', ic('handfill'), 'Needs you', 'A request, a question or a plan waits for your answer.'],
      ['failed', ic('octx'), 'Failed', 'It stopped on an error.'],
      ['replied', '<i class="p-star">✻</i>', 'Replied, still working', 'It answered, but its agents or tasks go on. No sound, and at most one in 10 minutes per session.'],
      ['finished', ic('checkc'), 'Finished', 'It is done and nothing runs any more.']];
    const kind = ([id, mark, title, text]) => `<button type="button" class="p-set-row p-set-lead p-kind" role="switch" aria-checked="${s.kinds.includes(id)}" data-kind="${id}"><span class="p-symtile p-k-${id}">${mark}</span><span><b>${title}</b><small>${text}</small>${s.kindHint === id ? '<em class="p-kind-hint" role="status">One kind stays on. For none, choose Off above.</em>' : ''}</span><i class="p-sw" aria-hidden="true"></i></button>`;
    const link = (icon, title, href) => `<a class="p-set-row p-set-link" data-href="${href}">${ic(icon, 'acc')}<span>${title}</span>${ic('ext', 'p-ext')}</a>`;
    const bought = s.purchased;
    return `<div class="p-scr" data-glow="amber">
      <div class="p-bar">${glass(ic('back'), 'data-back aria-label="Back to Hosts" class="p-glass p-round"')}</div>
      <div class="p-body"><h3 class="p-large">Settings</h3>
        <h4 class="p-sec p-plain">Purchase</h4>
        <div class="p-group"><div class="p-set-row p-set-lead"><span class="p-symtile ${bought ? 'p-ok' : ''}">${ic(bought ? 'seal' : 'lock')}</span><span><b>${s.buying ? 'Purchasing…' : bought ? 'Purchased' : 'Not purchased'}</b><small>${bought ? 'Sessions and requests are open on every host you pair.' : 'Pairing is free. One purchase opens sessions and requests on every host you pair.'}</small></span></div>
          ${bought ? '' : '<button type="button" class="p-set-row p-set-act" data-sheet="purchase">See What’s Included</button>'}
          <button type="button" class="p-set-row p-set-act" data-act="restore">Restore Purchases</button></div>
        <h4 class="p-sec p-plain">Appearance</h4>
        <div class="p-tiles" role="radiogroup" aria-label="Appearance">${tile('system', 'half', 'System')}${tile('light', 'sun', 'Light')}${tile('dark', 'moon', 'Dark')}</div>
        <h4 class="p-sec p-plain">Notifications</h4>
        <div class="p-group" role="radiogroup" aria-label="Which requests alert">
          ${alert('all', 'All sessions', 'Sessions you run from this iPhone and sessions in a terminal on your macOS host.')}
          ${alert('phone', 'Sessions from this iPhone only', 'Only sessions you run from this iPhone. A terminal session asks on the macOS host.')}
          ${alert('off', 'Off', 'No banners and no sounds.')}</div>
        ${s.alerts === 'off' ? '<p class="p-foot">The Inbox, the number on the app icon and the Live Activity still show every request.</p>' : `<h4 class="p-sec p-plain">Notify me about</h4>
        <div class="p-group" role="group" aria-label="Notify me about">${KINDS.map(kind).join('')}</div>
        <p class="p-foot">This chooses banners only. The Inbox and the Live Activity show everything, and the number on the app icon counts every request, whatever you choose here.</p>`}
        <h4 class="p-sec p-plain">About</h4>
        <div class="p-group">${link('hand', 'Privacy Policy', 'privacy/')}${link('doc', 'Terms of Use', 'terms/')}
          <a class="p-set-row p-set-link" data-href="support/">${ic('mail', 'acc')}<span>Support<small class="acc">support@getunibrow.app</small></span><em>Copy</em></a>
          <div class="p-set-row p-set-link">${ic('info', 'p-mute')}<span>Version</span><small>${esc(CFGV.iphone)}</small></div></div>
        <div class="p-about"><img src="${ICON}" alt="" width="44" height="44"><b>Unibrow</b><p>Unibrow is an independent app. It is not affiliated with, endorsed by or sponsored by Anthropic. Claude and Claude Code are trademarks of Anthropic, PBC.</p></div>
      </div>${tabBar(s)}</div>`;
  }

  function usageSheet(s) {
    const left = s.usageSide === 'left';
    const bar = (label, pct, reset) => `<div class="p-meter"><div><b>${label} · ${left ? 100 - pct : pct} % ${left ? 'left' : 'used'}</b></div><span class="p-track"><i style="width:${left ? 100 - pct : pct}%"></i></span><small>${reset}</small><small class="p-pace">${ic('pace')}At this pace it lasts until it resets</small></div>`;
    return `<div class="p-sheet" role="dialog" aria-label="Usage"><span class="p-grab" aria-hidden="true"></span>
      <div class="p-sheet-h"><b>Usage</b><button type="button" class="p-glass p-done" data-close>Done</button></div>
      <div class="p-sheet-b"><h4 class="p-sec p-plain">This conversation</h4>
        <div class="p-group p-pad"><div class="p-meter"><div><b>Conversation memory 38 % full</b></div><span class="p-track"><i style="width:38%"></i></span><small>76k of 200k tokens</small></div></div>
        <p class="p-foot">When it is full, Claude Code summarises the conversation to make room.</p>
        <h4 class="p-sec p-plain">Pro plan</h4>
        <div class="p-group p-pad"><div class="p-seg" role="radiogroup" aria-label="Show"><button type="button" role="radio" aria-checked="${!left}" data-side="used">Used</button><button type="button" role="radio" aria-checked="${left}" data-side="left">Left</button></div>
          ${bar('5-hour limit', 42, 'resets in 2 h 10 min')}${bar('Weekly limit', 18, 'resets in 2 d 22 h')}</div>
        <p class="p-foot">Shared by every session on this account. Updated 3 min ago.</p>
      </div></div>`;
  }

  function purchaseSheet(s) {
    const item = (icon, t, d) => `<li>${ic(icon)}<span><b>${t}</b><small>${d}</small></span></li>`;
    return `<div class="p-sheet p-full" role="dialog" aria-label="Purchase">
      <div class="p-sheet-h"><button type="button" class="p-glass p-round" data-close aria-label="Close">${ic('x')}</button><b>Purchase</b><span></span></div>
      <div class="p-sheet-b"><div class="p-buy-h"><img src="${ICON}" alt="" width="52" height="52"><b>Keep Claude Code working while you’re away</b></div>
        <p class="p-buy-sub">A one-time purchase for every host you pair. No subscription, no account.</p>
        <ul class="p-buy-list">${item('hand', 'Answer when it asks', 'Permission requests no longer wait until you’re back. Approve with Face ID.')}${item('chat', 'See what it is doing', 'Read any session in your projects and follow a running one live as it works.')}${item('compose', 'Start the next task', 'Start a new session or send a message to an open one, in any project on your host.')}${item('lock', 'No servers of ours', 'Your sessions travel through your own private iCloud.')}</ul>
        <button type="button" class="p-buy" data-act="buy" ${s.buying ? 'disabled' : ''}>${s.buying ? 'Purchasing…' : 'Buy for $14.99'}</button>
        <p class="p-buy-note">Charged once to your Apple Account. Nothing renews.</p>
        <button type="button" class="p-link" data-act="restore">Restore Purchases</button>
        <p class="p-buy-legal"><a data-href="terms/">Terms of Use</a><a data-href="privacy/">Privacy Policy</a></p>
      </div></div>`;
  }

  // The Live Activity: on the Lock Screen and, opened, in the Dynamic Island. It exists only while something waits.
  // The Lock Screen and Home Screen wallpaper: our own drawing. Broad sheets that overlap like curved glass, each with
  // a thin lit edge, in the ember palette; dark at the top so the clock reads, the light sits low on the left.
  const WALL = `<svg class="p-wall" viewBox="0 0 440 956" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs>
    <linearGradient id="pw-0" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3b1a0a"/><stop offset=".5" stop-color="#1d0d07"/><stop offset="1" stop-color="#0b0605"/></linearGradient>
    <radialGradient id="pw-g" cx="0" cy=".42" r=".8"><stop offset="0" stop-color="#f89a22" stop-opacity=".62"/><stop offset=".45" stop-color="#c2500f" stop-opacity=".2"/><stop offset="1" stop-color="#c2500f" stop-opacity="0"/></radialGradient>
    <linearGradient id="pw-a" x1=".1" y1="0" x2=".7" y2="1"><stop offset="0" stop-color="#6b2f10"/><stop offset=".55" stop-color="#3a180a"/><stop offset="1" stop-color="#1a0b06"/></linearGradient>
    <linearGradient id="pw-b" x1="0" y1=".1" x2="1" y2=".9"><stop offset="0" stop-color="#e8801a" stop-opacity=".9"/><stop offset=".35" stop-color="#8a3a10"/><stop offset="1" stop-color="#2a1108"/></linearGradient>
    <linearGradient id="pw-c" x1=".9" y1="0" x2=".2" y2="1"><stop offset="0" stop-color="#b9560f"/><stop offset=".4" stop-color="#5a240c"/><stop offset="1" stop-color="#170a06"/></linearGradient>
    <linearGradient id="pw-d" x1="0" y1="0" x2=".9" y2="1"><stop offset="0" stop-color="#ffb347" stop-opacity=".85"/><stop offset=".3" stop-color="#a8480f"/><stop offset="1" stop-color="#1c0c06"/></linearGradient>
    <linearGradient id="pw-e" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffe2b8" stop-opacity=".1"/><stop offset=".45" stop-color="#ffe9cc" stop-opacity=".95"/><stop offset="1" stop-color="#ffd9a6" stop-opacity=".15"/></linearGradient>
    <filter id="pw-s" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="14"/></filter>
    <linearGradient id="pw-t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#090403" stop-opacity=".7"/><stop offset=".3" stop-color="#090403" stop-opacity=".12"/><stop offset=".62" stop-color="#090403" stop-opacity="0"/><stop offset="1" stop-color="#090403" stop-opacity=".66"/></linearGradient>
    </defs>
    <rect width="440" height="956" fill="url(#pw-0)"/><rect width="440" height="956" fill="url(#pw-g)"/>
    <g fill="#060302" opacity=".55" filter="url(#pw-s)"><path d="M470 150C380 250 300 250 200 330S20 520-30 640V990H470Z"/><path d="M-30 520C90 480 190 560 290 640S420 800 470 800V990H-30Z"/><path d="M470 520C400 640 290 690 210 790S150 920 130 990H470Z"/></g>
    <path fill="url(#pw-a)" d="M470 120C390 230 300 240 200 316S10 500-30 610V990H470Z"/><path fill="none" stroke="url(#pw-e)" stroke-width="1.6" d="M470 120C390 230 300 240 200 316S10 500-30 610"/>
    <path fill="url(#pw-b)" d="M-30 486C90 450 196 530 294 610S420 770 470 772V990H-30Z"/><path fill="none" stroke="url(#pw-e)" stroke-width="1.8" d="M-30 486C90 450 196 530 294 610S420 770 470 772"/>
    <path fill="url(#pw-c)" d="M470 486C404 616 296 664 214 764S150 900 128 990H470Z"/><path fill="none" stroke="url(#pw-e)" stroke-width="1.5" d="M470 486C404 616 296 664 214 764S150 900 128 990"/>
    <path fill="url(#pw-d)" opacity=".8" d="M-30 742C60 730 130 790 176 860S214 960 222 990H-30Z"/><path fill="none" stroke="url(#pw-e)" stroke-width="1.4" d="M-30 742C60 730 130 790 176 860S214 960 222 990"/>
    <rect width="440" height="956" fill="url(#pw-t)"/></svg>`;
  function liveCard(s, mode) {
    const key = pending()[0];
    if (!key) return '';
    const r = D.requests[key], n = pending().length;
    return `<div class="p-live ${mode}"><div class="p-live-top">${art(D.artOf(r.key))}<span class="p-count">${n}</span></div>
      <small>${r.project} · ${esc(D.sessions[r.project].title)}${n > 1 ? ` · +${n - 1} more` : ''}</small><span class="p-live-t"><b>${r.live}</b>${r.outside ? '<i>Outside sandbox</i>' : ''}</span>
      ${r.kind === 'question' ? `<span class="p-live-q">${esc(r.q)}</span><button type="button" class="p-live-open" data-act="unlock" data-to="inbox">Answer…</button>`
        : `<code>${esc(firstLine(key))}</code><div class="p-live-acts"><button type="button" class="p-live-deny" data-deny="${key}">Deny</button><button type="button" class="p-live-ok" data-approve="${key}" data-how="allow">Approve</button></div>`}</div>`;
  }
  const alertCard = (title = 'Your agent needs you', body = 'Tap to review and answer.', when = 'now') => `<button type="button" class="p-alert" data-act="unlock" data-to="inbox"><img src="${ICON}" alt="" width="38" height="38"><span><b>${title}</b><small>${body}</small></span><time>${when}</time></button>`;
  // The banner of each kind the person can choose (iPhone app 1.0.1): the app's own fixed texts (NoticeAlerts.swift).
  // Newest on top, as the Lock Screen lists them. One list for every drawn Lock Screen, so they cannot drift.
  const KIND_ALERTS = [['needs', 'Your agent needs you', 'Tap to review and answer.', 'now'], ['failed', 'Your agent stopped on an error', 'Tap to see what happened.', '1m ago'],
    ['finished', 'Your agent finished', 'Tap to read the result.', '4m ago'], ['replied', 'Your agent replied', 'Work goes on in the background.', '6m ago']];
  const kindStack = only => KIND_ALERTS.filter(([k]) => !only || only.includes(k)).map(([k, t, b, w]) => `<div class="p-slot p-slot-${k}">${alertCard(t, b, w)}</div>`).join('');
  const lock = s => `<div class="p-scr p-lock">${WALL}<div class="p-lock-clock" aria-hidden="true">${clock('day')}${clock('time', 'b')}</div><div class="p-lock-stack">${s.alertPair ? kindStack() : s.alertKinds ? kindStack(s.alertKinds) : pending().length ? alertCard() : ''}${s.alertOnly ? '' : liveCard(s, 'p-lockcard')}</div><button type="button" class="p-home" data-act="home" aria-label="Go to the Home Screen"></button></div>`;
  const island = s => {
    const key = pending()[0], r = key && D.requests[key];
    return `<div class="p-scr p-homescr">${WALL}<div class="p-icons" aria-hidden="true">${'<i></i>'.repeat(20)}</div><div class="p-dock" aria-hidden="true"><i></i><i></i><i></i><button type="button" class="p-appicon" data-act="unlock" tabindex="-1"><img src="${ICON}" alt="" width="60" height="60"></button></div>
      ${!r ? '' : s.islandOpen ? `<div class="p-di p-di-open">${liveCard(s, 'p-di-card')}</div><button type="button" class="p-di-scrim" data-act="island" aria-label="Close the activity"></button>`
        : `<button type="button" class="p-di" data-act="island" aria-label="${r.live}: open the activity">${art(D.artOf(r.key), 1)}<span class="p-count">${pending().length}</span></button>`}
      <button type="button" class="p-home" data-act="unlock" aria-label="Open Unibrow"></button></div>`;
  };
  const faceid = s => s.faceid ? `<div class="p-faceid p-fid-${s.faceid}" role="status"><span>${ic(s.faceid === 'ok' ? 'check' : 'faceid')}</span><b>Face ID</b></div>` : '';

  function screenKey(s) { return s.cover || top(s) || s.tab; }
  function screen(s) {
    const k = screenKey(s), name = k.split(':')[0];
    if (name === 'sessions') return sessions(s, arg(k));
    if (name === 'chat') return chat(s, arg(k));
    if (name === 'compose') return compose(s, arg(k));
    if (name === 'host') return hostDetail(s, arg(k));
    return ({ projects, inbox, hosts, settings, lock, island })[name](s);
  }
  // Which of the page's captions (the list beside the phone, if there is one) the phone is showing now.
  function momentOf(s) {
    if (s.sheet === 'purchase') return 'purchase';
    if (s.sheet === 'usage') return 'usage';
    const k = screenKey(s), name = k.split(':')[0];
    if (name === 'chat') return D.pendingFor(arg(k)).length ? 'approve' : 'chat';
    return ({ projects: 'sessions', sessions: 'sessions', compose: 'chat', inbox: 'inbox', hosts: 'hosts', settings: 'settings', lock: 'lock', island: 'lock', host: 'hosts' })[name];
  }
  // Versions drawn inside the iPhone app come from the config: a paired host runs the launch version at least.
  const CFGV = (c => ({ launch: (c.versions || {}).launch || '', iphone: c.iphoneVersion || '' }))((typeof window !== 'undefined' && window.UNIBROW) || {});
  let ICON = 'assets/icon-256.png';
  // The still that is in the page before this script runs, and stays without it: the Inbox with two requests.
  const still = (icon, shot) => {
    if (icon) ICON = icon;
    const s = fresh(); D.state.pending.push('bash', 'edit');
    if (shot === 'sessions') { s.tab = 'projects'; s.stack = ['sessions:payments-api']; }
    if (shot === 'chat') { s.tab = 'projects'; s.stack = ['chat:payments-api']; s.brief = true; }
    if (shot === 'lock') { s.cover = 'lock'; s.alertOnly = true; s.alertKinds = ['needs', 'failed', 'finished', 'replied']; }   // the picture among the three iPhones on Home
    if (shot === 'alerts') { s.cover = 'lock'; s.alertPair = true; }
    const h = (shot === 'alerts' ? '<span class="p-island-hw"></span>' : shot === 'lock' ? '' : statusBar()) + `<div class="p-layer">${screen(s)}</div>`;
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
      const held = s.hold && old && key === lastKey && old.querySelector('[data-stream]') ? old.querySelector('[data-stream]').scrollTop : null;
      s.hold = false;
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
      lastKey = key; lastDepth = depth; s.unfold = null;
      root.dataset.cover = s.cover || '';
      bar.classList.toggle('p-light', !!s.cover);
      bar.classList.toggle('p-hide', s.cover === 'lock');
      // Sheets and Face ID live above the screens.
      const want = s.sheet || '';
      if (over.dataset.sheet !== want) {
        over.dataset.sheet = want;
        over.innerHTML = want ? `<button type="button" class="p-scrim" data-close aria-label="Close"></button>${want === 'usage' ? usageSheet(s) : purchaseSheet(s)}<div class="p-fid"></div>` : '<div class="p-fid"></div>';
      } else if (want) {
        const sh = over.querySelector('.p-sheet'), at = sh.querySelector('.p-sheet-b').scrollTop;
        const tmp = document.createElement('div'); tmp.innerHTML = want === 'usage' ? usageSheet(s) : purchaseSheet(s);
        tmp.firstElementChild.classList.add('p-still'); sh.replaceWith(tmp.firstElementChild);
        over.querySelector('.p-sheet-b').scrollTop = at;
      }
      over.querySelector('.p-fid').innerHTML = faceid(s);
      layer.inert = !!s.sheet || !!s.faceid;
      const stream = layer.querySelector('.p-scr:last-child [data-stream]');
      if (stream) stream.scrollTop = held === null ? stream.scrollHeight : held;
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
      if (id.indexOf('compose:') === 0) { s.stack[s.stack.length - 1] = 'chat:' + D.host.freshId; D.newSession(arg(id), text, 'phone'); }
      else D.send(id, text, 'phone');
      paint();
    }
    const home = () => { s.alertOnly = false; s.cover = null; s.sheet = null; s.menu = false; s.hostMenu = false; s.islandOpen = false; };
    const go = {
      hosts() { home(); s.tab = 'hosts'; s.stack = []; },
      sessions() { home(); D.setHost('mbp', 'phone'); s.tab = 'projects'; s.stack = ['sessions:payments-api']; },
      chat() { home(); D.setHost('mbp', 'phone'); s.tab = 'projects'; s.stack = ['sessions:payments-api', 'chat:payments-api']; },
      approve() { if (!D.pendingHere().length) D.play(1); const p = D.requests[D.pendingHere()[0]].project; home(); s.tab = 'projects'; s.stack = ['sessions:' + p, 'chat:' + p]; },
      inbox() { if (!pending().length) D.play(1); home(); s.tab = 'inbox'; s.stack = []; },
      // Shown beside "No project or command in it": the alert alone, with its fixed text. The Live Activity is a different thing.
      lock() { if (!pending().length) D.play(1); home(); s.cover = 'lock'; s.alertOnly = true; },
      usage() { go.chat(); s.sheet = 'usage'; },
      settings() { home(); s.tab = 'hosts'; s.stack = ['settings']; },
      purchase() { go.settings(); s.purchased = false; s.buying = false; s.sheet = 'purchase'; }
    };
    function moment(m) { clear(); go[m](); paint(m === 'lock' ? 'fade' : undefined); }

    // The store changed (here, on the host, or by the story playing): show it.
    D.on(ev => {
      if (ev.type === 'touch' || ev.type === 'step' || ev.type === 'auto-host') return;
      if (ev.type === 'host') {
        // The host changed (a tab beside the phone, or the picker here): the phone is on that host's projects.
        clear(); s.faceid = null; s.menu = false; s.hostMenu = false; s.draft = '';
        if (s.tab === 'projects') s.stack = [];
        else if (ev.source !== 'phone' && linked && !s.cover && !s.sheet) { s.tab = 'projects'; s.stack = []; }
        return paint('fade');
      }
      if (ev.type === 'stream') { const p = layer.querySelector('.p-scr:last-child [data-reply-live]'); if (p && screenKey(s) === 'chat:' + ev.project) { p.textContent = ev.reply.text.slice(0, ev.reply.shown); const st = p.closest('[data-stream]'); st.scrollTop = st.scrollHeight; } return; }
      if (ev.type === 'auto') {
        // The story asks this iPhone to do the step itself, so the visitor sees where it is done.
        if (!linked || ev.handled || s.faceid) return;
        ev.handled = true; clear(); home();
        if (ev.act === 'answer') { s.tab = 'inbox'; s.stack = []; if (ev.pick !== undefined) later(() => { s.picked[ev.key] = ev.pick; paint(); }, 500); paint(); later(() => resolve(ev.key, ev.how === 'allow' && D.requests[ev.key].kind === 'question' ? 'submit' : ev.how), 1100); }
        else if (ev.act === 'new') { s.tab = 'projects'; s.stack = ['sessions:' + ev.project]; paint();
          later(() => { s.stack.push('compose:' + ev.project); s.draft = ''; paint(); }, 800);
          later(() => { s.draft = ev.text; paint(); }, 1700);
          later(() => { const f = layer.querySelector('.p-scr:last-child form[data-send]'); if (f && top(s).indexOf('compose:') === 0) send(f); }, 2500); }
        else { s.tab = 'projects'; s.stack = ['sessions:' + D.projectOf(ev.project || ev.id), 'chat:' + (ev.project || ev.id)]; paint();
          later(() => { s.menu = true; paint(); }, 900);
          later(() => { s.menu = false; if (ev.act === 'takeover') D.takeOver(ev.project, 'phone'); else D.openOnHost(ev.id, 'phone'); paint(); }, 2000); }
        return;
      }
      if (ev.type === 'reset') { clear(); s.faceid = null; s.picked = {}; s.menu = false; s.open = {}; s.all = {}; if (top(s) === 'chat:' + D.host.freshId || top(s).indexOf('compose:') === 0) s.stack = []; if (linked && !D.busy()) { home(); s.tab = 'inbox'; s.stack = []; } }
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
      else if (d.host) { s.hostMenu = false; if (d.host !== D.host.id) return D.setHost(d.host, 'phone'); }
      else if (d.stepId) { s.open[d.stepId] = !s.open[d.stepId]; s.unfold = s.open[d.stepId] ? d.stepId : null; s.hold = true; }
      else if (d.more) { s.all[d.more] = true; s.hold = true; }
      else if (d.theme) s.theme = d.theme;
      else if (d.alerts) { s.alerts = d.alerts; s.kindHint = null; }
      else if (d.kind) {
        // The app's rule (PhoneSettings.turn): the last kind that is on stays on, and the row says why.
        const on = s.kinds.includes(d.kind);
        if (on && s.kinds.length === 1) s.kindHint = d.kind;
        else { s.kinds = on ? s.kinds.filter(k => k !== d.kind) : s.kinds.concat(d.kind); s.kindHint = null; }
        s.hold = true;
      }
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
      else if (d.act === 'quiet') { /* drawn as in the app; the demo has nothing behind it */ }
      else if (d.act === 'takeover') { D.takeOver(d.id, 'phone'); say('Taken over: the session continues on the iPhone'); }
      else if (d.act === 'open') { D.openOnHost(d.id, 'phone'); say('Opened on the host: the session continues in Terminal'); }
      else if (d.act === 'stop') D.stop(d.id, 'phone');
      else if (d.act === 'dismiss') D.dismiss(d.id, 'phone');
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
