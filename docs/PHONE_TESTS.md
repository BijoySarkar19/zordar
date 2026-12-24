# Tests on real phones

An emulator cannot show whether hits, delay, heat, hotspots or GPS are good. These tests can. Write each result in a **Phone test** issue.

## Get the test app

1. Sign in to GitHub, open **Actions**, then **App**, then the newest run with a green tick.
2. Under **Artifacts**, download `ZORDAR-test-apk` and unzip it.
3. Send `ZORDAR.apk` to each phone and install it. Android asks you to allow this once.

If Android says **App not installed**, remove the old ZORDAR first, then install again. Test builds made before 23 December 2026 each had a different key, so they cannot replace each other.

## 1. Does it open? (one phone, 5 minutes)

1. Open ZORDAR, allow the camera and pick a name.
2. Look at Home, Guns, Settings and Buttons. Does anything overlap or look wrong?
3. Turn the sound up and play **Practice**. Do the shots and hits sound good?

4. Press **Host**, then **Open lobby**, then **Scan outfit**. Point the phone at someone. Does the line around the frame fill?
5. Scan again with **Use the front camera**. Lean the phone on something and stand 2 metres back. Do you see yourself, and does it finish?
6. Press the phone's Back button in the lobby and on Home. Does it ask before it leaves?

**Pass:** nothing crashes, and it stays sideways. This finishes phase 1.

## 2. The hit test (two phones, 20 minutes)

1. On phone A turn on the hotspot. Connect phone B to it.
2. On A press **Host**. On B press **Join** and scan the code. Do it once more with **Type the code instead**. Start a Solo match. After a match, press **Play again**: is the code new, and is B still in the lobby?
3. Stand 5 metres apart in normal room light. B stands still.
4. A aims at B and fires 10 shots, one at a time. Count the ones that hit.
5. On A, open **Settings**, then **Hit test log**, and copy the report.
6. Repeat at 2 and 8 metres. Also aim at the head, an arm and a leg. The word under the crosshair should name the right part.

**Pass:** 8 of 10 at 5 metres, and most delays under 150 ms. This finishes phase 2.

**If it fails, stop here.** The plan is to try coloured armbands and to change the PRD before going on.

## 3. A full 1v1 (two phones, 15 minutes)

Play 5 minutes to the end. Heal, throw a grenade, swap guns, and let a player be eliminated and return. Turn Wi-Fi off on B for 4 seconds, then on again. At the end, start another match and close ZORDAR on the host.

**Pass:** B comes back, and both phones show the same final score. When the host closes, B counts down from 10 and shows the scores. This finishes phase 3.

Also check the match screen:

- Hold **Fire** with the rifle and the SMG. Do they fire until the magazine is empty, reload by themselves and go on? Do the shotgun and sniper fire once, with a ring that fills before the next shot?
- Hit a head. Does the blood appear on the head, and stay there when the player moves?
- Eliminate somebody. Does a gold skull show above the crosshair, and does it get in the way of the next shot?
- Show both skulls to somebody who does not know the game. Can they tell who won and who is out, without reading?
- Heal, Reload and Grenade show only when they are of use. Is one ever missing when you need it?
- Tap the skull and number below the map. Does it show every elimination?

## 4. The extras (one or two phones)

- Turn on the front camera on both phones, then hit each other. Does the face box show the other player?
- Record one minute. Does everyone see who is recording? Does the video open in the gallery, with sound?
- Turn the front camera on, then record. Is your face in the video, or does the phone say it cannot film both cameras?
- Walk around for two minutes. Does the map roughly follow you, indoors and outdoors?
- Play for 20 minutes. Write down the battery used, and whether the phone got hot.

## 5. Everyone (up to 12 phones)

Duo and Squad need at least 4 phones. In the lobby, check that the teams are random, that the host can tap a player and then a team or another player, and that a guest cannot move anyone.

Use a Wi-Fi router, because most hotspots do not allow that many guests. Include one phone with 2 GB of memory.

**Pass:** the match finishes without a crash. This finishes phase 4.
