/// No-op for platforms whose plugins the engine registers itself.
///
/// The web has no `dart:io` and no Windows-only plugin packages, and Android
/// and iOS register through the native plugin registrant, so neither needs
/// anything named here.
void registerPlatformPlugins() {}