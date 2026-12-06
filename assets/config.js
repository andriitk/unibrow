/* The values that are not final yet, each in this one place. Every page reads them from here:
   - appStoreUrl: where "Download on the App Store" and "Get the iPhone app" go. Empty until the app is in the
     App Store; the buttons then lead to the iPhone page instead.
   - launchVersion / iphoneVersion: shown wherever the copy names the launch release.
   - publicationDate: the "Last updated" date of the privacy policy and the terms. */
window.UNIBROW = {
  appStoreUrl: 'https://apps.apple.com/app/id0000000000',
  launchVersion: '1.0.0',
  iphoneVersion: '1.0.0',
  publicationDate: 'December 28, 2026'
};
