<p align="center">
  <img src="assets/readme/header.svg" width="100%" alt="ZORDAR: your house is the arena. Laser tag for up to 12 friends. Just your phones, no sign-up.">
</p>

<h1 align="center">ZORDAR: open-source AR laser tag for Android</h1>

<p align="center">
  <strong><a href="https://zordar-game.vercel.app">zordar-game.vercel.app</a></strong><br>
  See it in action and <a href="https://zordar-game.vercel.app/download">download the test version</a>
</p>

<p align="center">
  <a href="https://github.com/BijoySarkar19/zordar/actions/workflows/checks.yml"><img src="https://github.com/BijoySarkar19/zordar/actions/workflows/checks.yml/badge.svg" alt="Project checks"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/code-Apache%202.0-2A47FF" alt="Code licence: Apache 2.0"></a>
  <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/pull%20requests-welcome-FF6A2B" alt="Pull requests welcome"></a>
</p>

<p align="center">
  <a href="#how-to-play">How to play</a> |
  <a href="#features">Features</a> |
  <a href="#help-build-it">Help build it</a> |
  <a href="ROADMAP.md">Roadmap</a> |
  <a href="#questions">Questions</a>
</p>

**ZORDAR** (Zone Of Real Duels in Augmented Reality) is a free, open-source laser tag game for Android phones and tablets. Your phone is the blaster and your house is the arena. Point the back camera at a friend, fire, and the hit lands on their screen. It works offline over Wi-Fi or a hotspot, with no vests, no sensors and no sign-up.

