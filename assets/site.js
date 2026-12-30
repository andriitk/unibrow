/* Shared by every page: the not-yet-final values (assets/config.js), the released version, copy buttons,
   the install pill, the header menu on narrow screens and the scroll reveal. */
(() => {
  const cfg = window.UNIBROW || {};
  // The macOS app's version: version.js, which the generator writes from the config's stage.
  const APP_VERSION = /^\d+\.\d+\.\d+$/.test(window.UNIBROW_VERSION) ? window.UNIBROW_VERSION : ((cfg.versions || {})[cfg.stage] || '');
  window.UNIBROW_APP_VERSION = APP_VERSION;
  document.querySelectorAll('[data-version]').forEach(e => { e.textContent = 'Version ' + APP_VERSION; });
  document.querySelectorAll('[data-version-line]').forEach(e => { e.textContent = 'Version ' + APP_VERSION + '. '; });
  // The "Get the iPhone app" buttons and every stage-dependent sentence are written by the generator from cfg.stage.
  const onStore = cfg.stage === 'launch';

  // The apps as structured data, on the home page only (the same facts as its visible text). The iPhone app is
  // listed only once it is on the App Store: nothing here may say it can be downloaded before that.
  if (document.getElementById('rig') && document.getElementById('host')) {
    const app = (name, os, version, url, license) => ({ '@type': 'SoftwareApplication', name, operatingSystem: os, applicationCategory: 'DeveloperApplication',
      softwareVersion: version, downloadUrl: url, license, author: { '@type': 'Person', name: 'Andrii Tkachuk' }, offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' } });
    const ld = document.createElement('script'); ld.type = 'application/ld+json';
    ld.textContent = JSON.stringify({ '@context': 'https://schema.org', '@graph': [
      app('Unibrow', 'macOS 14 or later', APP_VERSION, 'https://github.com/andriitk/unibrow/releases/latest/download/Unibrow.dmg', 'https://github.com/andriitk/unibrow/blob/main/LICENSE'),
      ...(onStore ? [Object.assign(app('Unibrow: Agent Remote', 'iOS 26 or later', cfg.iphoneVersion, cfg.appStoreUrl, 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'),
        { description: 'Free to download and pair. One in-app purchase of 14.99 USD, one time, opens sessions and answers.' })] : [])] });
    document.head.appendChild(ld);
  }

  // Copy buttons
  async function copyText(text) {
    try { await navigator.clipboard.writeText(text); }
    catch {
      const t = document.createElement('textarea');
      t.value = text; t.setAttribute('readonly', ''); t.style.cssText = 'position:fixed;top:0;left:0;opacity:0';
      document.body.appendChild(t); t.select();
      try { document.execCommand('copy'); } catch {}
      t.remove();
    }
  }
  document.querySelectorAll('[data-copy]').forEach(btn => {
    btn.addEventListener('click', async () => {
      await copyText(btn.parentElement.querySelector('.cmd').textContent);
      const label = btn.querySelector('span');
      btn.dataset.done = ''; label.textContent = 'Copied';
      setTimeout(() => { delete btn.dataset.done; label.textContent = 'Copy'; }, 1800);
    });
  });

  // Header menu on narrow screens: the notch opens downwards, like the list in the app.
  const menuBtn = document.querySelector('.nav-menu'), nav = document.querySelector('.nav-in');
  if (menuBtn) {
    const set = (v, focus) => { nav.classList.toggle('open', v); menuBtn.setAttribute('aria-expanded', String(v)); if (focus) menuBtn.focus(); };
    menuBtn.addEventListener('click', () => set(!nav.classList.contains('open')));
    document.addEventListener('keydown', e => { if (e.key === 'Escape' && nav.classList.contains('open')) set(false, true); });
    document.addEventListener('pointerdown', e => { if (nav.classList.contains('open') && !nav.contains(e.target)) set(false); });
    nav.querySelectorAll('.nav-panel a').forEach(a => a.addEventListener('click', () => set(false)));
  }
})();

/* Scroll reveal: blocks below the screen fade and rise into place once, as they scroll into view.
   What is on screen when the page loads is never hidden. See "Scroll reveal" in the styles. */
(() => {
  if (!document.documentElement.classList.contains('rv')) return;
  const kinds = {
    up: '.problem .big, .sec h2, .sec .sub, .rest > div, .trust-list li, .faq details, .final h2, .final .sub, .final .cta, .steps li, .cta-row, .foot-brand, .foot-col, .plan, .spec, .sample, .rel, .pdemo-list, .cmds h3, .tbl-x, .num li, .prose > h2',
    soft: '.vcap, .final .facts, .foot-bar, .foot-legal, .fine, .limits, .plans-line, .more, .more-link, .name',
    media: '.video, .pickbox, .pjbox, .act-big, .final img, .final .face, .pdemo-phone',
    card: '.sig, .ex',
    mark: '.foot-mark'
  };
  const STEP = 80, MAX_STEPS = 5, SETTLE = 1500;
  const pending = new Set(), below = innerHeight;
  // One query, so the blocks are in page order: that is the order a row plays in.
  document.querySelectorAll(Object.values(kinds).join(',')).forEach(el => {
    if (el.getBoundingClientRect().top < below) return;
    el.setAttribute('data-rv', Object.keys(kinds).find(k => el.matches(kinds[k]))); pending.add(el);
  });
  if (!pending.size) return;

  // Arrived: the block is plain again, and when the last one is, nothing of this keeps running.
  function done(el) {
    if (!pending.delete(el)) return;
    el.removeAttribute('data-rv'); el.removeAttribute('data-rv-in'); el.style.removeProperty('--rv-d');
    if (!pending.size) { io.disconnect(); ioEnd.disconnect(); removeEventListener('hashchange', jump); document.removeEventListener('focusin', focus); }
  }
  // The area that counts reaches far above the screen: a block the visitor jumped past is shown without motion,
  // one that enters from below plays, a step after the one before it in the same row.
  function seen(entries, observer) {
    let i = 0;
    entries.forEach(e => {
      const el = e.target;
      if (!e.isIntersecting || !pending.has(el)) return;
      observer.unobserve(el);
      if (e.boundingClientRect.bottom < 0) return done(el);
      const delay = Math.min(i++, MAX_STEPS) * STEP;
      if (delay) el.style.setProperty('--rv-d', delay + 'ms');
      el.setAttribute('data-rv-in', '');
      setTimeout(done, delay + SETTLE, el);
    });
  }
  // A block plays once its top is a little inside the screen. The wordmark is the last thing on the page and
  // on a phone never gets that far in, so it plays as soon as it shows.
  const io = new IntersectionObserver(seen, { rootMargin: '100000px 0px -8% 0px' });
  const ioEnd = new IntersectionObserver(seen, { rootMargin: '100000px 0px 0px 0px' });
  pending.forEach(el => (el.getAttribute('data-rv') === 'mark' ? ioEnd : io).observe(el));

  // A link to a section shows that section at once; keyboard focus never lands in a block that is still hidden.
  function show(node) { if (node) [...pending].forEach(el => { if (node.contains(el) || el.contains(node)) done(el); }); }
  function jump() { try { show(document.getElementById(decodeURIComponent(location.hash.slice(1)))); } catch (e) {} }
  function focus(e) { show(e.target); }
  addEventListener('hashchange', jump);
  document.addEventListener('focusin', focus);
  jump();
})();


/* Counts for this website only, sent to GoatCounter: page views, the main buttons, the demos, the video, FAQ questions
   and links to GitHub. No script is loaded for it and nothing is stored in the browser; see "This website" in the
   privacy policy. Each name is counted once per page load, and only on the published site. */
(() => {
  if (location.hostname !== 'getunibrow.app' || navigator.webdriver || !navigator.sendBeacon || window.top !== window) return;
  const first = location.pathname.split('/')[1].replace('index.html', '');
  // Never the address as typed: an unknown one is the 404 page.
  const page = !first ? 'home' : ['iphone', 'cli', 'faq', 'changelog', 'privacy', 'terms', 'support', 'get'].includes(first) ? first : '404';
  // Only the address of the site the visitor came from, without its path; only the campaign words of our own links.
  // On the second page of a visit those words are still in the address of the page before it: nothing has to be stored.
  let from = '', link = location.search;
  try {
    const u = new URL(document.referrer);
    if (u.hostname !== location.hostname) from = u.origin;
    else if (!/[?&]utm_/.test(link)) link = u.search;
  } catch {}
  const utm = new URLSearchParams([...new URLSearchParams(location.search)].filter(([k]) => /^utm_(source|medium|campaign)$/.test(k))).toString();
  // GoatCounter reads campaign words for page views only. A click names its campaign as its source: linkedin/20260112-li-hero.
  const word = k => (new URLSearchParams(link).get(k) || '').toLowerCase().replace(/[^a-z0-9._-]+/g, '-').slice(0, 60);
  const campaign = [word('utm_source'), word('utm_campaign')].filter(Boolean).join('/');
  const sent = new Set();
  const count = (path, title, event = true) => {
    if (sent.has(path)) return;
    sent.add(path);
    const q = new URLSearchParams({ p: path, t: title, r: (event && campaign) || from });
    if (event) q.set('e', 'true');
    else if (utm) q.set('q', '?' + utm);
    navigator.sendBeacon('https://unibrow.goatcounter.com/count?' + q);
  };

  const view = () => {
    if (document.visibilityState !== 'visible') return;
    document.removeEventListener('visibilitychange', view);
    count(page === 'home' ? '/' : '/' + page + '/', document.title, false);
  };
  // /get/… is a button on another site, not a page to read: get.js counts it as a press.
  if (page !== 'get') { document.addEventListener('visibilitychange', view); view(); }

  const onClick = e => {
    // The demos press their own buttons: only a person's click counts. Not the right mouse button.
    if (!e.isTrusted || e.button > 1 || !e.target.closest) return;
    const at = sel => e.target.closest(sel);
    const place = at('header.nav') ? 'header' : at('footer') ? 'footer' : (at('section[id], .hero[id]') || { id: 'top' }).id;
    const button = (name, title) => count([name, page, place].join('/'), title);
    const copy = at('[data-copy]'), device = at('button[data-device]'), summary = at('summary');
    if (at('a[href$="/Unibrow.dmg"]')) button('download-mac', 'Download for macOS');
    else if (at('a[href^="https://apps.apple.com/"][data-appstore]')) button('get-iphone', 'Get the iPhone app');
    else if (at('[data-appstore]')) button('iphone-soon', 'Get the iPhone app, coming soon');
    else if (copy) { if (copy.parentElement.querySelector('.cmd').textContent.startsWith('brew install')) button('copy-brew', 'Copy the Homebrew command'); }
    else if (at('a[href^="https://github.com/andriitk/unibrow"]')) button('github', 'GitHub');
    else if (device) count(`demo/${page}/host-${device.dataset.device}`, 'Demo: another host');
    else if (at('[data-phone], .pdemo-phone, .moments')) count(`demo/${page}/iphone`, 'Demo: the iPhone');
    else if (at('#stage, #rig, .duo .stage-ctl')) count(`demo/${page}/notch`, 'Demo: the notch');
    else if (at('#cli-live, .cli-ctl')) count(`demo/${page}/terminal`, 'Demo: the terminal');
    else if (summary && !summary.parentElement.open) {
      const question = summary.textContent.trim();
      count('faq/' + question.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, ''), question);
    }
  };
  // While the click goes down: a demo may redraw what was clicked before it comes back up.
  document.addEventListener('click', onClick, true);
  document.addEventListener('auxclick', onClick, true);
  document.getElementById('video')?.addEventListener('play', () => count(`video/${page}`, 'Video played'));
})();
