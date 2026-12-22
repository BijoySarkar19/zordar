# Architecture

This is a short overview. The [technical specification](TECH_SPEC.md) has the details.

The app is written but not yet proven on real phones, so parts may change after the hit test. [Decisions](DECISIONS.md) explains where it differs from the first plan.

## Overview

- **App:** Flutter, one codebase for Android, tablets, iPhone and iPad
- **Camera and detection:** native code, for speed
- **Network:** phones talk directly over local Wi-Fi or a hotspot. There is no server
- **Host:** one player's phone runs the match and has the final say

## What happens when a player fires

1. The attacker's phone is already tracking people in the back camera, so firing does not wait for detection.
2. It works out the hit area (head, body or limb) and sends the shot to the host.
3. The host checks who was hit, using the outfit scan and the direction each phone is facing.
4. The host works out the damage and updates health and score.
5. The hit player's phone shows the damage, plays a sound and vibrates.

If the clues about who was hit disagree, the shot does not count.

## Folders

| Folder | What it holds |
| --- | --- |
| `app/` | The Flutter app |
| `app/lib/rules/` | Damage, healing, grenades, modes and scoring, with no camera or network code |
| `app/lib/match/` | The host's match engine, and each player's view of the match |
| `app/lib/net/` | Hosting, joining and encrypted messages |
| `app/lib/vision/` | The bridge to the camera, and aiming |
| `app/lib/position/` | Steps, compass and GPS for the map |
| `app/lib/screens/`, `app/lib/ui/` | Menus, match screen, settings and shared drawing |
| `app/integration_test/` | Tests that run on an emulator or a phone |
| `app/android/`, `app/ios/` | Camera, detection, recording and sensors |
| `website/` | Landing page and download page |
| `assets/` | Brand files and pictures for the README |
| `scripts/` | Repository checks, and the program that makes every sound |
| `docs/` | Project documents |

## Principles

- **Rules are separate.** They must run and be tested without a phone.
- **The host decides.** Phones send what they saw, never their own score or health.
- **Share the least.** The host sends opponents' positions only when that option is on.
- **Nothing leaves the match.** No camera, location or player data goes to the internet.
- **Low-cost phones first.** If a feature is too heavy for 2 GB of memory, it needs a lighter version or an off switch.
- **Check licences.** Every library and model must be free to use in an Apache 2.0 project.
