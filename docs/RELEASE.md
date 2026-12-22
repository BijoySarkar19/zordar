# How to release a version

GitHub does the building. You make the signing key once, then push a tag for each version. Nothing is public until you press **Publish**.

## Once: make the signing key

The key proves that an update really comes from you. **If you lose it, players cannot update and must reinstall.** Never send it to anyone, and never put it in this repository.

1. Make a folder outside this project, for example `Documents\zordar-key`, and open PowerShell there.
2. Run this. It asks for a password and a few questions. Do not enter an address or anything private, because the answers can be read from the app.

   ```powershell
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore zordar.jks -alias zordar -keyalg RSA -keysize 4096 -validity 10000
   ```

3. Save the password in a password manager.
4. Copy `zordar.jks` to two safe places, such as a USB stick and private cloud storage.
5. Copy the key as text, ready to paste:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\zordar.jks")) | Set-Clipboard
   ```

6. On GitHub, open the repository's **Settings**, then **Secrets and variables**, then **Actions**. Add these four with **New repository secret**:

   | Name | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | The copied text |
   | `ANDROID_KEYSTORE_PASSWORD` | The password |
   | `ANDROID_KEY_PASSWORD` | The same password |
   | `ANDROID_KEY_ALIAS` | `zordar` |

The app's ID, `io.github.bijoysarkar19.zordar`, can never change after the first release either.

## Once: register with Google

Google is starting to require that Android apps come from a registered developer, including apps installed outside the Play Store. Checked on Google's pages on 22 December 2026:

- The first countries are Brazil, Indonesia, Singapore and Thailand. Google says the rest of the world follows in "2027 and beyond". The pages do not give a date for India.
- An unregistered app can still be installed, but the player must first go through a one-time setup that includes a 24-hour wait.

| Account | Cost | What it needs | Limit |
| --- | --- | --- | --- |
| Limited distribution | Free | A Google account with 2-step verification and a payments profile | 50 devices, each approved by its owner |
| Full distribution | $25 | Photo ID and proof of address | None |

A public game needs full distribution in the end. The limited account is enough for testing with friends, and can be changed to a full one later. Read [Google's current page](https://developer.android.com/developer-verification) before you choose. You then register the app's ID and the key's SHA-256 fingerprint.

## Each version

1. Check that every item in the [build plan](BUILD_PLAN.md) that the version needs has passed on real phones.
2. In `app/pubspec.yaml`, raise the version. In `0.2.0+2`, players see `0.2.0`, and the number after `+` must go up by one every time.
3. In `CHANGELOG.md`, rename `Unreleased` to the version, for example `## 0.2.0`.
4. Merge that into `main`, then push a tag with the same version:

   ```powershell
   git switch main; git pull; git tag v0.2.0; git push origin v0.2.0
   ```

5. Wait for **Release** to finish under **Actions**. It runs the tests, signs the app, checks its size and makes a draft.
6. Under **Releases**, open the draft. Download `ZORDAR.apk` and try it on a phone, including installing it over the older version.
7. Press **Publish release**. The download page shows it at once.

## If something is wrong

Do not replace the file in a published release, because people may have checked its code already. Delete the draft if it is not published. If it is, release a new version.
