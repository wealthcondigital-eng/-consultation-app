# third_party

## flutter_callkit_incoming (3.1.6, patched)

Copied from pub.dev `flutter_callkit_incoming` 3.1.6 (`android`, `ios`, `lib`,
`pubspec.yaml`, `LICENSE`, `CHANGELOG.md`; example, images and docs left out).

One change, in
`android/src/main/kotlin/com/hiennv/flutter_callkit_incoming/CallkitIncomingActivity.kt`:
`transparentStatusAndNavigation()` now only calls
`WindowCompat.setDecorFitsSystemWindows(window, false)`. Upstream set
`window.statusBarColor` / `window.navigationBarColor`, which Android 15
deprecates and Google Play Console reports as "Your app uses deprecated APIs or
parameters for edge-to-edge". The theme's `windowTranslucentStatus` /
`windowTranslucentNavigation` still keep the bars see-through on Android 14 and
older; Android 15+ draws edge to edge with transparent bars by itself.

To upgrade: copy the new version over this folder, reapply the change (search
for `PATCHED for consultation_app`), or drop the path override in
`pubspec.yaml` once upstream stops calling those APIs.
