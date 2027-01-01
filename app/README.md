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
| `phone.dart` | The home-screen widget's city, and the nearest city to you |
| `shell.dart` | Tabs, back button, light and dark |
| `*_page.dart` | One file for each screen |
| `parts.dart`, `search.dart` | Pieces that pages share |

## The home-screen widget

It shows one city: its AQI, level, reading time and weasel. Tap **Use my location** or **Show in widget** in the
app to choose the city. The background can be **Clear** (only the wallpaper), **Tinted** or **Solid**. Android refreshes it about once an hour,
even when the app is closed.

The weasel is 3D. It runs one round of the whole widget, behind the number, when you come back to the home screen, and when you tap the widget. A tap also
looks for a new reading, and never opens the app. Android tells a widget nothing about swipes between home-screen
pages, so it cannot react to those. The pictures are made in advance with Three.js (`tool/weasel3d`): 20 lengths
in two shapes, with 33 pictures each. The widget is written in Kotlin
(`android/app/src/main/kotlin`), because Android widgets run outside the Flutter app:

| File | What it does |
| --- | --- |
| `MainActivity.kt` | Passes requests from the app to Android |
| `AqiWidget.kt` | Wakes up, downloads the city's file, updates the widget |
| `WidgetPicture.kt` | Draws the text and the number |
| `PhoneLocation.kt` | Finds the nearest city |

Your location never leaves the phone. It is only compared with the list of cities.

## Build it

GitHub builds it on every change to this folder (the **Android app** workflow). On your own computer, with
[Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer:

```
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm,android-arm64
```

Every change to the app on `main` becomes a new [release](https://github.com/aman0-007/wheezel/releases/latest). The website's
download button then offers it, and installed apps show a notice on their home page.

The workflow signs the APK with the key in the Actions secrets `ANDROID_KEY` (a base64 PKCS12 file, alias `wheezel`) and
`ANDROID_KEY_PASSWORD`, and checks the signature before it publishes. Every release has the same signature, so an update
installs over the old app. A build on your own computer uses a debug key instead.
