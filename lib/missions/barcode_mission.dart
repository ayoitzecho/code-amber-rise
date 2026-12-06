import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';

class BarcodeMission extends StatefulWidget {
  final int difficulty; // 1-5
  final VoidCallback onComplete;
  final String? registeredBarcode; // Pass from alarm settings
  
  const BarcodeMission({
    Key? key,
    required this.difficulty,
    required this.onComplete,
    this.registeredBarcode,
  }) : super(key: key);

  @override
  State<BarcodeMission> createState() => _BarcodeMissionState();
}

class _BarcodeMissionState extends State<BarcodeMission> {
  MobileScannerController? _controller;
  String? _targetBarcode;
  String? _scannedBarcode;
  bool _isScanning = true;
  bool _showSuccess = false;
  bool _showError = false;
  bool _isRegistrationMode = false;
  int _scanCount = 0;
  late int _requiredScans;

  @override
  void initState() {
    super.initState();
    _requiredScans = widget.difficulty;
    _loadTargetBarcode();
    _initScanner();
  }
  
  void _initScanner() {
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }
  
  Future<void> _loadTargetBarcode() async {
    if (widget.registeredBarcode != null) {
      _targetBarcode = widget.registeredBarcode;
      return;
    }
    
    // Try to load from shared preferences
    final prefs = await SharedPreferences.getInstance();
    final savedBarcode = prefs.getString('registered_barcode');
    
    if (savedBarcode != null) {
      setState(() {
        _targetBarcode = savedBarcode;
      });
    } else {
      // No barcode registered, go into registration mode
      setState(() {
        _isRegistrationMode = true;
      });
    }
  }
  
  Future<void> _saveBarcode(String barcode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('registered_barcode', barcode);
  }
  
  void _onBarcodeDetected(BarcodeCapture capture) {
    if (!_isScanning) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue;
      if (code == null) continue;

      if (_isRegistrationMode) {
        setState(() {
          _scannedBarcode = code;
          _isScanning = false;
        });
        _registerBarcode(code);
        break;
      }

      if (code != _targetBarcode) {
        setState(() {
          _scannedBarcode = code;
          _isScanning = false;
          _showError = true;
        });

        Future.delayed(const Duration(milliseconds: 500), () {
          if (!mounted) return;
          setState(() {
            _showError = false;
            _scannedBarcode = null;
            _isScanning = true;
          });
        });
        break;
      }

      _scanCount++;
      if (_scanCount >= _requiredScans) {
        setState(() {
          _scannedBarcode = code;
          _isScanning = false;
          _showSuccess = true;
        });
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) widget.onComplete();
        });
      } else {
        setState(() {
          _scannedBarcode = code;
        });
        Future.delayed(const Duration(milliseconds: 600), () {
          if (!mounted) return;
          setState(() {
            _scannedBarcode = null;
            _isScanning = true;
          });
        });
      }
      break;
    }
  }
  
  void _registerBarcode(String code) async {
    await _saveBarcode(code);

    setState(() {
      _targetBarcode = code;
      _isRegistrationMode = false;
      _showSuccess = true;
    });

    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) widget.onComplete();
  }
  
  
  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Text(
                    _isRegistrationMode ? '📷 Register Barcode' : '📷 Scan Barcode',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  Text(
                    _isRegistrationMode 
                        ? 'Scan a barcode to register it for future alarms'
                        : 'Scan the registered barcode to dismiss',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            
            // Camera preview
            Expanded(
              child: Stack(
                children: [
                  // Camera
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _showSuccess
                              ? AppColors.success
                              : _showError
                                  ? AppColors.error
                                  : AppColors.primary,
                          width: 3,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: _controller != null
                            ? MobileScanner(
                                controller: _controller!,
                                onDetect: _onBarcodeDetected,
                              )
                            : const Center(
                                child: CircularProgressIndicator(),
                              ),
                      ),
                    ),
                  ),
                  
                  // Scanning overlay
                  if (_isScanning)
                    Positioned.fill(
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        child: Center(
                          child: Container(
                            width: 250,
                            height: 150,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: AppColors.primary,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          )
                              .animate(
                                onPlay: (controller) => controller.repeat(),
                              )
                              .shimmer(duration: 2000.ms),
                        ),
                      ),
                    ),
                  
                  // Success overlay
                  if (_showSuccess)
                    Positioned.fill(
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.success.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.check_circle,
                            color: AppColors.success,
                            size: 100,
                          ),
                        ),
                      )
                          .animate()
                          .fadeIn(),
                    ),
                  
                  // Error overlay
                  if (_showError)
                    Positioned.fill(
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.close,
                                color: AppColors.error,
                                size: 80,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Wrong barcode!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Scan the registered barcode',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                          .animate()
                          .shake(duration: 500.ms),
                    ),
                ],
              ),
            ),
            
            // Footer info
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  if (_scannedBarcode != null && !_showSuccess)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.qr_code,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Scanned: $_scannedBarcode',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  if (_targetBarcode != null && !_isRegistrationMode) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Difficulty ${widget.difficulty} — scans $_scanCount/$_requiredScans',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 16),
                  
                  // Torch toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: () => _controller?.toggleTorch(),
                        icon: const Icon(Icons.flashlight_on),
                        color: AppColors.primary,
                        iconSize: 32,
                      ),
                      const SizedBox(width: 24),
                      IconButton(
                        onPressed: () => _controller?.switchCamera(),
                        icon: const Icon(Icons.cameraswitch),
                        color: AppColors.primary,
                        iconSize: 32,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
