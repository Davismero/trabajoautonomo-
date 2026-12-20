import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Servicio para monitorear el estado de conectividad de red.
abstract class ConnectivityService {
  Stream<bool> get isOnlineStream;
  Future<bool> checkOnline();
}

/// Implementación basada en `connectivity_plus`.
class DeviceConnectivityService implements ConnectivityService {
  DeviceConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Stream<bool> get isOnlineStream => _connectivity.onConnectivityChanged.map(
        (results) => results.any((r) => r != ConnectivityResult.none),
      );

  @override
  Future<bool> checkOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}

/// Implementación controlable para pruebas de modo avión y reconexión.
class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({bool initialOnline = true})
      : _isOnline = initialOnline;

  final _controller = StreamController<bool>.broadcast();
  bool _isOnline;

  bool get isOnline => _isOnline;

  void setOnline(bool value) {
    _isOnline = value;
    _controller.add(value);
  }

  @override
  Stream<bool> get isOnlineStream => _controller.stream;

  @override
  Future<bool> checkOnline() async => _isOnline;
}
