import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/tarea.dart';
import 'connectivity_service.dart';

/// Excepción controlada para errores de validación o acceso a tareas.
class TaskFailure implements Exception {
  final String message;
  const TaskFailure(this.message);

  @override
  String toString() => message;
}

/// Contrato de repositorio de tareas académicas.
abstract class TaskRepository {
  Stream<List<Tarea>> watchTareas(String uid);

  Future<void> createTarea({
    required String uid,
    required String titulo,
    required DateTime fechaLimite,
  });

  Future<void> updateTarea({
    required String uid,
    required Tarea tarea,
  });

  Future<void> toggleCompleta({
    required String uid,
    required Tarea tarea,
  });

  Future<void> deleteTarea({
    required String uid,
    required String tareaId,
  });
}

/// Implementación real con Cloud Firestore y caché offline habilitada.
class FirestoreTaskRepository implements TaskRepository {
  FirestoreTaskRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance {
    _configureOfflineCache();
  }

  final FirebaseFirestore _db;

  void _configureOfflineCache() {
    _db.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  }

  CollectionReference<Map<String, dynamic>> _tareasRef(String uid) {
    return _db.collection('usuarios').doc(uid).collection('tareas');
  }

  @override
  Stream<List<Tarea>> watchTareas(String uid) {
    if (uid.isEmpty) {
      return Stream.error(const TaskFailure('Usuario no autenticado.'));
    }
    return _tareasRef(uid)
        .orderBy('fechaLimite')
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) =>
            snapshot.docs.map((doc) => Tarea.fromFirestore(doc)).toList());
  }

  @override
  Future<void> createTarea({
    required String uid,
    required String titulo,
    required DateTime fechaLimite,
  }) async {
    final error = Tarea.validarTitulo(titulo);
    if (error != null) throw TaskFailure(error);

    final docRef = _tareasRef(uid).doc();
    final tarea = Tarea(
      id: docRef.id,
      propietario: uid,
      titulo: titulo.trim(),
      estado: EstadoTarea.pendiente,
      fechaLimite: fechaLimite,
      actualizadoEn: DateTime.now(),
    );
    await docRef.set(tarea.toFirestore());
  }

  @override
  Future<void> updateTarea({
    required String uid,
    required Tarea tarea,
  }) async {
    if (tarea.propietario != uid) {
      throw const TaskFailure('No tienes permiso para modificar esta tarea.');
    }
    final error = Tarea.validarTitulo(tarea.titulo);
    if (error != null) throw TaskFailure(error);

    final updated = tarea.copyWith(
      titulo: tarea.titulo.trim(),
      actualizadoEn: DateTime.now(),
    );
    await _tareasRef(uid).doc(tarea.id).update(updated.toFirestore());
  }

  @override
  Future<void> toggleCompleta({
    required String uid,
    required Tarea tarea,
  }) async {
    final nextEstado =
        tarea.estaCompleta ? EstadoTarea.pendiente : EstadoTarea.completa;
    await updateTarea(
      uid: uid,
      tarea: tarea.copyWith(estado: nextEstado),
    );
  }

  @override
  Future<void> deleteTarea({
    required String uid,
    required String tareaId,
  }) async {
    await _tareasRef(uid).doc(tareaId).delete();
  }
}

/// Implementación local de demostración y pruebas con aislamiento por `uid`
/// y simulación de cola offline/sincronización.
class LocalDemoTaskRepository implements TaskRepository {
  LocalDemoTaskRepository({
    ConnectivityService? connectivityService,
    Map<String, List<Tarea>>? sharedStore,
  })  : _connectivity = connectivityService,
        _store = sharedStore ?? <String, List<Tarea>>{} {
    _connectivitySub = _connectivity?.isOnlineStream.listen((online) {
      if (online) {
        syncPendingWrites();
      }
    });
  }

  final ConnectivityService? _connectivity;
  final Map<String, List<Tarea>> _store;
  final Map<String, StreamController<List<Tarea>>> _controllers = {};
  StreamSubscription<bool>? _connectivitySub;
  int _seq = 1;

  StreamController<List<Tarea>> _controllerFor(String uid) {
    return _controllers.putIfAbsent(
      uid,
      () => StreamController<List<Tarea>>.broadcast(),
    );
  }

  List<Tarea> _sortedCopy(String uid) {
    final list = List<Tarea>.from(_store[uid] ?? const <Tarea>[]);
    list.sort((a, b) => a.fechaLimite.compareTo(b.fechaLimite));
    return list;
  }

  void _emit(String uid) {
    _controllerFor(uid).add(_sortedCopy(uid));
  }

  @override
  Stream<List<Tarea>> watchTareas(String uid) async* {
    if (uid.isEmpty) {
      throw const TaskFailure('Usuario no autenticado.');
    }
    yield _sortedCopy(uid);
    yield* _controllerFor(uid).stream;
  }

  Future<bool> _isOnline() async {
    if (_connectivity == null) return true;
    return _connectivity.checkOnline();
  }

  @override
  Future<void> createTarea({
    required String uid,
    required String titulo,
    required DateTime fechaLimite,
  }) async {
    final error = Tarea.validarTitulo(titulo);
    if (error != null) throw TaskFailure(error);

    final online = await _isOnline();
    final tarea = Tarea(
      id: 'local-${_seq++}',
      propietario: uid,
      titulo: titulo.trim(),
      estado: EstadoTarea.pendiente,
      fechaLimite: fechaLimite,
      actualizadoEn: DateTime.now(),
      tieneCambiosPendientes: !online,
    );
    _store.putIfAbsent(uid, () => []).add(tarea);
    _emit(uid);
  }

  @override
  Future<void> updateTarea({
    required String uid,
    required Tarea tarea,
  }) async {
    if (tarea.propietario != uid) {
      throw const TaskFailure('Acceso denegado: la tarea pertenece a otro usuario.');
    }
    final error = Tarea.validarTitulo(tarea.titulo);
    if (error != null) throw TaskFailure(error);

    final online = await _isOnline();
    final list = _store[uid] ?? [];
    final idx = list.indexWhere((t) => t.id == tarea.id);
    if (idx == -1) {
      throw const TaskFailure('No se encontró la tarea solicitada.');
    }
    list[idx] = tarea.copyWith(
      titulo: tarea.titulo.trim(),
      actualizadoEn: DateTime.now(),
      tieneCambiosPendientes: !online,
    );
    _emit(uid);
  }

  @override
  Future<void> toggleCompleta({
    required String uid,
    required Tarea tarea,
  }) async {
    final nextEstado =
        tarea.estaCompleta ? EstadoTarea.pendiente : EstadoTarea.completa;
    await updateTarea(
      uid: uid,
      tarea: tarea.copyWith(estado: nextEstado),
    );
  }

  @override
  Future<void> deleteTarea({
    required String uid,
    required String tareaId,
  }) async {
    final list = _store[uid];
    if (list == null) return;
    list.removeWhere((t) => t.id == tareaId && t.propietario == uid);
    _emit(uid);
  }

  /// Marca todos los cambios pendientes como sincronizados al recuperar conexión.
  void syncPendingWrites() {
    for (final entry in _store.entries) {
      bool changed = false;
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i].tieneCambiosPendientes) {
          entry.value[i] = entry.value[i].copyWith(tieneCambiosPendientes: false);
          changed = true;
        }
      }
      if (changed) _emit(entry.key);
    }
  }

  void dispose() {
    _connectivitySub?.cancel();
    for (final c in _controllers.values) {
      c.close();
    }
  }
}
