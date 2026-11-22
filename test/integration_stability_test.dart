import 'dart:async';
import 'dart:io';

import 'package:amparo/core/database/app_database.dart';
import 'package:amparo/features/scan/data/repositories/local_scan_repository.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/domain/repositories/scan_repository.dart';
import 'package:amparo/features/scan/domain/usecases/analyze_qr_code_use_case.dart';
import 'package:amparo/features/scan/presentation/cubit/scan_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _PendingRepository implements ScanRepository {
  final pending = Completer<ScanResult>();
  int calls = 0;
  @override
  Future<ScanResult> analyzeQrCode(String rawValue) {
    calls++;
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Factory implements DatabaseFactory {
  final pending = Completer<Database>();
  int opens = 0;
  @override
  Future<Database> openDatabase(String path, {OpenDatabaseOptions? options}) {
    opens++;
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Database implements Database {
  int closes = 0;
  @override
  Future<void> close() async {
    closes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const heuristic = PhishingHeuristicService();
  for (final failure in [false, true]) {
    test(
      'descarte durante análise, falha=$failure, não emite depois de close',
      () async {
        final repository = _PendingRepository();
        final cubit = ScanCubit(AnalyzeQrCodeUseCase(repository));
        final operation = cubit.analyze('https://example.com');
        await cubit.close();
        if (failure) {
          repository.pending.completeError(StateError('failed'));
        } else {
          repository.pending.complete(heuristic.analyze('https://example.com'));
        }
        await operation;
        cubit.reset();
        await cubit.analyze('https://example.org');
        expect(repository.calls, 1);
        expect(cubit.isClosed, isTrue);
      },
    );
  }

  test(
    'reset não libera outra análise enquanto a primeira está pendente',
    () async {
      final repository = _PendingRepository();
      final cubit = ScanCubit(AnalyzeQrCodeUseCase(repository));
      addTearDown(cubit.close);
      final first = cubit.analyze('https://example.com');
      cubit.reset();
      await cubit.analyze('https://example.org');
      expect(repository.calls, 1);
      repository.pending.complete(heuristic.analyze('https://example.com'));
      await first;
      expect(cubit.state.status, ScanStatus.success);
      cubit.reset();
      expect(cubit.state.status, ScanStatus.idle);
    },
  );

  test('análise devolve resultado completo sem depender do banco', () async {
    const repository = LocalScanRepository(heuristic);
    final cubit = ScanCubit(AnalyzeQrCodeUseCase(repository));
    addTearDown(cubit.close);
    const url = 'https://example.com/?token=private-sentinel';
    await cubit.analyze(url);
    expect(cubit.state.status, ScanStatus.success);
    expect(cubit.state.result!.id, isNull);
    expect(cubit.state.result!.rawValue, url);
    expect(
      cubit.state.result!.evidence!.toJson(),
      heuristic.analyze(url).evidence!.toJson(),
    );
    expect(cubit.state.errorMessage, isNull);
  });

  test(
    'abertura concorrente do banco é única e close aguarda abertura',
    () async {
      final factory = _Factory();
      final db = _Database();
      final app = AppDatabase(databaseFactory: factory, databasePath: 'unused');
      final first = app.database;
      final second = app.database;
      final closing = app.close();
      expect(factory.opens, 1);
      expect(db.closes, 0);
      factory.pending.complete(db);
      expect(await first, same(await second));
      await closing;
      expect(db.closes, 1);
    },
  );

  test('abertura que falha não fica memorizada para sempre', () async {
    final factory = _Factory();
    final app = AppDatabase(databaseFactory: factory, databasePath: 'unused');
    final first = app.database;
    factory.pending.completeError(StateError('opening failed'));
    await expectLater(first, throwsStateError);
    await expectLater(app.database, throwsStateError);
    expect(factory.opens, 2);
    await app.close();
  });

  test('SQLite real: leituras não criam tabela nem linhas no banco', () async {
    sqfliteFfiInit();
    final temp = await Directory.systemTemp.createTemp('amparo_v4_');
    final app = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: '${temp.path}/test.db',
    );
    addTearDown(() async {
      await app.close();
      await temp.delete(recursive: true);
    });
    final db = await app.database;
    final cubit = ScanCubit(
      AnalyzeQrCodeUseCase(const LocalScanRepository(heuristic)),
    );
    addTearDown(cubit.close);
    await cubit.analyze('https://example.org/?token=private-sentinel');
    expect(cubit.state.status, ScanStatus.success);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(tables.map((t) => t['name']), ['settings']);
    expect(await db.getVersion(), AppDatabase.schemaVersion);
  });
}
