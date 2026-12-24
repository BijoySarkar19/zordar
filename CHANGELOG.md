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
- 31 original sounds, made by a program in this repository
- An iPhone and iPad version of the camera, sensors and sound code. It cannot record yet
- The download page
- A guide on the website: how to play laser tag at home with your phones
- Privacy, Terms, Safety and Licence pages on the website, made from the documents here
- A Docker image and Kubernetes file for running the website
- A workflow that signs a release and leaves it as a draft
- Guides for releasing and for testing on real phones

- Two questions on the website: how ZORDAR differs from other laser tag apps, and who its competitors are, with Mini Militia Classic first
- Coloured boxes behind the scores, and the score limit below the time
- A splash of blood and a new sound for a headshot. **Settings** can turn the blood off
- A gold skull over crossed guns when you eliminate somebody, and a cracked one with crossed-out eyes on a green screen when you are out, clear without reading
- A list below the map of who eliminated whom, and with which gun, with a skull for every player to see
- A ring on the fire button that shows when the shotgun or sniper is ready again
- Scanning your own outfit with the front camera. The scan now also uses body shape, and the app says that it is optional
- A 12-letter code in the lobby, for phones that cannot scan
- A question before Back closes the game or leaves a lobby or match
- The front camera in recorded videos, on phones that can film with both cameras
- A 10-second countdown when the host or the connection is lost, after which the match ends
- The name of the body part under the crosshair
- How far each miss was off, in the hit test log
- A **Contact us** page, which opens an email with the message filled in
- A **Report a problem** page with a form, which fills in the report on GitHub
- **Back to home** and a round button to the top on the website's pages, and a scroll bar in ZORDAR's colours

### Changed

- Every match has its own code, also after **Play again**. A phone never uses one twice
- The shotgun and sniper need longer before the next shot, 1 and 1.7 seconds, with the sound of a pump and a bolt
- On the website, hold the rifle or SMG to keep firing. The shotgun and sniper need the same time as in the game
- An empty gun reloads by itself. The rifle and SMG then go on firing if the button is still held
- The rifle fires faster while the button is held: 5 shots a second, up from 3.5
- The match screen has more room: one button less, better spacing, no controls while a player is out, and Heal, Reload and Grenade only when they are of use
- This version cannot play with test version 4 or older. Everyone needs the new one
- Duo and Squad teams form at random as players join. Only the host can move, swap or shuffle players, and only before the match
- Guns do less damage. A sniper shot to the head now takes 70, so no single shot eliminates a player with full health
- Aiming finds players further away, follows them as they move, and tells head, body, arms and legs apart by their real shape
- Fast phones use the larger detection model by themselves
- Ammunition never runs out. Reloading is still needed
- One header and footer on every website page, with a menu on phones and tablets
- Better page titles, descriptions and search data on the website
- The website offers the download on the home page, and the file check is now one optional question

### Fixed

- Two saves at the same moment no longer get in each other's way
- The website showed the old gun damage. It now comes from `docs/game_rules.json`
- A shot held up by the network could make the host ignore the next one
- The player who records now sees the recording sign too
- A phone whose Wi-Fi went off could seem connected for minutes, and shots got no answer

- The app closed when it started looking for people, in the outfit scan and at the start of a match. Only the released build did this
- A new test app could not be installed over an older one

The first test on real phones found both problems. The fixes still have to be tried on those phones.
