import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/links.dart';

/// Camera in, party link or code out.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  String? _found;
  bool _wrong = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_found != null) return;
    for (final barcode in capture.barcodes) {
      final code = parsePartyCode(barcode.rawValue ?? '');
      if (code == null) continue;
      HapticFeedback.mediumImpact();
      setState(() => _found = code);
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (mounted) Navigator.pop(context, barcode.rawValue);
      return;
    }
    if (capture.barcodes.isNotEmpty && !_wrong) setState(() => _wrong = true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.ink,
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          onDetect: _onDetect,
          errorBuilder: (_, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Text(
                'Camera is off for Sync Music. Turn it on in your phone settings, or type the code instead.',
                textAlign: TextAlign.center,
                style: T.body(17),
              ),
            ),
          ),
        ),
        Center(child: SyncLoop(size: 290, stroke: 16, mood: _found != null ? LoopMood.synced : LoopMood.idle)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: RoundButton(Icons.arrow_back_rounded, label: 'Back', color: C.ink, onTap: () => Navigator.pop(context)),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: _found != null ? C.lime : C.ink),
                  child: Text(
                    _found ?? (_wrong ? "That's not a party code" : 'Point at the party QR'),
                    style: T.body(17, weight: 700, color: _found != null ? C.ink : C.text),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
