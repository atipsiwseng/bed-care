import 'package:bed_care/content/bed_code.dart';
import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BedScanScreen extends StatefulWidget {
  const BedScanScreen({super.key});

  @override
  State<BedScanScreen> createState() => _BedScanScreenState();
}

class _BedScanScreenState extends State<BedScanScreen> {
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  var _done = false;
  String? _error;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture capture) {
    if (_done) return;
    var sawCode = false;
    for (final code in capture.barcodes) {
      final raw = code.rawValue ?? '';
      if (raw.trim().isEmpty) continue;
      sawCode = true;
      final value = parseBedCode(raw);
      if (value == null) continue;
      _done = true;
      Navigator.of(context).pop(value);
      return;
    }
    if (!sawCode) return;
    setState(() => _error = 'QR นี้ไม่ใช่รหัสเตียง');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('สแกนรหัสเตียง'),
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scanner,
            onDetect: _found,
            errorBuilder: (context, error) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'เปิดกล้องไม่ได้ อนุญาตการใช้กล้องแล้วลองอีกครั้ง',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              );
            },
          ),
          const Align(
            alignment: Alignment(0, -0.72),
            child: Text(
              'ส่อง QR ที่ติดอยู่บนบอร์ด',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
          if (_error != null)
            Align(
              alignment: const Alignment(0, 0.75),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.emergency, fontSize: 16),
              ),
            ),
        ],
      ),
    );
  }
}
