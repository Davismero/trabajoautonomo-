import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/tarea.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/task_repository.dart';
import 'task_form_screen.dart';

enum _FiltroTareas { todas, pendientes, completas }

/// Pantalla 2: Listado de tareas del usuario autenticado.
class TasksScreen extends StatefulWidget {
  const TasksScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.taskRepository,
    required this.connectivityService,
    this.isDemoMode = false,
  });

  final AppUser user;
  final AuthService authService;
  final TaskRepository taskRepository;
  final ConnectivityService connectivityService;
  final bool isDemoMode;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  _FiltroTareas _filtro = _FiltroTareas.todas;
  bool _isOnline = true;
  StreamSubscription<bool>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    final initial = await widget.connectivityService.checkOnline();
    if (mounted) setState(() => _isOnline = initial);
    _connectivitySub =
        widget.connectivityService.isOnlineStream.listen((online) {
      if (mounted) setState(() => _isOnline = online);
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _openForm([Tarea? tarea]) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(
          uid: widget.user.uid,
          taskRepository: widget.taskRepository,
          tareaExistente: tarea,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Tarea tarea) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar tarea'),
        content: Text(
          '¿Seguro que deseas eliminar "${tarea.titulo}"? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirm_delete_button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await widget.taskRepository.deleteTarea(
        uid: widget.user.uid,
        tareaId: tarea.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarea eliminada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar: $e')),
        );
      }
    }
  }

  Future<void> _toggleCompleta(Tarea tarea) async {
    try {
      await widget.taskRepository.toggleCompleta(
        uid: widget.user.uid,
        tarea: tarea,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al actualizar estado: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mis Tareas'),
            Text(
              widget.user.email,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Chip(
              avatar: Icon(
                _isOnline ? Icons.cloud_done : Icons.cloud_off,
                size: 16,
                color: _isOnline
                    ? Colors.green.shade700
                    : theme.colorScheme.error,
              ),
              label: Text(_isOnline ? 'En línea' : 'Sin red'),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            key: const Key('logout_button'),
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => widget.authService.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_isOnline)
            Container(
              key: const Key('offline_banner'),
              width: double.infinity,
              color: theme.colorScheme.errorContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.wifi_off,
                    size: 20,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Sin conexión a internet. Puedes seguir guardando tareas; se sincronizarán al reconectar.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Todas'),
                  selected: _filtro == _FiltroTareas.todas,
                  onSelected: (_) =>
                      setState(() => _filtro = _FiltroTareas.todas),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Pendientes'),
                  selected: _filtro == _FiltroTareas.pendientes,
                  onSelected: (_) =>
                      setState(() => _filtro = _FiltroTareas.pendientes),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Completas'),
                  selected: _filtro == _FiltroTareas.completas,
                  onSelected: (_) =>
                      setState(() => _filtro = _FiltroTareas.completas),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Tarea>>(
              stream: widget.taskRepository.watchTareas(widget.user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Cargando tareas académicas...'),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No se pudieron cargar las tareas.\n${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => setState(() {}),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final allTasks = snapshot.data ?? const <Tarea>[];
                final filtered = allTasks.where((t) {
                  return switch (_filtro) {
                    _FiltroTareas.todas => true,
                    _FiltroTareas.pendientes => !t.estaCompleta,
                    _FiltroTareas.completas => t.estaCompleta,
                  };
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.assignment_outlined,
                            size: 56,
                            color: theme.colorScheme.outline,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            allTasks.isEmpty
                                ? 'No tienes tareas registradas.\nToca el botón + para agregar una.'
                                : 'No hay tareas en esta categoría.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final tarea = filtered[index];
                    final isOverdue = !tarea.estaCompleta &&
                        tarea.fechaLimite.isBefore(
                          DateTime.now().subtract(const Duration(days: 1)),
                        );

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: ListTile(
                        leading: Checkbox(
                          key: Key('checkbox_${tarea.id}'),
                          value: tarea.estaCompleta,
                          onChanged: (_) => _toggleCompleta(tarea),
                        ),
                        title: Text(
                          tarea.titulo,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration: tarea.estaCompleta
                                ? TextDecoration.lineThrough
                                : null,
                            color: tarea.estaCompleta
                                ? theme.colorScheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Entrega: ${dateFormat.format(tarea.fechaLimite)}',
                                style: TextStyle(
                                  color: isOverdue
                                      ? theme.colorScheme.error
                                      : theme.colorScheme.onSurfaceVariant,
                                  fontWeight: isOverdue ? FontWeight.w600 : null,
                                ),
                              ),
                              if (tarea.tieneCambiosPendientes)
                                Chip(
                                  label: const Text('Pendiente de sync'),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  labelStyle: theme.textTheme.labelSmall,
                                ),
                            ],
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Editar',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _openForm(tarea),
                            ),
                            IconButton(
                              key: Key('delete_${tarea.id}'),
                              tooltip: 'Eliminar',
                              icon: Icon(
                                Icons.delete_outline,
                                color: theme.colorScheme.error,
                              ),
                              onPressed: () => _confirmDelete(tarea),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_task_fab'),
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva tarea'),
      ),
    );
  }
}
