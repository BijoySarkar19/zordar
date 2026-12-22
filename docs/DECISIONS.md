# Decisions

What was chosen while building the app, where the [product requirements](PRD.md) left a gap or the plan had to change. If a phone test proves one of these wrong, change it here too.

## Rules the PRD did not set

| Question | Choice | Where |
| --- | --- | --- |
| Shots before a reload, reload time, firing speed and range of each gun | Starting values for playtests. They are kept apart from the fixed rules | `app/lib/rules/tuning.dart` |
| May a protected player shoot? | No. Protection works both ways, so nobody can use it to attack | `match_engine.dart` |
| What happens after Step out? | The player cannot shoot or be hit, and returns through the respawn wait | `match_engine.dart` |
| Colours of the body image | One hit area turns yellow below 25 damage and red from 25 up | `hud_art.dart` |
| Picking up a gun you already carry | It fills that gun's magazine | `match_engine.dart` |

## Changes to the plan

**One encrypted connection for everything.** The specification asked for reliable messages for events and fast ones for positions. Positions now use the reliable connection too. It is simpler and gives one place to check and encrypt messages. If the hotspot test shows delay, separate fast messages are the first thing to try.

**MediaPipe only.** The comparison was meant to include MoveNet, but its official downloads no longer worked in December 2026. The app has the small and the full MediaPipe pose models instead, and **Settings** can switch between them. Dropping one of them would make the APK several MB smaller.

**No usage reports.** MediaPipe for Android normally sends usage figures to Google. ZORDAR replaces that part with empty code, so nothing is sent. Check this again whenever MediaPipe is updated.

**Face pictures pass through the host.** Phones connect only to the host, so the host's phone hands a face picture to the player who fired. It is not saved there.

**Recording turns your own front camera off.** Few phones can use both cameras and record at once. While you record, your face is not captured. You can still see the faces of players you hit, if they share them.

**iPhone.** It uses Apple's own body detection, so no model is included. Recording and firing with the volume button are not available there.

**ARM phones only.** The released APK leaves out code for Intel processors, which saves about 10 MB. Emulators need a debug build, or a release built with `ZORDAR_EMULATOR=true`. GitHub tests both, because the first phone test found a crash that only the released build had.

**A code to type.** The host's lobby shows 12 letters and digits under the picture code, for a phone that cannot scan. They hold the end of the host's address, one of 16 ports, a secret and a check for typing mistakes. The start of the address comes from the guest's own address, because both are on the same network. On a very large network, such as some offices, it may not find the host, but scanning still works. The match key is worked out from the secret, slowly on purpose, so that someone listening to the network cannot quickly try every secret.

**Back asks first.** On Home it asks before closing the game. In a lobby or a match it asks before leaving. During a match the question is see-through, and the match does not wait. **Step out** has its own button.

**One key for test apps.** GitHub keeps one signing key for test builds, so a new one installs over the last. It is only for testing: anyone who can open a pull request could read it. Each pull request and `main` have their own copy until the key exists on `main`. If GitHub drops it, for example after a week without builds, the next build makes a new one, and the old app must be removed once.

## Known limits

- The map has one fixed scale, so the far side of a large outdoor arena can lie past its edge.
- Indoor positions become less certain with every step. The dots grow and fade to show it.
- Outfits are told apart by colour only. Two players in the same colours will be confused, and the shot then counts as a miss.
