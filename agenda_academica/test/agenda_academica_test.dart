import 'package:agenda_academica/main.dart';
import 'package:agenda_academica/models/tarea.dart';
import 'package:agenda_academica/services/auth_service.dart';
import 'package:agenda_academica/services/connectivity_service.dart';
import 'package:agenda_academica/services/task_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pruebas obligatorias de Agenda Académica', () {
    testWidgets('1 y 2. Cuenta A crea tarea y Cuenta B no accede a tareas de A',
        (tester) async {
      final connectivity = FakeConnectivityService(initialOnline: true);
      final auth = LocalDemoAuthService();
      final repo = LocalDemoTaskRepository(connectivityService: connectivity);

      await tester.pumpWidget(
        AgendaAcademicaApp(
          authService: auth,
          taskRepository: repo,
          connectivityService: connectivity,
          isDemoMode: true,
        ),
      );

      // Iniciar sesión con Cuenta A
      await tester.ensureVisible(find.byKey(const Key('quick_account_a')));
      await tester.tap(find.byKey(const Key('quick_account_a')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Mis Tareas'), findsOneWidget);

      // Crear tarea con Cuenta A
      await tester.tap(find.byKey(const Key('add_task_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('task_title_field')),
        'Informe de Cloud Firestore',
      );
      await tester.tap(find.byKey(const Key('save_task_button')));
      await tester.pumpAndSettle();

      expect(find.text('Informe de Cloud Firestore'), findsOneWidget);

      // Cerrar sesión e iniciar con Cuenta B
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('quick_account_b')));
      await tester.tap(find.byKey(const Key('quick_account_b')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // Cuenta B NO ve la tarea de Cuenta A
      expect(find.text('Informe de Cloud Firestore'), findsNothing);
      expect(
        find.textContaining('No tienes tareas registradas'),
        findsOneWidget,
      );

      // Verificar también aislamiento a nivel de repositorio
      final tareasA = await repo.watchTareas('uid-cuenta-a').first;
      expect(tareasA.length, 1);
      expect(
        () => repo.updateTarea(uid: 'uid-cuenta-b', tarea: tareasA.first),
        throwsA(isA<TaskFailure>()),
      );

      repo.dispose();
    });

    testWidgets('3. Enviar título vacío rechaza el dato con mensaje claro',
        (tester) async {
      final connectivity = FakeConnectivityService(initialOnline: true);
      final auth = LocalDemoAuthService(
        initialUser: const AppUser(
          uid: 'uid-cuenta-a',
          email: 'estudiantea@espam.edu.ec',
        ),
      );
      final repo = LocalDemoTaskRepository(connectivityService: connectivity);

      await tester.pumpWidget(
        AgendaAcademicaApp(
          authService: auth,
          taskRepository: repo,
          connectivityService: connectivity,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('add_task_fab')));
      await tester.pumpAndSettle();

      // Intentar guardar con espacios vacíos
      await tester.enterText(find.byKey(const Key('task_title_field')), '   ');
      await tester.tap(find.byKey(const Key('save_task_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('El título de la tarea es obligatorio.'),
        findsOneWidget,
      );
      repo.dispose();
    });

    testWidgets(
        '4 y 5. Modo avión informa desconexión, guarda local y sincroniza al reconectar',
        (tester) async {
      final connectivity = FakeConnectivityService(initialOnline: true);
      final auth = LocalDemoAuthService(
        initialUser: const AppUser(
          uid: 'uid-cuenta-a',
          email: 'estudiantea@espam.edu.ec',
        ),
      );
      final repo = LocalDemoTaskRepository(connectivityService: connectivity);

      await tester.pumpWidget(
        AgendaAcademicaApp(
          authService: auth,
          taskRepository: repo,
          connectivityService: connectivity,
        ),
      );
      await tester.pumpAndSettle();

      // Activar modo avión
      connectivity.setOnline(false);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_banner')), findsOneWidget);
      expect(find.text('Sin red'), findsOneWidget);

      // Crear tarea estando sin conexión
      await tester.tap(find.byKey(const Key('add_task_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('task_title_field')),
        'Tarea creada sin internet',
      );
      await tester.tap(find.byKey(const Key('save_task_button')));
      await tester.pumpAndSettle();

      expect(find.text('Tarea creada sin internet'), findsOneWidget);
      expect(find.text('Pendiente de sync'), findsOneWidget);

      // Recuperar conexión -> sincroniza automáticamente
      connectivity.setOnline(true);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_banner')), findsNothing);
      expect(find.text('Pendiente de sync'), findsNothing);
      expect(find.text('Tarea creada sin internet'), findsOneWidget);

      repo.dispose();
    });

    testWidgets('6. Cerrar y abrir app recupera tareas, completar y eliminar',
        (tester) async {
      final sharedStore = <String, List<Tarea>>{};
      final connectivity = FakeConnectivityService(initialOnline: true);
      final auth = LocalDemoAuthService(
        initialUser: const AppUser(
          uid: 'uid-cuenta-a',
          email: 'estudiantea@espam.edu.ec',
        ),
      );
      final repo1 = LocalDemoTaskRepository(
        connectivityService: connectivity,
        sharedStore: sharedStore,
      );

      await repo1.createTarea(
        uid: 'uid-cuenta-a',
        titulo: 'Exposición final',
        fechaLimite: DateTime(2026, 12, 21),
      );

      // Simular cierre y reapertura de la aplicación con almacenamiento persistido
      final repo2 = LocalDemoTaskRepository(
        connectivityService: connectivity,
        sharedStore: sharedStore,
      );

      await tester.pumpWidget(
        AgendaAcademicaApp(
          authService: auth,
          taskRepository: repo2,
          connectivityService: connectivity,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Exposición final'), findsOneWidget);

      // Marcar como completa
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      final tareasAfterComplete = await repo2.watchTareas('uid-cuenta-a').first;
      expect(tareasAfterComplete.first.estado, EstadoTarea.completa);

      // Eliminar con confirmación
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Exposición final'), findsNothing);
      repo1.dispose();
      repo2.dispose();
    });
  });
}
