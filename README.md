# Meltemi Birds

<a href="https://apps.apple.com/app/id6849900024"><img src="https://tools.applemarketingtools.com/api/badges/download-on-the-app-store/black/en-us" alt="Download on the App Store" height="40"></a>

Website: [meltemiapps.co.uk/meltemi-birds](https://meltemiapps.co.uk/meltemi-birds/)

[![Licence: GPL v3+](https://img.shields.io/badge/licence-GPLv3%2B-0E4A6E.svg)](LICENSE)

Every bird species of the world for iPhone, iPad and Apple Watch, offline. Names, groups, photos, voices, where and when each bird is recorded, and the stories people have told about them. It collects nothing ([PRIVACY.md](PRIVACY.md)).

- All 11,227 species of the IOC World Bird List 15.2, in 25 groups and 10 habitats, with names in up to 36 languages
- A bird of the day for your country, the birds around you this month, and the best light for watching, worked out on the device
- 53 birds with their myths and history, in Greek and English
- 64 good places with their best months and the birds to look for, and advice for each habitat and for the weather
- A journal with a life list and a table export; an outing with a Live Activity on the Lock Screen
- Widgets for the Home Screen, the Lock Screen and the Apple Watch
- 36 European languages. The device's language is used when the app has it, otherwise English, or Greek if chosen in Settings

Needs iOS 18, iPadOS 18 or watchOS 11. Liquid Glass appears from version 26; older systems get a material look. No third-party code.

## Layout

| Folder | What it holds |
| --- | --- |
| `MeltemiCore` | Swift package: languages, species database, countries, sunlight, forecast, storage, privacy audit |
| `Shared`, `SharedApp` | Texts and the Liquid Glass theme; data model and watch sync |
| `App`, `Widgets` | iPhone and iPad app, its widgets and the Live Activity |
| `Watch`, `WatchWidgets`, `WidgetsShared` | Apple Watch app, complications, and widgets that both platforms use |
| `Data` | The databases and media that the tools build |
| `Tests`, `UITests` | Checks of the finished app bundle, and UI tests |
| `tools` | Stories, places and translations, and the scripts that gather the open data |

## Build and test

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen). Builds write into `build/`, simulators included. Outside the author's disk, put `ALLOW_ANY_DISK=1` in front.

```
bash scripts/build.sh            # iPhone, iPad and Apple Watch, with all widgets
bash scripts/core-tests.sh       # logic tests on the Mac
bash scripts/simulators.sh       # creates "Birds iPhone", "Birds iPad" and "Birds Watch" in build/
bash scripts/test.sh             # unit and UI tests on the iPhone and the iPad, one after the other
bash scripts/watch-test.sh       # opens every Apple Watch page
bash scripts/audit.sh            # privacy, licence and translation checks; fails on any tracking kit
bash scripts/archive-check.sh    # unsigned Release archive and checks
```

To change a text, edit it in the code and in `tools/strings`, then run `python3 tools/strings.py`.

## The data

`tools/data` gathers everything again: `1_lists.py`, `2_gbif.py`, `3_media.py credits photos texts sounds videos`, then `4_build.py`. It needs Python with openpyxl and Pillow, and ffmpeg. Put the two IOC spreadsheets and the Natural Earth countries into `build/data` first. The sources and their licences are in [NOTICE](NOTICE). The author and licence of every photo, sound and video are shown on the bird's page.

## TestFlight

Create the app in App Store Connect with the bundle ID `uk.co.meltemiapps.meltemibirds`, then run:

```
TEAM_ID=ABCDE12345 bash scripts/ship-testflight.sh
```

Add `BUMP=1` for each later upload. The script never submits to App Review.

## Good to know

- The country lists count open records at GBIF since 2000. A missing bird can still live there.
- The habitat is the typical one of each bird family, unless the bird has its own story.
- Not every bird has a photo under a free licence, and not every name exists in every language. English is used then.
- The translations have not been reviewed by native speakers yet. Corrections are welcome.

## Licence

Copyright © 2026 Meltemi Apps Ltd. GNU General Public License, version 3 or later, with an additional permission for app stores ([COPYING.APPSTORE.md](COPYING.APPSTORE.md)). Data and media keep their own licences ([NOTICE](NOTICE)).
