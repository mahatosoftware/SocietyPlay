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
    extends ConsumerState<EquipmentQrScannerScreen> {
  bool _handled = false;
  final _manualCtrl = TextEditingController();

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  void _resolveCode(String raw) {
    if (_handled) return;
    final items =
        ref.read(trackedEquipmentItemsProvider).valueOrNull ?? const [];
    final communityId = ref.read(activeCommunityIdProvider);
    final parsed = EquipmentCirculationEngine.parseQrPayload(raw);

    if (parsed.societyId != null &&
        communityId != null &&
        parsed.societyId != communityId) {
      showCirculationMessage(
        context,
        'This QR code belongs to a different society.',
        isError: true,
      );
      return;
    }

    final match = items.where((item) {
      if (parsed.itemId != null && item.id == parsed.itemId) return true;
      if (item.qrCodeValue.toLowerCase() == raw.trim().toLowerCase()) {
        return true;
      }
      if (parsed.itemNumber != null &&
          item.itemNumber.toLowerCase() == parsed.itemNumber!.toLowerCase()) {
        return true;
      }
      return false;
    }).toList();

    if (match.isEmpty) {
      showCirculationMessage(
        context,
        'No equipment item matched "$raw".',
        isError: true,
      );
      return;
    }

    setState(() => _handled = true);
    // Detail screen enforces all role-based permissions before any action.
    context.pushReplacement('/circulation/item/${match.first.id}');
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.trim().isEmpty) return;
    _resolveCode(raw);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Equipment QR')),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: MobileScanner(onDetect: _onDetect),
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
                        decoration: const InputDecoration(
                          hintText: 'e.g. Can #01',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        if (_manualCtrl.text.trim().isNotEmpty) {
                          _resolveCode(_manualCtrl.text.trim());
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
