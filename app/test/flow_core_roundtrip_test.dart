@TestOn('vm')
library;

import 'dart:io';

import 'package:flow/rust/frb_generated.dart';
import 'package:flow/rust/rust_api.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated_io.dart';
import 'package:flutter_test/flutter_test.dart';

/// M1 toolchain proof: a full FFI roundtrip on the host.
///
/// The test skips when the debug dylib is not built yet; run
/// `tools/build_rust.ps1 -Host` (or `cargo build` in `rust/`) to enable it.
void main() {
  test('hello world roundtrip through FFI', () async {
    final dll = File('../rust/target/debug/flow_core.dll');
    if (!dll.existsSync()) {
      markTestSkipped('rust debug dylib not built; run cargo build in rust/');
      return;
    }
    await FlowCore.init(externalLibrary: ExternalLibrary.open(dll.path));
    expect(await helloWorld(), 'Hello from Rust core');
  });
}