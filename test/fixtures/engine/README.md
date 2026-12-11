# Engine wire fixtures

The platform-channel contract between `lib/engine/` (Dart) and
`android/app/src/main/kotlin/.../engine/Wire.kt` (Kotlin). Both test suites
read these files: Dart checks it encodes `start_args.json` and decodes the
state files; Kotlin checks it decodes `start_args.json` and encodes the state
files. Change a fixture only together with both codecs.
