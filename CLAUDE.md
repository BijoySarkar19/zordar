# ZORDAR: instructions for Claude Code

ZORDAR is an open-source AR laser tag game for Android phones and tablets, with an iPhone and iPad build. Up to 12 players fight in real rooms over Wi-Fi or a hotspot, with no internet.

## Read before you work

| File | What it settles |
| --- | --- |
| `docs/PRD.md` | What the game does. The source of truth for every rule |
| `docs/game_rules.json` | Every number in the rules. Load it; never retype a value |
| `docs/TECH_SPEC.md` | How it is built |
| `docs/BUILD_PLAN.md` | The order of work and the check for each phase |
| `docs/DECISIONS.md` | Choices the PRD left open, and changes to the plan |
| `docs/PHONE_TESTS.md` | Tests for the owner to run on real phones |
| `docs/RELEASE.md` | Signing and releasing |
| `docs/WEBSITE.md` | The landing page and download page |
| `docs/BRAND.md` | Colours, type and drawing style |
| `design/home-screen.html` | Working design of the home screen and menus. Match its look and motion |
| `website/landing/` | The finished landing page |
| `assets/readme/*.svg` | Designs of the match screen, map, grenade, face box and button settings |

If two files disagree, `docs/PRD.md` wins. Say so and fix the other file.

## How to work

1. Work on one phase of `docs/BUILD_PLAN.md` at a time. Do not start the next until its check passes.
2. Before a phase, give a short plan and wait for approval.
3. Make a branch for each task and open a small pull request. Do not push straight to `main`.
4. Write tests with the code. Run the tests and `python3 scripts/check_repo.py` before you say something is done.
5. Update `CHANGELOG.md`, and `ROADMAP.md` when a phase passes.
6. The owner is new to this. Explain steps in plain words, and say exactly what to tap or run.

## Rules that must not be broken

- Never send camera, face, location or player data to the internet. There is no server, account, advert or analytics in the app.
- The host phone decides every hit, health value and score.
- Opponents' positions go to other players only when the host turned that option on. Enforce this in what is sent, not only in what is drawn.
- The front camera is off at first. When it is off, capture nothing and hide the face box completely. The one exception is the outfit scan, while a player who chose the front camera has that screen open. Never describe or recognise a face.
- The whole app is locked to landscape.
- There is no pause. Warnings show only on the affected phone while the match continues.
- Everything on the match screen is small and see-through, with no filled boxes, except the two behind the scores.
- Every feature must have a version that works on a phone with 2 GB of memory, or an off switch.
- Use only original names, art, sounds and weapon designs. Nothing from another game.
- Check that each library and model has a licence that fits an Apache 2.0 project, and list it in `NOTICE`.
- Never commit keys, passwords or signing files.

## Be honest about testing

Emulators and tests cannot prove hit detection, delay, heat, battery, hotspots or GPS. Say when something still needs real phones, and give the owner a short test to run. Never report a target as met without a measurement.

## Commands

- Run the app: `cd app && flutter run`
- Tests: `cd app && flutter test`
- Code check: `cd app && flutter analyze`
- Emulator or phone test: `cd app && flutter test integration_test/phone_test.dart`
- Build for phones: `cd app && flutter build apk --release --target-platform android-arm,android-arm64`
- After changing the privacy, terms, safety or licence file: `python3 scripts/make_legal_pages.py`
- Repository check: `python3 scripts/check_repo.py`
