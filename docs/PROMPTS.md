# Prompts for Claude Code

Open Claude Code in the `zordar` folder, then paste one prompt at a time. Claude Code reads `CLAUDE.md` by itself. Wait for each check to pass before you use the next prompt.

## Before you start

You need a GitHub account and Claude Code. To run the app from a computer, you also need Git, Flutter and Android Studio. The first prompt checks what is missing.

## 1. Put the project on GitHub

```text
Read CLAUDE.md and docs/BUILD_PLAN.md. Check whether Git, the GitHub CLI, Flutter and Android Studio are installed, and help me install what is missing, one step at a time.

Then help me put this folder in a new public GitHub repository called "zordar" on my account, BijoySarkar19. Use this description: "Open-source AR laser tag for Android phones and tablets. Turn your house into the arena with up to 12 friends in Solo, Duo or Squad. Plays over Wi-Fi or a hotspot with no internet, no sign-up and no extra gear. In development."

Add these topics: augmented-reality, laser-tag, android, flutter, multiplayer-game, mobile-game, computer-vision, offline-first, open-source, game.

Show me what you will publish and ask before you create the repository or push. Then finish the rest of Phase 1.
```

## 2. Hit test app

```text
Read docs/PRD.md, docs/TECH_SPEC.md and Phase 2 of docs/BUILD_PLAN.md. Give me a short plan first and wait for my approval.

Build only the hit test app. Compare the two detection options and tell me which you chose and why, with measurements. Have GitHub build an APK.

Then give me a simple test to run on my two phones, with a table to fill in. Don't start Phase 3 until I send you the results.
```

## 3. Fix the hit test

```text
Here are my hit test results: [paste your table or the app's log]

Find the most likely cause of the misses, fix that one thing, and give me a new APK and a shorter test. If we still can't reach 8 of 10, tell me honestly and suggest changes to the rules.
```

## 4. Core match

```text
The hit test passed. Read Phase 3 of docs/BUILD_PLAN.md and give me a plan.

Write the rules first, with tests that load docs/game_rules.json. Then build hosting, joining, teams, respawn, the timer and results. Match the look and motion of design/home-screen.html for Home, Host, Lobby and Join. Add automatic tests with 12 simulated players.
```

## 5. Full game

Use this once for each item in Phase 4, in order.

```text
Build the next unfinished item in Phase 4 of docs/BUILD_PLAN.md, and only that item. Check docs/PRD.md for its rules and the matching design in assets/readme or design. Add tests, open a pull request, and tell me what to try on my phone.
```

## 6. Check low-cost phones

```text
Measure the APK size, memory in a match and frames per second. Compare them with the budgets in docs/TECH_SPEC.md. List what is over budget, biggest first, and fix the top one. Say clearly which numbers come from an emulator and which from a real phone.
```

## 7. Website

```text
Read docs/WEBSITE.md and website/README.md. The landing page is already built in website/landing. Help me put it on Vercel, then build the download page in website/app in the same style, with structured data, link previews and Vercel Web Analytics. Run the checks at the end of the file, and show me previews before publishing.
```

## 8. Review before launch

```text
Act as a careful outside reviewer. Compare the app with docs/PRD.md, PRIVACY.md, TERMS.md and SAFETY.md. Look for data leaving the match, ways to cheat, crashes, missing features and unclear screens. List problems by how serious they are. Don't fix anything until I choose.
```

## 9. Launch

```text
Read Phase 6 of docs/BUILD_PLAN.md. Prepare the first release: version number, changelog, signed APK, checksum and release notes. Explain how to back up the signing key, and check Google's current rules for apps installed outside the Play Store in India. Ask me before publishing.
```

## When something goes wrong

```text
This is what I did: [steps]
This is what happened: [paste the error or attach a screenshot]
This is what I expected: [result]

Find the real cause before you change anything. Fix it, add a test so it can't come back, and explain it in simple words.
```
