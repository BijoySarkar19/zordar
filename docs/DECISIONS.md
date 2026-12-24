# Decisions

What was chosen while building the app, where the [product requirements](PRD.md) left a gap or the plan had to change. If a phone test proves one of these wrong, change it here too.

## Rules the PRD did not set

| Question | Choice | Where |
| --- | --- | --- |
| Shots before a reload, reload time, firing speed and range of each gun | Starting values for playtests. They are kept apart from the fixed rules | `app/lib/rules/tuning.dart` |
| May a protected player shoot? | No. Protection works both ways, so nobody can use it to attack | `match_engine.dart` |
| What happens after Step out? | The player cannot shoot or be hit, and returns through the respawn wait | `match_engine.dart` |
| Colours of the body image | One hit area turns yellow below 25 damage and red from 25 up | `hud_art.dart` |
| How close a shot must be | On the body, or beside it by up to 7% of the length of the trunk plus 0.8% of the picture's height. The detector and a hand are never exact | `aim.dart` |
| When is a connection lost? | After 3 seconds without a word. Phones speak every 0.7 seconds | `tuning.dart` |
| Picking up a gun you already carry | It fills that gun's magazine | `match_engine.dart` |

| How fast does the rifle fire? | 5 shots a second while held. The SMG fires 7. The rifle does more damage and reaches further, so at the SMG's speed nobody would choose the SMG | `tuning.dart` |

## Changes to the plan

**A calmer match screen.** After the first real matches, the separate swap button went away, because tapping the gun on the shoulder already did the same. The hit message moved beside the map, and the buttons on the right have more room. A saved layout keeps every place the player chose. It was still too full, so buttons that are of no use at that moment now go away, and the list of eliminations shrinks to one number after 5 seconds. The working design and the pictures in `assets/readme` show this screen, without the score limit below the time.

**Skulls for an elimination.** A message in words was easy to miss, so a gold skull tells the winner and a cracked one tells the player who is out. The cracked skull took the place of the falling figure and the ghost, because one sign is quicker to understand than three.

**One encrypted connection for everything.** The specification asked for reliable messages for events and fast ones for positions. Positions now use the reliable connection too. It is simpler and gives one place to check and encrypt messages. If the hotspot test shows delay, separate fast messages are the first thing to try.

**MediaPipe only.** The comparison was meant to include MoveNet, but its official downloads no longer worked in December 2026. The app has the small and the full MediaPipe pose models instead, and **Settings** can switch between them. Dropping one of them would make the APK several MB smaller.

**No usage reports.** MediaPipe for Android normally sends usage figures to Google. ZORDAR replaces that part with empty code, so nothing is sent. Check this again whenever MediaPipe is updated.

**Face pictures pass through the host.** Phones connect only to the host, so the host's phone hands a face picture to the player who fired. It is not saved there.

**Your face in the video, where the phone allows it.** Filming with both cameras and finding people at the same time is more than many phones can do. ZORDAR asks for it when recording starts. If the phone refuses, the front camera turns off, the player is told, and the video shows the back camera. With both, the video is at most 720p. Only the player's own face is recorded. Other players agreed to a short reaction, not to being filmed. Turning the front camera off during a recording ends the video, because the camera must really stop.

**A second look at the middle.** The first match on real phones had many shots that saw nobody. The detector shrinks each picture to 224 points, so a player 6 metres away is only about 50 points tall. When nobody large is near the crosshair, the middle of the picture is searched again at twice the size. Low graphics leaves this out.

**Fast phones move up to the full model.** A match starts with the small model. If it needs less than 45 ms a picture, the phone changes to the full one, and goes back if that needs more than 90 ms. The test log says which one was used.

**People are followed between pictures.** The game measures how fast each player moves across the picture and moves the body along, for at most a quarter of a second. Somebody the detector misses is kept for 0.3 seconds.

**iPhone.** It uses Apple's own body detection, so no model is included. Recording and firing with the volume button are not available there.

**ARM phones only.** The released APK leaves out code for Intel processors, which saves about 10 MB. Emulators need a debug build, or a release built with `ZORDAR_EMULATOR=true`. GitHub tests both, because the first phone test found a crash that only the released build had.

**A code to type.** The host's lobby shows 12 letters and digits under the picture code, for a phone that cannot scan. They hold the end of the host's address, one of 16 ports, a secret and a check for typing mistakes. The start of the address comes from the guest's own address, because both are on the same network. On a very large network, such as some offices, it may not find the host, but scanning still works. The match key is worked out from the secret, slowly on purpose, so that someone listening to the network cannot quickly try every secret.

**No code comes again.** Each match has a random secret, one of about 550 billion. The host's phone remembers the ones it used and never picks them again. Two different phones cannot compare theirs, because there is no server, so between phones it is only extremely unlikely. An old code opens nothing, because its key is gone.

**Body shape, not faces.** The scan also keeps three numbers: how wide the shoulders and hips are, and how long the legs are, compared with the trunk. They come from the points the detector already finds. They count for little, because they change as people turn and bend, so only a big difference can decide between the same clothes. How much they help is not measured yet. The face is left out. A description of a face that can pick out a person is sensitive data, players can be as young as 13, and at 5 metres a face is only a few points wide in the picture.

**The host arranges the teams.** Teams are mixed again each time somebody joins or leaves the lobby. This stops once the host moves, swaps or shuffles players, or a match starts, so the host's work is never undone. After that a new player goes to the team with the most room, or to a new team when one is needed, and **Play again** keeps the teams. No message from another phone can change a team.

**Back asks first.** On Home it asks before closing the game. In a lobby or a match it asks before leaving. During a match the question is see-through, and the match does not wait. **Step out** has its own button.

**One key for test apps.** GitHub keeps one signing key for test builds, so a new one installs over the last. It is only for testing: anyone who can open a pull request could read it. Each pull request and `main` have their own copy until the key exists on `main`. If GitHub drops it, for example after a week without builds, the next build makes a new one, and the old app must be removed once.

## Known limits

- The map has one fixed scale, so the far side of a large outdoor arena can lie past its edge.
- Indoor positions become less certain with every step. The dots grow and fade to show it.
- Outfits are told apart by colour, with a little help from body shape. Two players of similar build in the same colours will be confused, and the shot then counts as a miss.
