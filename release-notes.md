# Release Notes — Flux Production 3.0.1+33

## Changes

- Fix date labels showing lowercase weekday, month and date names
- Show standalone dates and timetable headings with correct capitalization
- Keep date wording and grammar unchanged apart from the capitalization fix

## Build artifacts

Built in `Flow/app/build/distributions/production-3.0.1/`:

| Artifact | Size | SHA-256 |
|---|---:|---|
| `linwood-flow-android.apk` | 91,667,650 bytes | `d3e468936b25841c40d809da01104768695683d59034f00045c1a25bb2189b10` |
| `linwood-flow-android.aab` | 85,892,398 bytes | `467d48c7fb7bafb991cdfd09dfb6b1e7be28d6da9db6d64045a9239f82ed727a` |
| `linwood-flow-windows-setup-x86_64.exe` | 15,779,679 bytes | `b52f0a01b4190fd3262e9009d55a19d410d52cf0364e27b4cfca4bd067583f71` |
| `linwood-flow-windows-x86_64.zip` | 22,247,078 bytes | `6d29ce12d753d56273f473b7eea757e72728ca8a8ff748450d28557ed1bf9386` |

## Verification

- `flutter test` passes for the Flutter app.
- `flutter analyze --fatal-infos` passes.
- Android APK reports `dev.linwood.flow` version `3.0.1`, code `33`.
- APK passes APK Signature Scheme v2 verification.
- AAB passes `jarsigner -verify`.
- APK passes `zipalign -c -P 16 4`.
- APK and AAB pass 16 KB page-size checks; 10 64-bit libraries each support 16 KB ELF/packaging alignment.
- Windows `flow.exe` reports version `3.0.1+33`.

## Signing and limitations

- Android artifacts are signed with the project release key alias `flux`; certificate `CN=Flux, OU=Release, O=Linwood Development, C=SE`, SHA-256 `76f6c4101ccca47cb9f739582bd3d47fa7a3860c5c179ad3938412c88f3649bd`.
- Windows setup and `flow.exe` are not Authenticode-signed.
- These are local production-flavor artifacts, not a GitHub release upload.