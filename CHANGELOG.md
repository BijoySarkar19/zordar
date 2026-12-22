# Changelog

Important changes to ZORDAR are listed here, newest first.

## Unreleased

### Added

- Name, logo, app icon and preview image
- Animated designs for the match screen, grenades, map and button settings
- Landing page with animation and sound
- Working design of the home screen and menus, always in landscape
- Product requirements, technical specification, build plan and roadmap
- An empty app that opens in landscape, with its icon, tests and an APK built by GitHub
- Guides for contributors, safety, privacy and security
- The match rules and the host's match engine, tested with 12 simulated players
- Encrypted local play over Wi-Fi or a hotspot, joining by code, and reconnecting
- Android camera, person detection, outfit scan, sensors, face box and recording
- Every screen, the match display, the button editor, practice and the hit test log
- 29 original sounds, made by a program in this repository
- An iPhone and iPad version of the camera, sensors and sound code. It cannot record yet
- The download page
- Privacy, Terms, Safety and Licence pages on the website, made from the documents here
- A Docker image and Kubernetes file for running the website
- A workflow that signs a release and leaves it as a draft
- Guides for releasing and for testing on real phones

- A 12-letter code in the lobby, for phones that cannot scan
- A question before Back closes the game or leaves a lobby or match
- **Back to home** and a round button to the top on the website's pages, and a scroll bar in ZORDAR's colours

### Fixed

- The app closed when it started looking for people, in the outfit scan and at the start of a match. Only the released build did this
- A new test app could not be installed over an older one

The first test on real phones found both problems. The fixes still have to be tried on those phones.
