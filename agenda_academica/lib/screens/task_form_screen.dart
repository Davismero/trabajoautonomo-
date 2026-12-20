import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/tarea.dart';
import '../services/task_repository.dart';

/// Pantalla 3: Formulario para crear o editar una tarea académica.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({
    super.key,
    required this.uid,
    required this.taskRepository,
    this.tareaExistente,
  });

  final String uid;
  final TaskRepository taskRepository;
  final Tarea? tareaExistente;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloController;
  late DateTime _fechaLimite;
  late EstadoTarea _estado;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.tareaExistente != null;

  @override
  void initState() {
    super.initState();
    final existente = widget.tareaExistente;
    _tituloController = TextEditingController(text: existente?.titulo ?? '');
    _fechaLimite =
        existente?.fechaLimite ?? DateTime.now().add(const Duration(days: 2));
    _estado = existente?.estado ?? EstadoTarea.pendiente;
  }

  @override
  void dispose() {
    _tituloController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaLimite,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() => _fechaLimite = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      if (_isEditing) {
        await widget.taskRepository.updateTarea(
          uid: widget.uid,
          tarea: widget.tareaExistente!.copyWith(
            titulo: _tituloController.text.trim(),
            fechaLimite: _fechaLimite,
            estado: _estado,
          ),
        );
      } else {
        await widget.taskRepository.createTarea(
          uid: widget.uid,
          titulo: _tituloController.text.trim(),
          fechaLimite: _fechaLimite,
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } on TaskFailure catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'No se pudo guardar la tarea: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedDate = DateFormat('dd/MM/yyyy').format(_fechaLimite);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar tarea' : 'Nueva tarea'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const Key('task_title_field'),
                    controller: _tituloController,
                    maxLength: 200,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Título de la tarea',
                      hintText: 'Ej. Preparar exposición de servicios en la nube',
                      border: OutlineInputBorder(),
                    ),
                    validator: Tarea.validarTitulo,
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _isSaving ? null : _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Fecha límite',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(formattedDate),
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<EstadoTarea>(
                      initialValue: _estado,
                      decoration: const InputDecoration(
                        labelText: 'Estado',
                        border: OutlineInputBorder(),
                      ),
                      items: EstadoTarea.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(e.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _estado = value);
                      },
                    ),
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    key: const Key('save_task_button'),
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_isEditing ? 'Guardar cambios' : 'Crear tarea'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
