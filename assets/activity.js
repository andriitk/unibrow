/* Activity, as ActivityGridView draws it: the half year's tokens, Daily / Weekly / Cumulative, 26 weeks of squares, and
   under them the total or the card of what is pointed at. By day a square's colour follows the day's prompts (1 to 4, in
   equal steps up to the busiest day); by week and added up a column is a bar that fills from the bottom.
   UnibrowActivity(role) makes one: 'menu' for the drawn menu, anything else for the page, where the arrow keys work too.
   The counts are made up, and the same on every load of a day. "Today" is the day on the menu bar's clock (clock.js). */
window.UnibrowActivity = (() => {
  const DAY = 864e5, WEEKS = 26, TODAY = window.UnibrowClock ? UnibrowClock.today : Date.UTC(2026, 11, 17), FIRST = TODAY - (new Date(TODAY).getUTCDay() + 6) % 7 * DAY - 7 * (WEEKS - 1) * DAY;
  const WD = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'], MO = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  let seed = 20261119;
  const rnd = () => { seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const weeks = [...Array(WEEKS)].map((_, c) => [...Array(7)].map((_, r) => {
    const t = FIRST + (c * 7 + r) * DAY, ramp = (c * 7 + r) / (WEEKS * 7), weekend = r > 4, a = rnd(), b = rnd(), d = rnd(), e = rnd();
    if (t > TODAY) return null;
    const off = a < (weekend ? .9 - .4 * ramp : .5 - .42 * ramp), p = off ? 0 : Math.max(1, Math.round((weekend ? .35 : 1) * (9 + 46 * ramp * ramp) * (.3 + .7 * b)));
    return { t, p, tools: Math.round(p * (5 + 5 * d)), sessions: p && Math.max(1, Math.round(p / (5 + 4 * e))), tokens: Math.round(p * (45e3 + 55e3 * d)), out: Math.round(p * (45e3 + 55e3 * d) * (.07 + .1 * e)), active: p ? 1 : 0 };
  }));
  const add = list => list.reduce((x, d) => ({ p: x.p + d.p, tools: x.tools + d.tools, tokens: x.tokens + d.tokens, out: x.out + d.out, active: x.active + d.active }), { p: 0, tools: 0, tokens: 0, out: 0, active: 0 });
  const day = t => { const d = new Date(t); return `${MO[d.getUTCMonth()]} ${d.getUTCDate()}`; };
  const num = n => n.toLocaleString('en-US'), many = (n, w) => [num(n), n === 1 ? w : w + 's'];
  const short = n => n >= 999500 ? short1(n / 1e6) + 'M' : n >= 1e3 ? short1(n / 1e3) + 'K' : String(n), short1 = v => v >= 9.95 ? String(Math.round(v)) : v.toFixed(1).replace('.0', '');
  const tok = n => short(n) + ' tokens';
  // Input (what went in new, with what was written to the cache) and output, as two labels and a bar parted as they are.
  const split = v => { const part = (n, x) => `<span>${n} <b>${short(x)}</b></span>`; return `${part('Input', v.tokens - v.out)}<i class="act-bar" style="--o:${(v.out / v.tokens * 100).toFixed(1)}%"><i class="l2"></i><i class="l4"></i></i>${part('Output', v.out)}`; };
  const said = v => `input ${short(v.tokens - v.out)}, output ${short(v.out)}`;
  const real = weeks.map(w => w.filter(Boolean)), days = real.flat(), byWeek = real.map(add), upTo = real.map((_, c) => add(real.slice(0, c + 1).flat())), total = upTo[WEEKS - 1];
  const step = (v, top, n) => v ? Math.min(n, Math.ceil(v * n / top)) : 0, busiest = Math.max(...days.map(d => d.p)), bestWeek = Math.max(...byWeek.map(w => w.p));
  const headline = `${num(total.p)} prompts in the last ${WEEKS} weeks`;
  // What pointing at a square says. More than a day says its active days: a session would count once for every day it ran.
  function detail(mode, c, r) {
    const v = mode === 'daily' ? weeks[c][r] : mode === 'weekly' ? byWeek[c] : upTo[c], w = real[c], end = w[w.length - 1].t;
    if (!v) return null;
    return { title: mode === 'daily' ? `${WD[new Date(v.t).getUTCDay()]}, ${day(v.t)}` : mode === 'weekly' ? `${day(w[0].t)} – ${day(end)}` : `Up to ${day(end)}`,
      v, tokens: v.p ? tok(v.tokens) : 'No activity', counts: !v.p ? [] : [many(v.p, 'prompt'), many(v.tools, 'tool call'), mode === 'daily' ? many(v.sessions, 'session') : many(v.active, 'active day')] };
  }
  // A month's name over the week its first day is in, at least three columns from the one before.
  const months = [];
  real.forEach((w, c) => { const s = w.find(d => new Date(d.t).getUTCDate() === 1); if (s && c < WEEKS - 1 && (!months.length || c - months[months.length - 1][0] >= 3)) months.push([c, MO[new Date(s.t).getUTCMonth()]]); });
  const summary = `Activity, the last ${WEEKS} weeks: ${num(total.p)} prompts on ${total.active} days. ${tok(total.tokens)}: ${said(total)}.`;

  return role => {
    const menu = role === 'menu', root = document.createElement('div'), $ = s => root.querySelector(s);
    root.className = 'act'; let mode = 'daily', at = null;
    root.innerHTML = `<div class="act-t"><b>${tok(total.tokens)}</b><div class="act-sw" role="group" aria-label="Show activity">${['Daily', 'Weekly', 'Cumulative'].map(m =>
      `<button type="button" data-k="act:${m.toLowerCase()}" ${menu ? 'role="menuitemradio" tabindex="-1"' : ''}>${m}</button>`).join('')}</div></div>
      <div class="act-x"><div class="act-in"><div class="act-m" aria-hidden="true">${months.map(([c, t]) => `<span style="--n:${c}">${t}</span>`).join('')}</div>
        <div class="act-g"><div class="act-w" aria-hidden="true"><span>Mon</span><span>Wed</span><span>Fri</span></div>
          <div class="act-c" ${menu ? 'role="img"' : 'role="group" tabindex="0"'} aria-label="${summary}${menu ? '' : ' Arrow keys read it day by day.'}">${weeks.map(w => w.map(() => '<i></i>').join('')).join('')}</div></div></div></div>
      <div class="act-f"><div class="act-r"><span>${headline}</span><span class="act-l" aria-hidden="true">Less<i></i><i class="l1"></i><i class="l2"></i><i class="l3"></i><i class="l4"></i>More</span></div><div class="act-s" aria-hidden="true">${split(total)}</div><div class="act-k" aria-hidden="true"></div></div>${menu ? '' : '<p class="sr" aria-live="polite"></p>'}`;
    const grid = $('.act-c'), cells = [...grid.children], card = $('.act-k');
    function draw() {
      root.dataset.mode = mode; point(null);
      root.querySelectorAll('.act-sw button').forEach(b => b.setAttribute(menu ? 'aria-checked' : 'aria-pressed', String(b.dataset.k === 'act:' + mode)));
      cells.forEach((el, i) => {
        const c = Math.floor(i / 7), r = i % 7, d = weeks[c][r];
        if (mode === 'daily') el.className = d ? 'l' + step(d.p, busiest, 4) + (d.t === TODAY ? ' today' : '') : 'none';
        else el.className = 7 - r <= (mode === 'weekly' ? step(byWeek[c].p, bestWeek, 7) : step(upTo[c].p, total.p, 7)) ? 'l4' : 'l0';
      });
    }
    function point(i, read) {
      const c = Math.floor(i / 7), d = i === null ? null : detail(mode, c, i % 7);
      at = d ? i : null;
      root.classList.toggle('on', !!d);
      cells.forEach((el, j) => el.classList.toggle('at', !!d && (mode === 'daily' ? j === i : Math.floor(j / 7) === c)));
      if (!d) return;
      card.innerHTML = `<div><p><span>${d.title}</span><b${d.counts.length ? '' : ' class="none"'}>${d.tokens}</b></p>${d.counts.map(([n, w]) => `<p><b>${n}</b><span>${w}</span></p>`).join('')}</div>${d.v.p ? `<div class="act-s">${split(d.v)}</div>` : ''}`;
      // The small arrow stands under the square's column. (Rectangles, not offsets: the grid may be scrolled sideways.)
      const b = cells[c * 7].getBoundingClientRect(), f = card.getBoundingClientRect(), z = f.width / card.offsetWidth || 1;
      card.style.setProperty('--x', Math.min(card.offsetWidth - 14, Math.max(14, (b.left + b.width / 2 - f.left) / z)) + 'px');
      if (read) $('.sr').textContent = `${d.title}: ${d.tokens}${d.v.p ? ', ' + said(d.v) : ''}${d.counts.map(x => ', ' + x.join(' ')).join('')}`;
    }
    const under = e => {
      const a = cells[0].getBoundingClientRect(), z = cells[181].getBoundingClientRect(), gap = cells[7].getBoundingClientRect().left - a.right;
      const c = Math.floor((e.clientX - a.left + gap / 2) / (a.width + gap)), r = Math.floor((e.clientY - a.top + gap / 2) / (a.height + gap));
      return c < 0 || c >= WEEKS || r < 0 || r > 6 || !z.width ? null : c * 7 + r;
    };
    ['pointermove', 'pointerdown'].forEach(n => grid.addEventListener(n, e => { const i = under(e); if (i !== at) point(i); }));
    grid.addEventListener('pointerleave', e => { if (e.pointerType === 'mouse' && document.activeElement !== grid) point(null); });
    root.querySelector('.act-sw').addEventListener('click', e => { const b = e.target.closest('button'); if (b) { mode = b.dataset.k.slice(4); draw(); } });
    if (!menu) {
      grid.addEventListener('blur', () => point(null));
      grid.addEventListener('keydown', e => {
        if (e.key === 'Escape') return point(null);
        const d = { ArrowLeft: -7, ArrowRight: 7, ArrowUp: -1, ArrowDown: 1 }[e.key];
        if (!d) return;
        e.preventDefault();
        const last = (WEEKS - 1) * 7 + 3, n = at === null ? last : at + (mode === 'daily' || d % 7 === 0 ? d : 0);
        if (n >= 0 && n < cells.length && detail(mode, Math.floor(n / 7), n % 7)) point(n, true);
      });
    }
    draw();
    root.rest = () => point(null);
    return root;
  };
})();
{
  const at = document.getElementById('activity-live'), note = document.querySelector('.act-note');
  if (at) { at.append(window.UnibrowActivity()); at.querySelector('.act-t > b').after(note); }
}
