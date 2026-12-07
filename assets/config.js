/* The values that are not final yet, each in this one place. Every page reads them from here:
   - appStoreUrl: THE switch for the iPhone app. Empty until the app is on the App Store:
     every "Get the iPhone app" button then carries "Coming soon" and leads to the iPhone
     page, and the site says "coming to the App Store". Filled with the app's
     https://apps.apple.com/... address: the tag is gone and the buttons lead to the store.
     Change it in the generator's parts/config.js and run gen.py: the pages, llms.txt and
     the changelog are written from this one value.
   - launchVersion / iphoneVersion: shown wherever the copy names the launch release.
   - publicationDate: the "Last updated" date of the privacy policy and the terms. */
window.UNIBROW = {
  appStoreUrl: '',
  launchVersion: '1.0.0',
  iphoneVersion: '1.0.0',
  publicationDate: 'December 28, 2026'
};
