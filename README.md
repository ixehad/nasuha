# Nasuha

A free app for iPhone and iPad, with its source code published, that sends one Qur'an ayah a day on the topics you pick, with the story and time of its revelation, a translation, and the ayahs around it.

No accounts, no analytics, no ads. Everything stays on the device. See [PRIVACY.md](PRIVACY.md).

## Layout

| Path | What |
|---|---|
| `project.yml` | XcodeGen spec. The `.xcodeproj` is generated, not committed. |
| `Nasuha/` | The iOS app (SwiftUI, iOS 17+) |
| `Packages/NasuhaCore/` | Content reader (GRDB), SwiftData models, topic catalog, colour tokens. Builds and tests on macOS. |
| `tools/build_content.py` | Builds `Nasuha/Resources/nasuha.sqlite` from `content-src/`. The only way content gets into the app. |
| `content-src/` | Source files. See `content-src/README.md` and `CONTENT-POLICY.md`. |
| `tools/build_privacy_page.py` | Builds the privacy web page `docs/privacy/index.html` from `PRIVACY.md`. |
| `docs/` | Release checklist and the privacy web page (served by GitHub Pages) |

## Build

Needs Xcode 16+ with the iOS platform installed, XcodeGen (`brew install xcodegen`) and Python 3 with PyYAML.

```bash
python3 tools/fetch_sources.py --agree-tanzil-terms --quranenc --mukhtasar   # approved sources
python3 tools/fetch_sources.py --qul-zip FILE                    # English Al-Mukhtasar from QUL
python3 tools/check_sources.py                                   # stops if any text changed
python3 tools/build_content.py                                   # builds nasuha.sqlite
echo 'DEVELOPMENT_TEAM = YOUR_TEAM_ID' > Config/Signing.local.xcconfig
xcodegen generate
open Nasuha.xcodeproj
```

QUL's downloads need a free account, so download the JSON file of the [English Al-Mukhtasar](https://qul.tarteel.ai/resources/tafsir/english-al-mukhtasar) while signed in and pass the zip file to `--qul-zip`. It must match the checksum QUL publishes.

When QUL publishes a new version, update `QUL_ENGLISH` in `tools/fetch_sources.py` (version, date and checksum), upload the zip to the `nasuha-sources` bucket as `qul/english-al-mukhtasar-<version>.zip`, set `QUL_FILE` in `ci_scripts/ci_post_clone.sh` to that name, then review the text and update the lock file.

For a release build use `python3 tools/build_content.py --release`, which fails if any sample set is included.

### Cloud build (Xcode Cloud)

Xcode Cloud builds from GitHub and sends builds to TestFlight, so no local build is needed. Builds start by hand, from Xcode or from App Store Connect (Xcode Cloud, Start Build), so pushes do not use compute hours. After each clone it runs `ci_scripts/ci_post_clone.sh`, which:

1. installs XcodeGen and PyYAML;
2. downloads the approved sources and checks them against `tools/sources.lock.json` (`tools/check_sources.py`). QUL's file comes from Nasuha's private R2 bucket, `nasuha-sources`, which holds it unchanged, and must match QUL's checksum. For this the workflow sets `NASUHA_SOURCES_URL` (the bucket's S3 address) and, as secrets, `NASUHA_SOURCES_KEY_ID` and `NASUHA_SOURCES_SECRET` (the Access Key ID and Secret Access Key of a read-only R2 API token for that bucket, not the token value). The build stops if Tanzil, QuranEnc or QUL has changed any text. Review the change, then run `python3 tools/check_sources.py --write` and commit the lock file;
3. builds the content database with `--release`;
4. writes the Team ID (the workflow's `NASUHA_TEAM_ID` environment variable if set, otherwise Xcode Cloud's own `CI_TEAM_ID`), sets the build number from `CI_BUILD_NUMBER`, and generates the Xcode project.

## Tests

```bash
python3 -m unittest discover -s tools/tests      # content pipeline and validation
cd Packages/NasuhaCore && swift test             # reader, models, palette contrast
```

After editing `PRIVACY.md`, run `python3 tools/build_privacy_page.py`; a test fails while the web page is out of date. Keep the Privacy and terms screen in `Nasuha/Screens/AboutScreen.swift` in step with it.

The Python tests also rebuild `Packages/NasuhaCore/Tests/NasuhaCoreTests/Fixtures/content-fixture.sqlite`, which the Swift tests read. Fixtures hold placeholder strings ("FIXTURE 2:3"), never Qur'an text.

## Content rules

Read `CONTENT-POLICY.md` before adding anything. The build fails when a story or timing block has no refs, a book is not on the allowlist, a hadith or asbab report is not graded sahih or hasan, an ayah key does not exist, or a set has no context ayahs.

## Licence

The code is under the [PolyForm Noncommercial License 1.0.0](LICENSE).

**You may:** use the app and its code for free, study it, change it, and share it, for personal, religious, educational or other non-commercial purposes.

**You may not:** sell the app or a copy of it, publish a paid or ad-supported version, or use the code in a commercial product.

**Name and logo:** "Nasuha" and its logo are not covered by the licence. A copy or changed version must use its own name and logo.

The code is publicly available, but this is not an OSI-approved open-source licence, because those licences cannot forbid selling.

Qur'an text, translations, tafsir and fonts keep their own licences. See `CREDITS.md`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
