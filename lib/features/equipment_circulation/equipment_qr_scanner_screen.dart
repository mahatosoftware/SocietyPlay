import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/equipment_circulation_engine.dart';
import 'package:societyplay/features/equipment_circulation/circulation_ui_helpers.dart';

class EquipmentQrScannerScreen extends ConsumerStatefulWidget {
  const EquipmentQrScannerScreen({super.key});

  @override
  ConsumerState<EquipmentQrScannerScreen> createState() =>
      _EquipmentQrScannerScreenState();
}

class _EquipmentQrScannerScreenState
    extends ConsumerState<EquipmentQrScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handled = false;
  bool _torchOn = false;
  String? _lastErrorRaw;
  DateTime? _lastErrorAt;
  final _manualCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_handled && !_controller.value.isRunning) {
          _controller.start();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        if (_controller.value.isRunning) {
          _controller.stop();
        }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _manualCtrl.dispose();
    super.dispose();
  }

  void _showThrottledError(String raw, String message) {
    final now = DateTime.now();
    if (_lastErrorRaw == raw &&
        _lastErrorAt != null &&
        now.difference(_lastErrorAt!).inSeconds < 3) {
      return;
    }
    _lastErrorRaw = raw;
    _lastErrorAt = now;
    showCirculationMessage(context, message, isError: true);
  }

  Future<void> _resolveCode(String raw) async {
    if (_handled) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final itemsAsync = ref.read(trackedEquipmentItemsProvider);
    final items = itemsAsync.valueOrNull ?? const [];
    final communityId = ref.read(activeCommunityIdProvider);
    final parsed = EquipmentCirculationEngine.parseQrPayload(trimmed);

    if (parsed.societyId != null &&
        communityId != null &&
        parsed.societyId != communityId) {
      _showThrottledError(
        trimmed,
        'This QR code belongs to a different society.',
      );
      return;
    }

    String? matchedItemId;
    final match = items.where((item) {
      if (parsed.itemId != null && item.id == parsed.itemId) return true;
      if (item.qrCodeValue.toLowerCase() == trimmed.toLowerCase()) {
        return true;
      }
      if (parsed.itemNumber != null &&
          item.itemNumber.toLowerCase() == parsed.itemNumber!.toLowerCase()) {
        return true;
      }
      if (item.itemNumber.toLowerCase() == trimmed.toLowerCase()) {
        return true;
      }
      return false;
    }).toList();

    if (match.isNotEmpty) {
      matchedItemId = match.first.id;
    } else if (parsed.itemId != null &&
        (parsed.societyId == null || parsed.societyId == communityId)) {
      matchedItemId = parsed.itemId;
    }

    if (matchedItemId == null) {
      if (itemsAsync.isLoading && !itemsAsync.hasValue) {
        _showThrottledError(
          trimmed,
          'Loading equipment inventory, please try again in a moment.',
        );
        return;
      }
      _showThrottledError(trimmed, 'No equipment item matched "$trimmed".');
      return;
    }

    setState(() => _handled = true);
    await _controller.stop();
    if (!mounted) return;
    // Detail screen enforces all role-based permissions before any action.
    context.pushReplacement('/circulation/item/$matchedItemId');
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _resolveCode(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep tracked items stream active while scanning.
    final itemsAsync = ref.watch(trackedEquipmentItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Equipment QR'),
        actions: [
          IconButton(
            tooltip: _torchOn ? 'Turn Off Flash' : 'Turn On Flash',
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            ),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) {
                setState(() => _torchOn = !_torchOn);
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam_off_outlined,
                              size: 48,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              error.errorCode ==
                                      MobileScannerErrorCode.permissionDenied
                                  ? 'Camera permission is required to scan equipment QR codes. You can enable it in app settings or use manual lookup below.'
                                  : 'Unable to start camera (${error.errorCode.name}). Use manual lookup below.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: () => _controller.start(),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry Camera'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (itemsAsync.isLoading && !itemsAsync.hasValue)
                  const Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Or enter Item Number / QR Code manually:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (v) {
                          if (v.trim().isNotEmpty) _resolveCode(v);
                        },
                        decoration: const InputDecoration(
                          hintText: 'e.g. Can #01',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(88, 50),
                      ),
                      onPressed: () {
                        if (_manualCtrl.text.trim().isNotEmpty) {
                          _resolveCode(_manualCtrl.text);
                        }
                      },
                      child: const Text('Lookup'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
