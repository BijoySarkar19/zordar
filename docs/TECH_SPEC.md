# Technical specification

This says how to build what the [product requirements](PRD.md) describe. Values marked **to test** are starting points, not promises. Check the current official documentation for library versions and system permissions before using them.

## Stack

| Part | Choice | Why |
| --- | --- | --- |
| App | Flutter, in Dart | One codebase for phones, tablets, iPhone and iPad |
| Android camera | CameraX, in Kotlin | Works on many phones and reports whether both cameras can run |
| iOS camera | AVFoundation, in Swift | Built into iOS |
| Person and pose detection | MediaPipe on Android, with a small and a full model to compare in phase 2. Apple Vision on iOS | Finds head, body and limbs, on the phone |
| Network | One encrypted local connection from each player to the host. See [decisions](DECISIONS.md) | No server and no internet |
| Recording | The phone's own video encoder, fed by the game's drawing | Avoids a screen-recording prompt every match |
| Saved data | A small local file | Nickname, settings, layouts and scores |

## Code layout

```
app/
  lib/
    rules/      Pure Dart. No camera, network or widgets
    match/      Match state, host logic, player logic
    net/        Hosting, joining, messages, reconnecting
    vision/     Dart side of the camera and detection bridge
    position/   GPS, steps, compass and the map
    audio/      Sound effects
    screens/    Home, host, lobby, join, guns, practice, match, results, settings
    ui/         Colours, type, motion and shared widgets
  android/      Camera, detection, recording, sensors
  ios/          The same for iOS
  test/
website/        Landing page and download page
```

## Match states

`lobby` to `countdown` to `playing` to `results`, then back to `lobby`.

Player states while playing: `alive`, `healing`, `aimingGrenade`, `eliminated`, `protected`, `steppedOut`.

- `healing` and `aimingGrenade` can be cancelled. Neither uses up the item.
- `eliminated` lasts 5 seconds, then `protected` for 3, then `alive`.
- `steppedOut` cannot shoot or be hit, and returns through `eliminated`.

## Network

### Joining

The host's code holds its local address, port and match key. It is shown as a picture to scan, and as 12 letters and digits to type (see `DECISIONS.md`). The player's phone connects, proves it has the key, and sends its nickname, guns and app version. Reject a different app version with a clear message.

### Security

Encrypt match traffic with a key made from the match key. Check the size and content of every message, and ignore bad ones. A new key is made for each match. After **Play again** the host sends it to the players who are still connected, over their encrypted links.

### Messages

| Message | From | To | Contents |
| --- | --- | --- | --- |
| `hello` | Player | Host | Nickname, avatar, guns, version |
| `lobby` | Host | All | Players, teams and settings. Only the host's own screen can change a team |
| `outfit` | Player | Host | Small description of clothes and body shape, deleted after the match. Optional |
| `code` | Host | All | The key of the next match, after Play again |
| `start` | Host | All | Start time and rules |
| `shot` | Player | Host | Gun, hit area, outfit match, direction, time |
| `hit` | Host | Attacker and hit player | Attacker, gun, area, damage, new health |
| `eliminated`, `respawn` | Host | All | Player, attacker and gun |
| `kills` | Host | A player who came back | The list of eliminations so far |
| `grenadeThrow` | Player | Host | Landing spot and time left |
| `grenadeWarn`, `grenadeBlast` | Host | Players nearby | Direction, distance and damage |
| `heal`, `healCancel`, `swap`, `pickup` | Player | Host | Action |
| `position` | Player | Host | Position, accuracy and direction |
| `map` | Host | Each player | Teammates always; opponents only if the option is on |
| `face` | Player | Attacker, through the host | Short, small clip, only if the camera is on |
| `score`, `end` | Host | All | Scores or final results |

Phones measure the delay to the host often, so shot times can be compared.

If a player disconnects, hold their place for 10 seconds. If the host is silent for 3 seconds or leaves, show a 10-second countdown while trying to connect again, then end the match and show the last scores.

## Hits

1. The back camera runs detection all the time, about 10 to 15 times a second, less on weak phones (**to test**).
2. On firing, take the newest detection and move it by how far the phone has turned since.
3. Check whether the centre of the screen is on the head, body or a limb. If not, it is a miss.
4. Make a small description of that person's clothes and body shape, and send it with the shot.
5. The host scores each living opponent using the clothes, a little of the body shape, the attacker's direction, the players' rough positions, and whether the opponent's phone is pointing back.
6. If the best match is clearly ahead of the second, count the hit. If not, it is a miss.

Never use face recognition.

Damage falls to nothing beyond a gun's range. Ranges depend on the arena and are set in phase 4 playtests.

## Positions and grenades

- Outdoors, use GPS. Indoors, begin at a shared starting point and add steps and compass direction.
- Send the accuracy with each position, and draw uncertain dots larger and fainter.
- For a grenade, use the phone's tilt and an assumed holding height of 1.4 metres (**to test**) to get the distance to the floor.
- If a position is too uncertain to choose between 80 and 50, use 50.

## Front camera and face box

Ask the phone whether both cameras can run together.

| Phone | Camera on | Camera off |
| --- | --- | --- |
| Can run both | Face box always shown | No box and no capture |
| Cannot run both | Box shown only on eliminations, during the respawn wait | No box and no capture |

## Recording

Draw the camera view and match screen into one 1920 by 1080 video at 30 frames per second, with game sound. Save it through the system media store so it appears in the gallery. Drop to 1280 by 720 if the game slows. Stop safely when storage is low, a call arrives or the app closes.

## Screen direction

Lock the app to landscape, both ways round, on phones and tablets. No screen turns upright. Keep controls clear of camera cut-outs and gesture areas, and put panels in two columns so little scrolling is needed.

## Motion

| Movement | Length | Feel |
| --- | --- | --- |
| Button press | 0.15 seconds | Shrinks slightly |
| Panel opens or closes | 0.35 to 0.5 seconds | Quick start, soft landing |
| List items appear | 0.05 seconds apart | One after another |
| Hit on the match screen | Under 0.1 seconds to appear | Instant, then fades |

- Animate only position, scale and opacity.
- Motion must never delay a shot, a hit or a warning.
- Aim for 60 frames per second in menus, and never under 30 in a match on Low.
- Follow the phone's reduced motion setting, and offer a switch in settings.
- No more than 3 flashes in any second.

## Speed and size budgets

| Budget | Limit |
| --- | --- |
| Download | 50 MB for one APK that covers all supported phones and tablets |
| Memory in a match | 350 MB on a 2 GB phone |
| Attacker sees the shot | 50 ms |
| Hit player sees the damage | 150 ms |
| Face reaction | 1 second |

Weak phones use a smaller detection image, fewer detections a second, simple effects and no recording.

## Permissions

Ask for each one when it is first needed, with a one-line reason.

| Permission | When | If refused |
| --- | --- | --- |
| Back camera | First match or practice with the camera | Cannot play |
| Local network | Host or join | Cannot play with others |
| Location | First match with the map | Play with a less accurate map |
| Front camera | Turning on face reactions | Off |
| Microphone | Turning on voice in recordings | Off |

## Builds

GitHub Actions runs the tests on every pull request. A version tag builds and signs `ZORDAR.apk`, checks its size and attaches it to a draft GitHub Release, which the owner publishes. See [how to release](RELEASE.md). The file name never changes, so this link always works:

`https://github.com/BijoySarkar19/zordar/releases/latest/download/ZORDAR.apk`

The signing key lives only in GitHub's encrypted secrets and in the owner's own backup. Losing it means players cannot update.
