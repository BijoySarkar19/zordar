# Product requirements

ZORDAR is a free, open-source phone game that turns real rooms into a team deathmatch arena for up to 12 friends. This page is the source of truth for the rules. To change a rule, open a **Feature idea** issue first.

Numbers are also in [game_rules.json](game_rules.json), for the code to load. The [technical specification](TECH_SPEC.md) says how it is built.

## Who it is for

Groups of 2 to 12 friends who want to play in person, with the phones they already have. Players must be at least 13, with a parent's permission if under 18.

## Home screen

The whole game runs in landscape, from Home to results, and turns either way up. Everything can be reached from Home in one tap. The [working design](../design/home-screen.html) shows the look and motion.

| On Home | What it opens |
| --- | --- |
| Solo, Duo or Squad | Sets the mode without leaving Home |
| Host | Mode, arena, match time, opponents on the map and score limit, then the lobby |
| Join | The code scanner, or a box to type the code |
| Your kit | Choose two guns, with one in hand and one on the shoulder |
| Buttons | The button editor |
| Practice | Target practice for 15 seconds, which anyone can skip |
| Videos | Matches recorded on this phone |
| Scores | Results kept on this phone |
| Safety | The safety rules |
| Help | How to play, and how to contribute |
| Settings | Sound, graphics, controls, match buttons, front camera and motion |
| Profile | Nickname and colour. There is no account |

## First launch

1. Choose a nickname and colour.
2. Allow the camera, with a plain explanation.
3. Choose whether to share face reactions.
4. Read the safety rules and tap OK.
5. Practise, or skip.
6. Adjust the buttons, or skip.
7. Host or join a match.

## Motion

Movement is smooth across the whole game: panels slide up, lists arrive one item after another, players pop into the lobby and buttons react to every touch.

- Motion never delays a shot, a hit or a warning.
- It gets simpler on weak phones, and when the phone or player asks for reduced motion.

## Match

Every mode is a respawn deathmatch. The host picks the arena and a match time of 5, 10 (recommended), 15, 20 or 30 minutes. A score limit is optional and starts at 30.

| Mode | Teams | Players |
| --- | --- | --- |
| Solo | Everyone for themselves | 2 to 12 |
| Duo | Up to 6 teams of 2 | 4 to 12 |
| Squad | 2 or 3 squads of up to 4 | 4 to 12 |

- **Arenas:** one room, whole house or outdoors.
- **Respawn:** 5 seconds out, then 3 seconds of protection.
- **Joining:** everyone joins the same way, in every mode: connect to the host's Wi-Fi or hotspot, then scan the host's code or type it, and choose a nickname. There is one code for the whole match, no team codes and no sign-up. Every match gets a new code, also after **Play again**, and the old one stops working. A phone never uses the same code twice. Players who are already in stay in.
- **Outfit scan:** before a match, players can scan their clothes and body shape, so the game can tell them apart. A friend does it with the back camera, or the player does it alone with the front camera. Nobody has to. A match starts without it, but shots at someone who did not scan may not count when there are three or more players.
- **Teams:** in Duo and Squad, players are put into random teams as they join. Only the host can change them, by moving a player, swapping two, or shuffling everyone, and only before the match starts.
- **Lost connection:** if the host's phone or its connection is gone, every guest sees a 10-second countdown while the phone tries to connect again. Then the match ends with the last scores. A guest who drops out keeps their place for the same 10 seconds.
- **Results:** eliminations, deaths, accuracy, damage and best player.

## Damage

Each player has 100 health. The same values apply to everyone, and both players see the same number. Nothing can be bought or upgraded.

| Gun | Head | Body | Arm or leg |
| --- | --- | --- | --- |
| Rifle | 40 | 20 | 10 |
| SMG | 30 | 15 | 5 |
| Shotgun, close range | 50 | 30 | 20 |
| Sniper | 70 | 50 | 30 |

The rifle and SMG keep firing while the button is held, and go on after a reload. An empty magazine reloads by itself. A player can also reload earlier with the Reload button. The shotgun and sniper fire once for each press, and then have to be pumped or bolted before the next one. That can be heard, and takes 1 second for the shotgun and 1.7 for the sniper.

No single shot eliminates a player with full health. These are starting values, to be tuned in playtests.

## Guns

Each player chooses two guns before the match. One is in hand, one is on the shoulder, and tapping the one on the shoulder swaps them. The choice is locked until the match ends.

No gun ever runs out of ammunition. Each gun has a magazine, and the player must reload when it is empty.

## Grenades

Each life starts with one grenade.

| Distance from the blast | Damage |
| --- | --- |
| Up to 1.5 metres | 80 |
| 1.5 to 4 metres | 50 |
| Beyond 4 metres | 0 |

1. The player taps the grenade button and aims at the floor. The pin sound plays and a 5-second countdown starts at the top of their screen.
2. They can cancel at any time before throwing, and keep the grenade.
3. Once it is thrown, nearby players see a marker with its direction and distance, and hear ticking that speeds up.
4. It goes off when the countdown ends. If it was not thrown, it goes off in the player's hand.

