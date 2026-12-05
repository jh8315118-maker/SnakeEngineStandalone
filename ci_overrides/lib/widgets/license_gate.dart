import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import '../screens/activation_screen.dart';
import '../services/license_service.dart';

class LicenseGate extends StatefulWidget {
  const LicenseGate({super.key, required this.child});
  final Widget child;

  @override
  State<LicenseGate> createState() => _LicenseGateState();
}

class _LicenseGateState extends State<LicenseGate> with WidgetsBindingObserver {
  bool _checking = true;
  bool _valid = false;
  bool _validationInFlight = false;
  Timer? _validationTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _validate();
    _startPeriodicValidation();
  }

  @override
  void dispose() {
    _validationTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _validate(showLoading: true);
      _startPeriodicValidation();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _validationTimer?.cancel();
      _validationTimer = null;
    }
  }

  void _startPeriodicValidation() {
    _validationTimer ??= Timer.periodic(const Duration(minutes: 1), (_) => _validate());
  }

  Future<void> _validate({bool showLoading = false}) async {
    if (_validationInFlight) return;
    _validationInFlight = true;
    if (showLoading && mounted) setState(() => _checking = true);
    try {
      final valid = await LicenseService.instance.validate();
      if (!mounted) return;
      setState(() {
        _valid = valid;
        _checking = false;
      });
    } finally {
      _validationInFlight = false;
    }
  }

  void _activated() {
    if (mounted) setState(() {
      _valid = true;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_valid) return ActivationScreen(onActivated: _activated);
    return widget.child;
  }
}
