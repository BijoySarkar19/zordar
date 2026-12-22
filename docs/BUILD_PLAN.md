# Build plan

Each phase starts only when the one before it passes its check. The owner chose to have the code for every phase written first, so a tick below means **written and tested automatically**. No phase check has been passed yet, because they all need people or real phones. The [phone tests](PHONE_TESTS.md) say how to run them. If the hit test fails, the later phases may need changes. The prompts to run each phase are in [PROMPTS.md](PROMPTS.md).

## Phase 1: Set up

- [ ] Public repository with these files, topics and the preview image
- [ ] Private vulnerability reporting turned on
- [ ] Labels: `good first issue`, `help wanted`, `phone test`, `art`, `sound`, `code`, `translation`
- [x] An empty Flutter app that GitHub builds into an APK

**Check:** the APK from GitHub opens on a real phone.

## Phase 2: Hit test app

- [x] Back camera with a crosshair and fire button
- [x] Person and pose detection, comparing both detection options
- [x] Outfit scan
- [x] Two phones joined over a hotspot by code
- [x] Hits sent to the other phone, with the area and damage
- [x] A log screen: hit or miss, area, detections a second, delay and memory

**Check on two real phones:** at least 8 of 10 aimed shots at 5 metres, in normal room light, hit the right player. Damage appears in under 150 ms on most shots.

**If it fails:** try coloured armbands, then start with 1v1. Change the PRD before going on.

## Phase 3: Core match

- [x] The rules, tested against `game_rules.json`
- [x] Home, Host, Lobby and Join screens
- [x] Health, respawn, timer, score limit and results
- [x] Teams, disconnecting and the host leaving
- [x] 12 simulated players in automatic tests

**Check:** a full 1v1 finishes over a hotspot on two real phones.

## Phase 4: Full game

Build in this order, with a pull request for each:

- [x] Four guns, two-gun loadout and swapping
- [x] The final match screen, with the body image
- [x] Healing, grenades and pickups, with cancelling
- [x] Sound
- [x] Live map
- [x] Button settings and three layouts
- [x] Front camera and face box
- [x] Recording
- [x] Practice, Videos, Scores, Safety, Help, Settings and Profile
- [x] Motion, tablets and automatic graphics
- [x] Warnings and Step out
- [ ] iPhone and iPad build

**Check:** a 12-player match finishes without a crash, including one phone with 2 GB of memory. The APK is under 50 MB.

## Phase 5: Website

- [x] Landing page, in `website/landing`
- [ ] Landing page live on Vercel
- [x] Download page from [WEBSITE.md](WEBSITE.md)

**Check:** someone new installs the game without help.

## Phase 6: Launch

- [ ] Android developer account chosen and the app registered
- [ ] Signed first release, with a checksum
- [ ] A demo video, filmed with people who agreed to it
- [ ] 10 open beginner issues
- [ ] Legal files read again against what the app really does

**Check:** someone outside the project installs it and plays.

## Tests that need real phones

| Test | Phones |
| --- | --- |
| Hits at 2, 5 and 8 metres, in bright, normal and dim light | 2 |
| Players in similar clothes | 3 or more |
| Delay over a hotspot and over Wi-Fi | 2 |
| Both cameras at once | Each model |
| 20 minutes of play: heat, battery and memory | Each model |
| Map accuracy indoors and outdoors | 2 |
| Hotspot guest limit | Each host model |
| Full match | 12 |
