/* One clock for every screen drawn on the page: the menu bars, the iPhone's status bar, its Lock Screen and its lists, and the
   day the Activity grid ends with. The visitor's own time and time zone; English names, as the page is in English.
   Twelve hours, and the month first, only where the browser's language says so and the time zone is of a place that does so: an
   American English browser in Kyiv most likely sits on a computer that shows 18:25. In doubt 24 hours and the day first. Nothing is sent or stored. Changes on the minute, rests in a hidden tab.
   For pictures and checks: set window.UNIBROW_NOW = '2026-12-17T09:41' before the page's scripts, and it stands still. */
window.UnibrowClock = (() => {
  const WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'], MO = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const held = window.UNIBROW_NOW ? new Date(window.UNIBROW_NOW) : null, now = () => held || new Date(), began = now();
  const TWELVE = /^(America|US|Canada|Australia)\/|^Pacific\/(Honolulu|Auckland)$|^Asia\/(Kolkata|Calcutta|Manila)$/, MONTH = /^(America|US|Canada)\/|^Pacific\/Honolulu$|^Asia\/Manila$/;
  let twelve = false, dayFirst = true;
  try {
    const of = o => new Intl.DateTimeFormat(navigator.language || 'en-US', o), parts = of({ day: 'numeric', month: 'short' }).formatToParts(began).map(p => p.type);
    o = of({ hour: 'numeric' }).resolvedOptions(), zone = o.timeZone || '';
    twelve = !!o.hour12 && TWELVE.test(zone); dayFirst = !(parts.indexOf('month') < parts.indexOf('day') && MONTH.test(zone));
  } catch {}
  document.documentElement.classList.toggle('h12', twelve);   // the menu bar keeps more room for it (rig.css)
  const date = d => dayFirst ? `${d.getDate()} ${MO[d.getMonth()]}` : `${MO[d.getMonth()]} ${d.getDate()}`;
  const time = d => `${twelve ? d.getHours() % 12 || 12 : String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  const KINDS = { day: d => `${WD[d.getDay()]} ${date(d)}`, time, half: d => twelve ? (d.getHours() < 12 ? ' AM' : ' PM') : '', start: () => time(began) };
  const text = kind => KINDS[kind](now());
  const fill = () => document.querySelectorAll('[data-clock]').forEach(e => { const t = text(e.dataset.clock); if (e.textContent !== t) e.textContent = t; });
  let wait = 0;
  function run() {
    clearTimeout(wait); if (document.hidden) return;
    fill(); if (!held) wait = setTimeout(run, 60000 - Date.now() % 60000 + 40);
  }
  document.addEventListener('visibilitychange', run);
  run();
  // Today as the Activity grid counts days, and a day of the demo's past ("25 Nov", written down on 7 December) moved along with it.
  const today = Date.UTC(began.getFullYear(), began.getMonth(), began.getDate());
  const past = s => { const [d, m, y] = s.split(' '), t = new Date(Date.UTC(+(y || 2026), MO.indexOf(m), +d) + today - Date.UTC(2026, 11, 7)); const n = t.getUTCDate(), w = MO[t.getUTCMonth()], a = t.getUTCFullYear(); return dayFirst ? `${n} ${w}${y ? ' ' + a : ''}` : `${w} ${n}${y ? ', ' + a : ''}`; };
  return { text, today, past };
})();
