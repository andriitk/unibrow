/* The values the owner sets. Change them in the generator's parts/config.js and run gen.py:
   the pages, the changelog, llms.txt and version.js are all written from here.

   - stage: THE switch.
       'prelaunch'  the macOS app is public, the iPhone app is not on the App Store yet:
                    every "Get the iPhone app" button carries "Coming soon" and leads to the
                    iPhone page, the site says "coming to the App Store", pairing "arrives
                    with the iPhone app", the changelog holds the prelaunch release only.
       'launch'     the iPhone app is on the App Store: the tag is gone, the buttons lead to
                    appStoreUrl, the changelog gets the launch release on top.
   - appStoreUrl: the app's https://apps.apple.com/... address. Empty in 'prelaunch',
     required in 'launch'. The generator refuses any other combination.
   - versions: the macOS app's version in each stage. iphoneVersion: the iPhone app's.
   - publicationDate: the day this stage is published, like 'December 15, 2026'. It is the
     "Last updated" date of the privacy policy and the terms and the date of the newest
     changelog entry. `gen.py --release` refuses to build while it is empty; a plain
     `gen.py` is a local preview and uses today's date.
   - prelaunchDate: needed in 'launch' only: the day the prelaunch release was published.
   - updateDate: the date of the newest changelog entry when it came after the launch (1.0.1). RELEASE DAY: write the
     day here, like 'December 28, 2026', and run gen.py --release. 'December 2026' stands until then. */
window.UNIBROW = {
  stage: 'launch',
  appStoreUrl: 'https://apps.apple.com/app/unibrow-agent-remote/id6841695711',
  versions: { prelaunch: '0.5.0', launch: '1.0.1' },
  iphoneVersion: '1.0.1',
  publicationDate: 'December 18, 2026',
  prelaunchDate: 'December 9, 2026',
  updateDate: 'December 22, 2026'
};
