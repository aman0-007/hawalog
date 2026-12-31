# Wheezel for Android

The Wheezel website as a Flutter app: same name, logo, screens and data. The app has no server and no API
key. It reads the JSON files that the website publishes, and keeps the last copy for when you are offline.

| File in `lib` | What it does |
| --- | --- |
| `data.dart` | Downloads the files, saves a copy, tells pages when data arrives |
| `aqi.dart` | CPCB's six levels, and times in IST |
| `look.dart` | Colours for light and dark |
| `weasel.dart` | Draws every weasel and the logo |
| `chart.dart`, `india_map.dart` | The charts and the map |
| `shell.dart` | Tabs, back button, light and dark |
| `*_page.dart` | One file for each screen |
| `parts.dart`, `search.dart` | Pieces that pages share |

## Build it

GitHub builds it on every change to this folder (the **Android app** workflow). On your own computer, with
[Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer:

```
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm,android-arm64
```

The APK is signed with a debug key. That is fine for installing it by hand. The Play Store needs your own key.