A blast can hurt opponents and the thrower, but not teammates.

## Healing

Each life starts with two heals. A heal takes 3 seconds and restores 30 health, up to 100. The player cannot shoot while healing, and opponents can still hit them. Cancelling keeps the heal and adds no health.

## Pickups

A living player can aim at an eliminated player up close and take one gun, plus unused heals and grenades. The limit is 4 heals and 3 grenades. Picked-up items are lost on elimination, and everyone respawns with their starting kit.

## Match screen

Everything is small, see-through and near the edges. Only the two scores have filled boxes. A thin dark shadow keeps the rest readable.

- **Body image:** head, body, arms and legs are marked separately. White means no damage, yellow light and red heavy. The number beside it is the health left.
- **Crosshair:** turns red on a player and names the part it is on: head, body, arm or leg.
- **Scores:** the player's team in a blue box and the best other team in a red one, with the time between them. If there is a score limit, it is shown below the time.
- **Hit message:** attacker's name, gun icon and damage.
- **Eliminations:** below the map, a skull with the number so far. Each new one shows for 5 seconds: who, which gun, a skull and whom. Every player sees it. A tap opens the whole list for this match.
- **Headshot:** a cartoon splash of blood on the head that was hit, with its own sound. It can be turned off in Settings.
- **You eliminated somebody:** a gold, angry skull over crossed guns pops up above the crosshair with the player's name, and floats away after 1.5 seconds.
- **You are eliminated:** the screen turns green, and a pale, cracked skull with crossed-out eyes lands in the middle. A ring around it fills until the respawn. It must be clear without reading. The controls are hidden until then.
- **Two skulls:** they differ in shape and not only in colour, so nobody mixes them up.
- **Only what is useful now:** Heal shows when the player is hurt and has a heal left, Reload when the magazine is not full, and Grenade when there is one left. The gun on the shoulder shows no number.
- **Next shot:** after a shotgun or sniper shot, a ring on the fire button fills until the gun is ready.
- **Buttons:** see Button editor. Volume-button firing is optional.
- **Always visible:** Step out and safety warnings cannot be made fully invisible.

## Button editor

Open it from Buttons on Home, or from Settings. It shows the match screen with all 16 buttons and displays in place.

- **Move:** drag anything to any place. It cannot leave the screen.
- **Size and transparency:** tap an item, then use the sliders. Step out stops at 60% transparent.
- **Layouts:** 3 saved layouts, kept on the phone.
- **Use for all:** copies the size and transparency to everything.
- **Mirror:** swaps left and right, for left-handed players.
- **Reset:** puts the current layout back to the start.
- **Overlaps:** items that touch turn red, and the panel names the other item. Players can still save.
- **Hide:** shrinks the panel so the whole screen is visible.

The editor cannot be opened while a match is being played.

## Live map

| On the map | Look | When it shows |
| --- | --- | --- |
| You | White arrow | Always |
| Your team | Blue dots | Always, in Duo and Squad |
| Opponents | A colour and shape for each team; all red in Solo | Only if the host turns it on |
| Eliminated player | Grey cross | Until respawn |
| Arena edge | White dashed line | Always |

Outdoors, positions come from GPS. Indoors, GPS can be wrong by more than a room, so the game adds step counting and compass direction. Indoor positions are approximate.

## Warnings

A warning appears only on the affected player's phone, with an OK button. The match continues for everyone, and there is no pause. A player who needs a break can tap Step out.

## Face reactions

A small camera button turns the front camera on or off at any time. It is off at first.

| Front camera | Face box | Your face |
| --- | --- | --- |
| On | Shown. It shows you, then switches to the player you hit if they are sharing too | Sent to players who hit you |
| Off | Hidden completely, leaving no empty box | Never captured or sent |

The only other use is the outfit scan, and only while a player who chose **Use the front camera** has that screen open. It keeps no picture and does not use the face.

 Phones that cannot run both cameras show it only on eliminations.

## Recording

A record button saves gameplay as a full HD MP4 to the gallery. Everyone sees a sign while someone records, including the player who records. If the front camera is on and the phone can film with both cameras, the player's own face is in the video too. Other players' faces are not. Phones that cannot keep up drop to 720p, and recording may be off on 2 GB phones.

## Devices

- Android 8 or later, with 2 GB of memory and about 500 MB of it free
- Phones and tablets, from one file under 50 MB
- Low, Medium and High graphics, chosen automatically. Low must hold 30 frames per second
- The same code builds for iPhone and iPad

## Speed targets

| Moment | Target |
| --- | --- |
| Attacker sees the shot effect | Under 50 ms |
| Hit player sees the damage | Under 150 ms |
| Attacker sees the face reaction | Under 1 second |

## Known hard problems

- Telling 12 players apart, especially in similar clothes
- Dark rooms
- Indoor positions for the map and grenades. The game cannot see walls
- Heat and memory on low-cost phones
- Hotspots that allow only a few guests
