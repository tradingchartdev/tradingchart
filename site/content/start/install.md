---
title: "Install a chart package in a Flutter app"
menu: "Install"
description: "How to add tradingchart to a new or existing Flutter project, which version of Flutter you need, and what to do when something goes wrong."
---
## What you need

- **Flutter 3.29 or newer.** Look with `flutter --version`, and update with `flutter upgrade`.
- An app. If you have none, make one:

```bash
flutter create my_chart_app
cd my_chart_app
```

New to Flutter? First follow the [official installation guide](https://docs.flutter.dev/get-started), then come back.

## Add the package

In the folder of your app:

```bash
flutter pub add tradingchart_ui
```

That adds one line to `pubspec.yaml` and downloads everything. `tradingchart_ui` contains all the others, so this one line is enough.

## Use it

One import gives you the chart, the indicators, the drawing tools and the screen:

{{code trading_screen#import}}

## If you want less

`tradingchart_ui` is the biggest of [four packages](/packages/overview). For a chart without a toolbar and menus, this is enough:

```bash
flutter pub add tradingchart_widget
```

Flutter leaves out code that your app does not use, so a bigger package does not simply mean a bigger app.

## About the first line of the samples

The samples start with `import 'package:material_ui/material_ui.dart';`, because that is what `flutter create` writes today. If your app is older, it says `import 'package:flutter/material.dart';` instead. Keep that one: the samples work the same with it.

## Nothing to set up

There are no permissions to ask for, no native code, no fonts and no pictures to add. If your prices come from the internet, your app needs what every app needs for that: on macOS, the network permission, and on Android, the internet permission.

## Problems

| You see | Do this |
|---|---|
| `version solving failed` | Your Flutter is too old, or another package holds something back. Run `flutter upgrade`, then `flutter pub outdated` |
| `Target of URI doesn't exist` | Run `flutter pub get`, then restart the analyzer of your editor |
| An empty dark area | The chart has no bars yet. See [common mistakes](/help/common-mistakes) |

## Next

{{cards /start/first-chart /start/which-package}}
