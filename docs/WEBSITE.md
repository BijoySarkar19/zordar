# Website specification

One free Vercel site, because there is no paid domain. `zordar.vercel.app` belongs to somebody else, so the address is <https://zordar-game.vercel.app>. Vercel publishes `main` by itself.

| Page | Address | Job |
| --- | --- | --- |
| Landing page | `/` | Explain the game and get people to download or contribute |
| Download page | `/download` | Install steps and the newest version |
| Privacy, terms, safety and licence | `/privacy`, `/terms`, `/safety`, `/licence` | The full text, from the documents in this repository |

Everything is in `website/landing`. Use plain, fast pages that work without JavaScript where possible. Link between pages by file name, such as `download.html`, never by full address, so that links work wherever the site runs.

## Landing page

1. Name, "Your house is the arena.", a download button and the animated preview
2. How to play, in four steps
3. Match screen, grenades, map and face reactions
4. Modes, up to 12 players
5. Safety and privacy, in plain words
6. Contribute, with a link to good first issues
7. Questions, the same as in the README
8. Footer: links to the game, the project and the rules

## Header and footer

- The same on every page, with a menu button on phones and tablets.
- They keep clear of the notch and round corners on iPhones and iPads.
- Every button is at least 44 pixels high.

## Motion and sound on the landing page

- Visitors tap players in the house to fire, hear each gun, and throw a grenade with a 5-second countdown.
- Sounds are made in the browser. Nothing plays until the visitor taps, and a button turns sound off.
- Movement stops for visitors who ask their device for reduced motion.

## Download page

- One button to the newest `ZORDAR.apk`, with version, size and date from GitHub Releases
- Steps to install an APK, with pictures, including Android's warning about apps from outside the store
- Supported devices, and an honest note about iPhone and iPad
- An optional question with the checksum, shown only when there is a file to compare
- A test version is offered, and named as one, until there is a finished release

## Report page

- A form for a problem or an idea. It opens the matching GitHub form in a new tab with every answer filled in
- The website sends and keeps nothing. The player reads the report on GitHub and posts it there
- The field names in `report.html` must match the ids in `.github/ISSUE_TEMPLATE`
- A button copies the report, for anyone who has no GitHub account yet

## Contact page

- The address, a button to copy it, and a form that opens the visitor's own email app or Gmail with the message filled in
- The website sends and keeps nothing. `PRIVACY.md` says what happens to emails
- The address is in `contact.html` and `contact.js`. Change both

## Guide page

`laser-tag-at-home.html` answers what people search for before they know the name ZORDAR. Keep it useful and true. Change its date in the page and in `sitemap.xml` when its text changes.

## Search

- One clear title and description for each page
- `sitemap.xml`, `robots.txt` and canonical addresses
- `VideoGame`, `SoftwareSourceCode` and `FAQPage` structured data that match what the page shows
- Link preview tags using `preview.jpg`, a copy of `assets/brand/preview-1280x640.png`. Keep it under 300 KB, because WhatsApp can leave out heavier pictures
- Descriptive text for every image, real headings and fast loading
- Add the site to Google Search Console after launch and submit the sitemap
- Keep the `google-site-verification` tag on the landing page, and `google220d1e3d7cee1635.html`. The file proves to Google who owns the site, and must open without a redirect. For that reason `vercel.json` lists each page, so add a new page there too

Two questions on the landing page and in the README compare ZORDAR with other laser tag games and with Mini Militia Classic. Say only what their own store pages say, give the month it was checked, and check again before each release. Apart from that, do not use another game's name to attract visitors, and never hide search words on a page. Search engines can remove a site for that.

## Analytics and consent

- Use Vercel Web Analytics on the website only.
- Count page views, and presses of Download and Contribute if the free plan allows it.
- Build a consent banner, but keep it off while there are no optional cookies. If one is added, load nothing optional until the visitor accepts, make Decline as easy as Accept, and let them change their mind.

## Checks before publishing

- Works at 360 pixels wide and on a tablet
- Works with a keyboard and a screen reader
- Lighthouse scores of 90 or more for performance, accessibility, best practices and search
- No broken links
- Terms, privacy, safety and licence are shown in full on the site, and match the files in this repository
