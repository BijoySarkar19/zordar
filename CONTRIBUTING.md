# Contributing to ZORDAR

Thank you for helping. Code is only one way to contribute: art, sound, translation, testing and writing all count.

## Your first contribution

1. Read the [README](README.md) and the [code of conduct](CODE_OF_CONDUCT.md).
2. Choose a task from [good first issues](docs/GOOD_FIRST_ISSUES.md), or suggest your own idea in an issue.
3. Comment on the issue so two people don't do the same work.
4. Tap **Fork** at the top of the repository. This makes your own copy.
5. Make your change in your copy.
    - **On the GitHub website:** open the file, tap the pencil, edit it and commit.
    - **On a computer:** use the commands below.
6. Open a pull request and fill in the short form.

```bash
git clone https://github.com/YOUR-USERNAME/zordar.git
cd zordar
git checkout -b fix-short-description
# make your change
python3 scripts/check_repo.py
git add .
git commit -m "Fix short description"
git push origin fix-short-description
```

To work on the app, install [Flutter 3.32.5](https://docs.flutter.dev/get-started/install) and Android Studio, connect a phone with USB debugging on, then:

```bash
cd app
flutter pub get
flutter run
```

Before you open a pull request, run `dart format lib test`, `flutter analyze` and `flutter test` in the `app` folder.

## What happens next

Automatic checks look for broken links, damaged images and files that are too large. They also test the app and build an APK. Then a maintainer reviews your work. They may ask for changes, which is normal and not a rejection.

## Ways to help without code

- **Test:** open a Phone test issue and tell us how your phone does.
- **Art and sound:** follow the [brand guide](docs/BRAND.md).
- **Translate:** Hindi, Bengali and other languages.
- **Write:** make the guides clearer.

## Rules for good pull requests

- Explain what changed and why.
- Keep it small. Two small pull requests are easier to review than one large one.
- Keep the app light. The download target is under 50 MB, so compress images and sounds.
- Follow the [product requirements](docs/PRD.md). To change a rule, open an issue first.
- Do not add anything that uploads camera, microphone, location or player data.
- Do not include photos or recordings of people without their permission.
- Never commit passwords, keys or signing files.

## Original work only

Submit only work you made, or work whose licence allows it here. Say where it came from. We cannot accept names, characters, weapons, maps, sounds or images taken from other games.

If you used an AI tool, say so in the pull request, and check the result yourself.

## Licence of your contribution

By contributing, you agree that your code is released under the [Apache License 2.0](LICENSE) and your art and sound under [CC BY 4.0](LICENSE-ART.md).
