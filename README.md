# Moved Yet

Paste a `pubspec.yaml` and see which packages are ready for `material_ui` and
`cupertino_ui`. Runs entirely in the browser; the only service it calls is
pub.dev (plus Google's servers for the Flutter web engine and font).

    flutter run -d chrome
    flutter test
    flutter build web

The name is set in `lib/src/theme.dart`, `web/index.html` and
`web/manifest.json`. The share card shows whatever address the site runs on.

## Deploying

Run `flutter build web`, then publish the `build/web` folder. It's a plain
static site, so it needs no server, settings or environment variables.

- Netlify: drag `build/web` onto the Deploys page.
- Vercel: run `vercel deploy --prod` inside `build/web`.

## How a package is judged

The latest stable release is downloaded and every Dart file under `lib/` is read.

| Status | Meaning |
|---|---|
| Not ready | At least one file imports `package:flutter/material.dart` or `cupertino.dart` |
| Ready, moved | Imports `material_ui` or `cupertino_ui`, and neither old library |
| Ready, not affected | Imports no design library |
| Unknown | Git, local or private package, or the download failed |

Limits: only packages listed under `dependencies:` are checked, not the packages
they use. An old import doesn't always break an app.
