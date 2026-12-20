import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/tasks_screen.dart';
import 'services/auth_service.dart';
import 'services/connectivity_service.dart';
import 'services/task_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final bool useFirebase = DefaultFirebaseOptions.isConfigured;
  if (useFirebase) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  final connectivityService = DeviceConnectivityService();
  final AuthService authService =
      useFirebase ? FirebaseAuthService() : LocalDemoAuthService();
  final TaskRepository taskRepository = useFirebase
      ? FirestoreTaskRepository()
      : LocalDemoTaskRepository(connectivityService: connectivityService);

  runApp(
    AgendaAcademicaApp(
      authService: authService,
      taskRepository: taskRepository,
      connectivityService: connectivityService,
      isDemoMode: !useFirebase,
    ),
  );
}

class AgendaAcademicaApp extends StatelessWidget {
  const AgendaAcademicaApp({
    super.key,
    required this.authService,
    required this.taskRepository,
    required this.connectivityService,
    this.isDemoMode = false,
  });

  final AuthService authService;
  final TaskRepository taskRepository;
  final ConnectivityService connectivityService;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Agenda Académica',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        useMaterial3: true,
      ),
      home: StreamBuilder<AppUser?>(
        initialData: authService.currentUser,
        stream: authService.authStateChanges,
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user == null) {
            return LoginScreen(
              authService: authService,
              isDemoMode: isDemoMode,
            );
          }
          return TasksScreen(
            user: user,
            authService: authService,
            taskRepository: taskRepository,
            connectivityService: connectivityService,
            isDemoMode: isDemoMode,
          );
        },
      ),
    );
  }
}
