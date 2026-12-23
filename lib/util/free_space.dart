import 'dart:ffi';
import 'dart:io';

/// Bytes left on the disk that holds [path]; null when the system doesn't say (iOS).
Future<int?> freeSpace(String path) async {
  try {
    if (Platform.isWindows) {
      return _windowsFreeSpace(path);
    }
    if (Platform.isIOS) {
      return null;
    }
    // On Android too. The second line, from the end, since a long device name is cut there: "... free  12%  /data".
    final result = await Process.run('df', ['-Pk', path]);
    final fields = '${result.stdout}'.trim().split('\n').last.split(RegExp(r'\s+'));
    final kilobytes = fields.length < 6 ? null : int.tryParse(fields[3]);
    return kilobytes == null ? null : kilobytes * 1024;
  } catch (_) {
    return null;
  }
}

int? _windowsFreeSpace(String path) {
  final kernel = DynamicLibrary.open('kernel32.dll');
  final allocate = kernel.lookupFunction<Pointer<Void> Function(Uint32, IntPtr), Pointer<Void> Function(int, int)>(
    'LocalAlloc',
  );
  final free = kernel.lookupFunction<Pointer<Void> Function(Pointer<Void>), Pointer<Void> Function(Pointer<Void>)>(
    'LocalFree',
  );
  final ask = kernel
      .lookupFunction<
        Int32 Function(Pointer<Uint16>, Pointer<Uint64>, Pointer<Void>, Pointer<Void>),
        int Function(Pointer<Uint16>, Pointer<Uint64>, Pointer<Void>, Pointer<Void>)
      >('GetDiskFreeSpaceExW');
  // Zeroed: the text ends with a 0.
  const zeroed = 0x40;
  final units = path.codeUnits;
  final name = allocate(zeroed, (units.length + 1) * 2);
  final available = allocate(zeroed, 8);
  try {
    name.cast<Uint16>().asTypedList(units.length).setAll(0, units);
    return ask(name.cast(), available.cast(), nullptr, nullptr) == 0 ? null : available.cast<Uint64>().value;
  } finally {
    free(name);
    free(available);
  }
}
