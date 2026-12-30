/* The two short addresses for links outside this site, such as the README on GitHub: /get/mac/ and /get/iphone/.
   The page counts the visit like a press of the same button on the site, under the link's own campaign words
   (get-iphone/github/readme), and goes on to the download or the App Store. Nothing is stored in the browser;
   see "This website" in the privacy policy. A blocked count changes nothing: the page goes on either way. */
(() => {
  const el = document.currentScript, go = el.dataset.go, name = el.dataset.count, title = el.dataset.title;
  // Back and reload show the page again; they are not another press and start no second download.
  const again = (performance.getEntriesByType('navigation')[0] || {}).type !== 'navigate';
  const word = k => (new URLSearchParams(location.search).get(k) || '').toLowerCase().replace(/[^a-z0-9._-]+/g, '-').slice(0, 60);
  const source = word('utm_source') || 'link', campaign = word('utm_campaign') || 'none';

  function count() {
    if (location.hostname !== 'getunibrow.app' || navigator.webdriver || !navigator.sendBeacon || window.top !== window) return;
    const q = new URLSearchParams({ p: [name, source, campaign].join('/'), t: title, r: source + '/' + campaign, e: 'true' });
    navigator.sendBeacon('https://unibrow.goatcounter.com/count?' + q);
  }
  // replace: Back leads to where the visitor came from, not to this page again.
  const leave = () => location.replace(go);
  function start() {
    if (again) return;
    count();
    // A download leaves this page on the screen: let it load first.
    if ('stays' in el.dataset && document.readyState !== 'complete') addEventListener('load', leave, { once: true });
    else leave();
  }
  if (document.prerendering) document.addEventListener('prerenderingchange', start, { once: true });
  else start();
})();
