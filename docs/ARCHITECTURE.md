# Architecture

This is a short overview. The [technical specification](TECH_SPEC.md) has the details.

This is the plan. No app code exists yet, and parts may change after the hit test.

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

## Planned folders

| Folder | What it will hold |
| --- | --- |
| `app/` | The Flutter app |
| `app/lib/rules/` | Damage, healing, grenades, modes and scoring, with no camera or network code |
| `app/lib/net/` | Hosting, joining and messages |
| `app/lib/screens/` | Menus, match screen and settings |
| `app/android/`, `app/ios/` | Camera, detection, recording and sensors |
| `website/` | Landing page and download page |
| `assets/` | Art and sound |
| `docs/` | Project documents |

## Principles

- **Rules are separate.** They must run and be tested without a phone.
- **The host decides.** Phones send what they saw, never their own score or health.
- **Share the least.** The host sends opponents' positions only when that option is on.
- **Nothing leaves the match.** No camera, location or player data goes to the internet.
- **Low-cost phones first.** If a feature is too heavy for 2 GB of memory, it needs a lighter version or an off switch.
- **Check licences.** Every library and model must be free to use in an Apache 2.0 project.
