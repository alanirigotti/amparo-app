import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/scan_result.dart';
import '../../domain/usecases/analyze_qr_code_use_case.dart';

enum ScanStatus { idle, analyzing, success, failure }

class ScanState {
  const ScanState({
    this.status = ScanStatus.idle,
    this.result,
    this.errorMessage,
  });

  final ScanStatus status;
  final ScanResult? result;
  final String? errorMessage;
}

class ScanCubit extends Cubit<ScanState> {
  ScanCubit(this._analyzeQrCode) : super(const ScanState());

  final AnalyzeQrCodeUseCase _analyzeQrCode;
  bool _inFlight = false;

  Future<void> analyze(String rawValue) async {
    if (isClosed || _inFlight) return;
    _inFlight = true;
    emit(const ScanState(status: ScanStatus.analyzing));
    try {
      final result = await _analyzeQrCode(rawValue);
      if (isClosed) return;
      emit(ScanState(status: ScanStatus.success, result: result));
    } catch (_) {
      if (isClosed) return;
      emit(
        const ScanState(
          status: ScanStatus.failure,
          errorMessage: 'Não foi possível ler este QR Code. Tente de novo.',
        ),
      );
    } finally {
      _inFlight = false;
    }
  }

  void reset() {
    if (!isClosed && !_inFlight) emit(const ScanState());
  }
}