> **Status: early test version.** You can [download it](https://zordar-game.vercel.app/download) for Android, but it can still have faults and is still being tested on real phones. Tell us what goes wrong, or [help us build it](#help-build-it).

## How to play

<p align="center">
  <img src="assets/readme/how-to-play.svg" width="100%" alt="Four steps: host by sharing your hotspot, join by scanning the code, play by aiming and taking cover, and win by topping the score.">
</p>

1. One player hosts and picks the mode, arena and match time: 5, 10 (recommended), 15, 20 or 30 minutes.
2. Friends connect to the same Wi-Fi or hotspot, scan the host's code, type a nickname and choose two guns.
3. Everyone reads the safety screen, taps **OK** and can scan their outfit, so the game can tell players apart.
4. Fire, take cover, heal, respawn, repeat.

New to it? Read [how to play laser tag at home with your phones](https://zordar-game.vercel.app/laser-tag-at-home).

## The home screen

<p align="center">
  <img src="assets/readme/home-screen.png" width="100%" alt="Design of the home screen. A helmeted player stands in the middle, with practice, videos, scores, safety and help on the left, and the mode, Host, Join and chosen guns on the right.">
</p>

Everything is one tap from Home. To try the working design, download [`design/home-screen.html`](design/home-screen.html) and open it in a browser.

## The match screen

<p align="center">
  <img src="assets/readme/match-screen.svg" width="100%" alt="Animated design of the match screen. A hit turns an arm yellow, a second hit turns the body red, health drops from 100 to 60, and healing brings it to 90.">
</p>

Everything on screen is small and see-through, so you can watch the room. The body image shows where you were hit: yellow for light damage and red for heavy damage. These are designs, not screenshots.

## Who got whom

<p align="center">
  <img src="assets/readme/eliminations.svg" width="100%" alt="Two phones after a hit. The winner sees a gold, angry skull over crossed guns. The other player sees a green screen with a cracked skull that has crossed-out eyes, and a ring that counts down to the respawn.">
</p>

You can tell without reading. A gold skull over crossed guns means that you eliminated somebody. A cracked skull on a green screen means that you are out, and the ring shows when you are back. Everyone else sees a skull in the list below the map.

## Face reactions

<p align="center">
  <img src="assets/readme/front-camera.svg" width="100%" alt="Animated design of the front camera box. It shows you, then the surprised face of the player you hit, and disappears when the front camera is turned off.">
</p>

Turn on the front camera to see a small face box. It shows you, then switches to the player you hit if they are sharing too. Turn the camera off and the box disappears.

## Three modes, up to 12 players

<p align="center">
  <img src="assets/readme/modes.svg" width="100%" alt="Three modes: Solo, everyone for themselves. Duo, up to six teams of two. Squad, up to three squads of four.">
</p>

## Grenades

<p align="center">
  <img src="assets/readme/grenade-aim.svg" width="100%" alt="Animated design of a grenade throw, with a 5 second countdown from aiming to the blast.">
</p>

A 5-second countdown runs from the moment you aim until the blast. Throw in time, or cancel and keep the grenade. Nearby players see a marker and hear it ticking.

## Live map

<p align="center">
  <img src="assets/readme/map.svg" width="100%" alt="Two maps. The normal map shows you as a white arrow and your team as blue dots. The second also shows opponents, which happens only if the host turns it on.">
</p>

You and your teammates are always on the map. The host decides before the match whether opponents appear too. Indoors, positions are approximate.

## Your buttons, your way

<p align="center">
  <img src="assets/readme/button-editor.png" width="100%" alt="Design of the button editor. Every button on the match screen can be dragged, with sliders for size and transparency, three layouts, mirror and reset.">
</p>

Drag any button to where you want it, change its size and transparency, and save up to three layouts. Left-handed? Mirror the whole screen in one tap.

## Features

These are built but not yet tested on real phones. The [product requirements](docs/PRD.md) have the full rules.

| | |
| --- | --- |
| **Real hits** | The camera sees whether you hit the head, body or a limb, and the damage matches. |
| **Two guns** | Choose two before the match and swap between them. |
| **Pickups** | Take a gun, grenade or heals from an eliminated player. |
| **Grenades** | 80 damage in the middle of the blast and 50 around it. |
| **Healing** | Two heals, worth 30 health each. Opponents can still hit you, so hide first. |
| **Face reactions** | See your friend's face when you hit them, if they chose to share it. |
| **Offline multiplayer** | One phone hosts over Wi-Fi or its own hotspot. No internet needed. |
| **Match recording** | Save gameplay as a full HD MP4 straight to your gallery. |
| **Original sound** | Every shot, hit, reload, swap and warning has its own sound. |
| **Light on your phone** | Our target is under 50 MB, on phones with 2 GB of memory and about 500 MB of it free. |

## Platforms

| Device | Plan |
| --- | --- |
| Android phones and tablets | First release. One file, `ZORDAR.apk`, downloaded straight from GitHub |
| iPhone and iPad | Same code. You will need to build and install it yourself at first |

## Help build it

You don't need to be an expert, and you don't need to write code.

| I can... | Start here |
| --- | --- |
| Write code | [Architecture](docs/ARCHITECTURE.md), [technical specification](docs/TECH_SPEC.md) and [good first issues](docs/GOOD_FIRST_ISSUES.md) |
| Draw or design | [Brand guide](docs/BRAND.md) |
| Make sounds | [Sound list](docs/GOOD_FIRST_ISSUES.md#sound) |
| Test on my phone | Follow the [phone tests](docs/PHONE_TESTS.md), then open a **Phone test** issue. Older phones are especially useful |
| Build with Claude Code | [Ready-made prompts](docs/PROMPTS.md) |
| Translate or write | [Contributing guide](CONTRIBUTING.md) |
| Suggest an idea | Open a **Feature idea** issue |

New to GitHub? The [contributing guide](CONTRIBUTING.md) takes you through your first pull request step by step.

## Contributors

<a href="https://github.com/BijoySarkar19/zordar/graphs/contributors">See everyone who has helped build ZORDAR.</a>

Created by [Bijoy Sarkar](https://github.com/BijoySarkar19).

## Questions

<details>
<summary><b>What is ZORDAR?</b></summary>
<br>
A phone laser tag game that uses the camera instead of vests or sensors. It is a team deathmatch played in real rooms, with real friends.
</details>

<details>
<summary><b>Can I play laser tag with only a phone?</b></summary>
<br>
That is the goal. Each player needs one phone or tablet and nothing else.
</details>

<details>
<summary><b>How is ZORDAR different from other laser tag apps?</b></summary>
<br>
You can play without the internet, and there is no account, no advert and nothing to buy. Up to 12 people can play, and you move around real rooms. All the code is public, so anyone can check it or improve it. Light Wars AR takes up to 6 players and LegitLaser takes 2. Their store pages say that both need an internet connection and offer purchases. They are already in the app stores, while ZORDAR is still an early test version. We checked this in December 2026.
</details>

<details>
<summary><b>Who are ZORDAR's competitors?</b></summary>
<br>
ZORDAR's main competitor is Mini Militia Classic, a 2D shooting game that friends also play together on one Wi-Fi network without the internet. Its store page says up to 12 can play that way. There you move a cartoon soldier with your thumbs, and it has adverts and purchases. In ZORDAR you are the player: you walk through real rooms and aim with your camera, with no adverts and nothing to buy. The closest laser tag apps are Light Wars AR for Android and iPhone, and LegitLaser and Flash Tag AR for iPhone only. Laser tag sets such as Laser X and Nerf Laser Ops Pro are another choice, but you have to buy their blasters. ZORDAR is not connected with any of them.
</details>

<details>
<summary><b>Does it need the internet?</b></summary>
<br>
Only to download it. Matches run over a shared Wi-Fi network or one player's hotspot.
</details>

<details>
<summary><b>How many people can play?</b></summary>
<br>
From 2 to 12. Many phone hotspots limit how many people can join, so use a Wi-Fi router for the biggest matches.
</details>

<details>
<summary><b>Is it free?</b></summary>
<br>
Yes. There are no ads, purchases or accounts, and the code is open.
</details>

<details>
<summary><b>Is my camera video uploaded?</b></summary>
<br>
No. Video is processed on the players' phones. Nothing is saved unless you press record. See the <a href="PRIVACY.md">privacy policy</a>.
</details>

<details>
<summary><b>Does it work in the dark?</b></summary>
<br>
Very dark rooms are hard for the camera and unsafe for players. Keep the lights on.
</details>

<details>
<summary><b>When can I download it?</b></summary>
<br>
Now, as an early test version for Android, from <a href="https://zordar-game.vercel.app/download">zordar-game.vercel.app/download</a>. The <a href="ROADMAP.md">roadmap</a> shows what is left before the first finished release.
</details>

## Play safely

You will be moving around while looking at a screen. Keep the lights on, clear the floor, and stay away from stairs, roads, roofs and water. Players must be at least 13, with a parent's permission if under 18. Read the [safety guide](SAFETY.md) before you play.

## Documents

[Product requirements](docs/PRD.md) | [Architecture](docs/ARCHITECTURE.md) | [Technical specification](docs/TECH_SPEC.md) | [Build plan](docs/BUILD_PLAN.md) | [Decisions](docs/DECISIONS.md) | [Phone tests](docs/PHONE_TESTS.md) | [Releasing](docs/RELEASE.md) | [Website](docs/WEBSITE.md) | [Roadmap](ROADMAP.md) | [Changelog](CHANGELOG.md) | [Support](SUPPORT.md) | [Terms](TERMS.md) | [Privacy](PRIVACY.md) | [Safety](SAFETY.md) | [Security](SECURITY.md) | [Code of conduct](CODE_OF_CONDUCT.md) | [Notices](NOTICE)

## Licence

Code is under the [Apache License 2.0](LICENSE). Art and sound are under [CC BY 4.0](LICENSE-ART.md), except the ZORDAR name and logo.

<p align="center">
  <img src="assets/readme/footer.svg" width="100%" alt="Come and build it with us.">
</p>
