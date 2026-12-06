/* Shared by every page: the not-yet-final values (assets/config.js), the released version, copy buttons,
   the install pill, the header menu on narrow screens and the scroll reveal. */
(() => {
  const cfg = window.UNIBROW || {};
  // The version the demo's menu and the download buttons show. If the file is missing or does not hold a version, this one is shown.
  const APP_VERSION = /^\d+\.\d+\.\d+$/.test(window.UNIBROW_VERSION) ? window.UNIBROW_VERSION : '0.4.12';
  window.UNIBROW_APP_VERSION = APP_VERSION;
  document.querySelectorAll('[data-version]').forEach(e => { e.textContent = 'Version ' + APP_VERSION; });
  document.querySelectorAll('[data-version-line]').forEach(e => { e.textContent = 'Version ' + APP_VERSION + '. '; });
  // Launch version, iPhone version, publication date: the page holds a fallback, the config file the real value.
  document.querySelectorAll('[data-cfg]').forEach(e => { const v = cfg[e.dataset.cfg]; if (v) e.textContent = v; });
  // App Store buttons: one address for all of them. Without it they keep leading to the iPhone page.
  if (/^https:\/\//.test(cfg.appStoreUrl || '')) document.querySelectorAll('a[data-appstore]').forEach(a => { a.href = cfg.appStoreUrl; a.rel = 'noopener'; });

  // The two apps as structured data, on the home page only (the same facts as its visible text).
  if (document.getElementById('price') && document.getElementById('host')) {
    const app = (name, os, version, url, license) => ({ '@type': 'SoftwareApplication', name, operatingSystem: os, applicationCategory: 'DeveloperApplication',
      softwareVersion: version, downloadUrl: url, license, author: { '@type': 'Person', name: 'Andrii Tkachuk' }, offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' } });
    const ld = document.createElement('script'); ld.type = 'application/ld+json';
    ld.textContent = JSON.stringify({ '@context': 'https://schema.org', '@graph': [
      app('Unibrow', 'macOS 14 or later', cfg.launchVersion || APP_VERSION, 'https://github.com/andriitk/unibrow/releases/latest/download/Unibrow.dmg', 'https://github.com/andriitk/unibrow/blob/main/LICENSE'),
      Object.assign(app('Unibrow: Agent Remote', 'iOS 26 or later', cfg.iphoneVersion, cfg.appStoreUrl, 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'),
        { description: 'Free to download and pair. One in-app purchase of 14.99 USD, one time, opens sessions and answers.' })] });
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

  // Install pill: Homebrew turns the pill into the command line; the cross or Esc turns it back.
  document.querySelectorAll('[data-get]').forEach(box => {
    const opener = box.querySelector('[data-brew-open]'), copy = box.querySelector('[data-copy]');
    const set = (v, focus) => {
      box.classList.toggle('brew', v);
      opener.setAttribute('aria-expanded', String(v));
      if (focus) (v ? copy : opener).focus();
    };
    box.classList.add('js');
    opener.addEventListener('click', () => set(true, true));
    box.querySelector('[data-brew-close]').addEventListener('click', () => set(false, true));
    box.addEventListener('keydown', e => {
      if (e.key === 'Escape' && box.classList.contains('brew')) { e.preventDefault(); set(false, true); }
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
    up: '.problem .big, .sec h2, .sec .sub, .rest > div, .trust-list li, .faq details, .final h2, .final .sub, .final .get, .steps li, .cta-row, .foot-brand, .foot-col, .plan, .spec, .sample, .rel, .pdemo-list, .cmds h3, .tbl-x, .num li, .prose > h2',
    soft: '.vcap, .final .facts, .foot-bar, .foot-legal, .fine, .limits, .plans-line, .more, .more-link, .name',
    media: '.video, .final img, .pdemo-phone',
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

