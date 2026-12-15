import 'dart:async';
import 'dart:io';

/// Runs all `test/*_test.dart` files packed into balanced isolate shards.
///
/// Running 25+ Flutter test files individually spawns one `flutter_tester`
/// engine process per file (~3-5s cold-start overhead each). Packing them into
/// `N` balanced shard entrypoints eliminates redundant engine startups while
/// keeping all `N` CPU cores busy on widget tests in parallel.
///
/// Usage (from `frontend-client/`):
///   dart tool/fast_test.dart
///   dart tool/fast_test.dart --shards=4 --reporter=compact
///   dart tool/fast_test.dart --dry-run
Future<void> main(List<String> args) async {
  var requestedShards = Platform.numberOfProcessors.clamp(2, 4);
  var reporter = 'compact';
  var dryRun = false;
  final extraArgs = <String>[];

  for (final arg in args) {
    if (arg == '--dry-run') {
      dryRun = true;
    } else if (arg.startsWith('--shards=')) {
      final parsed = int.tryParse(arg.substring('--shards='.length));
      if (parsed == null || parsed < 1) {
        stderr.writeln('Invalid --shards value: $arg (expected integer >= 1)');
        exitCode = 2;
        return;
      }
      requestedShards = parsed;
    } else if (arg.startsWith('--reporter=')) {
      final value = arg.substring('--reporter='.length).trim();
      if (value.isEmpty) {
        stderr.writeln('Invalid --reporter value: $arg');
        exitCode = 2;
        return;
      }
      reporter = value;
    } else {
      extraArgs.add(arg);
    }
  }

  final testDir = Directory('test');
  if (!testDir.existsSync()) {
    stderr.writeln(
      'Run tool/fast_test.dart from frontend-client/ (test/ directory not found).',
    );
    exitCode = 2;
    return;
  }

  final entries =
      testDir.listSync(followLinks: false).whereType<File>().where((file) {
    final name = _basename(file.path);
    return name.endsWith('_test.dart') && !name.startsWith('.fast_shard_');
  }).toList()
        ..sort((a, b) => _basename(a.path).compareTo(_basename(b.path)));

  if (entries.isEmpty) {
    stderr.writeln('No *_test.dart files found in test/.');
    exitCode = 1;
    return;
  }

  final shardCount = requestedShards.clamp(1, entries.length);
  final weighted = entries.map((file) {
    final name = _basename(file.path);
    final content = file.readAsStringSync();
    final isWidgetSuite = content.contains('testWidgets(');
    final bytes = file.lengthSync();
    // Widget suites dominate runtime; weight them ~6x higher than pure unit
    // tests so every shard stays evenly loaded from start to finish.
    final weight = isWidgetSuite ? (bytes * 6) + 40000 : bytes + 1000;
    return _TestEntry(name: name, weight: weight);
  }).toList()
    ..sort((a, b) {
      final byWeight = b.weight.compareTo(a.weight);
      return byWeight != 0 ? byWeight : a.name.compareTo(b.name);
    });

  final buckets = List<List<_TestEntry>>.generate(shardCount, (_) => []);
  final bucketWeights = List<int>.filled(shardCount, 0);

  for (final entry in weighted) {
    var lightest = 0;
    for (var i = 1; i < shardCount; i++) {
      if (bucketWeights[i] < bucketWeights[lightest]) {
        lightest = i;
      }
    }
    buckets[lightest].add(entry);
    bucketWeights[lightest] += entry.weight;
  }

  for (var i = 0; i < buckets.length; i++) {
    buckets[i].sort((a, b) => a.name.compareTo(b.name));
  }

  if (dryRun) {
    for (var i = 0; i < buckets.length; i++) {
      final names = buckets[i].map((e) => e.name).join(', ');
      stdout.writeln(
        'Shard $i (${buckets[i].length} files, weight=${bucketWeights[i]}): $names',
      );
    }
    return;
  }

  final shardFiles = <File>[];
  StreamSubscription<ProcessSignal>? sigIntSub;

  void cleanup() {
    for (final file in shardFiles) {
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {
          // Best-effort cleanup of temporary shard entrypoints.
        }
      }
    }
  }

  try {
    sigIntSub = ProcessSignal.sigint.watch().listen((_) {
      cleanup();
      exit(130);
    });
  } catch (_) {
    // Signal watching is optional on platforms that restrict SIGINT hooks.
  }

  try {
    final relativePaths = <String>[];
    for (var i = 0; i < buckets.length; i++) {
      if (buckets[i].isEmpty) continue;
      final shardPath = 'test/.fast_shard_$i.dart';
      final shardFile = File(shardPath);
      final buffer = StringBuffer()
        ..writeln('// Auto-generated temporary shard by tool/fast_test.dart.')
        ..writeln("import 'package:flutter_test/flutter_test.dart';");
      for (var j = 0; j < buckets[i].length; j++) {
        buffer.writeln("import '${buckets[i][j].name}' as t$j;");
      }
      buffer
        ..writeln()
        ..writeln('void main() {');
      for (var j = 0; j < buckets[i].length; j++) {
        buffer.writeln("  group('${buckets[i][j].name}', t$j.main);");
      }
      buffer.writeln('}');
      shardFile.writeAsStringSync(buffer.toString());
      shardFiles.add(shardFile);
      relativePaths.add(shardPath);
    }

    final flutterArgs = <String>[
      'test',
      '--no-pub',
      '--concurrency=${relativePaths.length}',
      '--reporter=$reporter',
      ...extraArgs,
      ...relativePaths,
    ];

    final process = await Process.start(
      'flutter',
      flutterArgs,
      runInShell: Platform.isWindows,
      mode: ProcessStartMode.inheritStdio,
    );
    exitCode = await process.exitCode;
  } finally {
    await sigIntSub?.cancel();
    cleanup();
  }
}

class _TestEntry {
  const _TestEntry({required this.name, required this.weight});

  final String name;
  final int weight;
}

String _basename(String path) {
  final normalized = path.replaceAll('\\', '/');
  final slash = normalized.lastIndexOf('/');
  return slash == -1 ? normalized : normalized.substring(slash + 1);
}
