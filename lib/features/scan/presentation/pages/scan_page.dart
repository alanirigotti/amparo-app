import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/services/risk_feedback_service.dart';
import '../../../../shared/widgets/page_container.dart';
import '../widgets/manual_link_input.dart';
import '../cubit/scan_cubit.dart';
import 'scan_result_page.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({
    this.feedbackService = const RiskFeedbackService(),
    this.cameraController,
    this.previewBuilder,
    super.key,
  });

  final RiskFeedbackService feedbackService;
  // Ownership transfers to this page, including async disposal.
  final MobileScannerController? cameraController;
  final Widget Function(
    BuildContext,
    MobileScannerController,
    void Function(BarcodeCapture),
  )?
  previewBuilder;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  late final MobileScannerController _cameraController;
  bool _handlingCode = false;
  bool _manualOpen = false;
  bool _showingResult = false;
  bool _foreground = true;
  String? _cameraIssue;
  ScanState? _pendingResult;
  Future<void> _cameraWork = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _cameraController =
        widget.cameraController ??
        MobileScannerController(
          autoStart: false,
          detectionSpeed: DetectionSpeed.noDuplicates,
          formats: const [BarcodeFormat.qrCode],
        );
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_syncCamera());
    });
  }

  bool get _cameraWanted =>
      mounted &&
      _foreground &&
      !_manualOpen &&
      !_handlingCode &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _syncCamera() {
    _cameraWork = _cameraWork.then((_) async {
      if (!mounted) return;
      final start = _cameraWanted;
      try {
        if (start) {
          await _cameraController.start();
        } else {
          await _cameraController.stop();
        }
        if (mounted && _cameraIssue != null) {
          setState(() => _cameraIssue = null);
        }
      } catch (_) {
        if (mounted) {
          setState(
            () => _cameraIssue = start
                ? 'A câmera não abriu. Tente de novo ou digite o link.'
                : 'Não foi possível pausar a câmera. A leitura de códigos está suspensa enquanto você usa outra tela.',
          );
        }
      }
    });
    return _cameraWork;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    final pending = _pendingResult;
    if (_foreground && pending != null && !_showingResult) {
      _pendingResult = null;
      unawaited(_showResult(pending));
    }
    unawaited(_syncCamera());
  }

  Future<void> _disposeCamera() async {
    await _cameraWork;
    try {
      await _cameraController.dispose();
    } catch (_) {
      /* No platform details in logs. */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_disposeCamera());
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!mounted ||
        !_foreground ||
        _manualOpen ||
        _handlingCode ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    String? value;
    for (final barcode in capture.barcodes) {
      if (barcode.rawValue?.trim().isNotEmpty ?? false) {
        value = barcode.rawValue;
        break;
      }
    }
    if (value == null) return;
    _handlingCode = true;
    unawaited(_syncCamera());
    unawaited(context.read<ScanCubit>().analyze(value));
  }

  Future<void> _showManualInput() async {
    if (_manualOpen || _handlingCode || !_foreground) return;
    setState(() => _manualOpen = true);
    try {
      await _syncCamera();
      if (!mounted) return;
      final value = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const ManualLinkInput(),
      );
      if (!mounted) return;
      if (value != null) {
        _handlingCode = true;
        unawaited(context.read<ScanCubit>().analyze(value));
      }
    } finally {
      if (mounted) {
        setState(() => _manualOpen = false);
        unawaited(_syncCamera());
      }
    }
  }

  Future<void> _notify(ScanState state) async {
    try {
      await widget.feedbackService.notify(state.result!);
    } catch (_) {
      // Optional sensory feedback must never prevent presentation.
    }
  }

  Future<void> _showResult(ScanState state) async {
    if (!mounted || _showingResult) return;
    if (!_foreground) {
      _pendingResult = state;
      return;
    }
    _showingResult = true;
    _handlingCode = true;
    unawaited(_notify(state));
    try {
      await _syncCamera();
      if (!mounted) return;
      if (!_foreground) {
        _pendingResult = state;
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ScanResultPage(result: state.result!),
        ),
      );
    } finally {
      _showingResult = false;
      if (mounted && _pendingResult == null) {
        context.read<ScanCubit>().reset();
        setState(() => _handlingCode = false);
        unawaited(_syncCamera());
      }
    }
  }

  Future<void> _cameraAction(Future<void> Function() action) async {
    if (!_cameraWanted) return;
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível ajustar a câmera. Você pode digitar o link.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ScanCubit, ScanState>(
      listener: (context, state) {
        if (state.status == ScanStatus.success) {
          unawaited(_showResult(state));
        } else if (state.status == ScanStatus.failure) {
          _handlingCode = false;
          unawaited(_syncCamera());
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
          context.read<ScanCubit>().reset();
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ler QR Code'),
            actions: [
              IconButton(
                tooltip: 'Ligar ou desligar lanterna',
                onPressed: () => _cameraAction(_cameraController.toggleTorch),
                icon: const Icon(Icons.flashlight_on_outlined),
              ),
              IconButton(
                tooltip: 'Trocar câmera',
                onPressed: () =>
                    _cameraAction(() => _cameraController.switchCamera()),
                icon: const Icon(Icons.cameraswitch_outlined),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: PageContainer(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Aponte a câmera para o QR Code.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: Semantics(
                            label:
                                'Visualização da câmera para leitura do QR Code',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (widget.previewBuilder != null)
                                    widget.previewBuilder!(
                                      context,
                                      _cameraController,
                                      _onDetect,
                                    )
                                  else
                                    MobileScanner(
                                      controller: _cameraController,
                                      onDetect: _onDetect,
                                      placeholderBuilder: (_) =>
                                          const ColoredBox(
                                            color: Colors.black,
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                      errorBuilder: (context, error) => ColoredBox(
                                        color: const Color(0xFF202525),
                                        child: Padding(
                                          padding: const EdgeInsets.all(24),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const Icon(
                                                Icons.no_photography_outlined,
                                                color: Colors.white,
                                                size: 54,
                                              ),
                                              const SizedBox(height: 14),
                                              Text(
                                                'O AMPARO não conseguiu usar a câmera. Libere a câmera nas configurações do celular ou digite o link.',
                                                textAlign: TextAlign.center,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyLarge
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  IgnorePointer(
                                    child: Center(
                                      child: Container(
                                        width: 236,
                                        height: 236,
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 4,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            28,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (state.status == ScanStatus.analyzing)
                                    const ColoredBox(
                                      color: Color(0x99000000),
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            CircularProgressIndicator(
                                              color: Colors.white,
                                            ),
                                            SizedBox(height: 16),
                                            Text(
                                              'Conferindo…',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_cameraIssue != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Text(_cameraIssue!, semanticsLabel: _cameraIssue),
                        TextButton(
                          onPressed: () => _syncCamera(),
                          child: const Text('Tentar câmera novamente'),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: OutlinedButton.icon(
                    onPressed:
                        _manualOpen ||
                            _handlingCode ||
                            state.status == ScanStatus.analyzing
                        ? null
                        : _showManualInput,
                    icon: const Icon(Icons.keyboard_outlined),
                    label: const Text('Digitar um link'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
