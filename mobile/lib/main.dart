import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/authentication/data/repositories/auth_repository.dart';
import 'features/authentication/presentation/providers/auth_provider.dart';
import 'features/glance/presentation/providers/glance_connection_provider.dart';
import 'features/profile/data/repositories/profile_repository.dart';
import 'features/profile/presentation/providers/profile_provider.dart';
import 'features/tasks/data/repositories/task_repository.dart';
import 'features/tasks/presentation/providers/task_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorage();
  final apiClient = ApiClient(tokenStorage: tokenStorage);

  final authProvider = AuthProvider(
    repository: AuthRepository(apiClient),
    tokenStorage: tokenStorage,
  );
  final taskProvider = TaskProvider(TaskRepository(apiClient));
  final profileProvider = ProfileProvider(ProfileRepository(apiClient));
  final themeProvider = ThemeProvider();
  final glanceProvider = GlanceConnectionProvider();

  taskProvider.onTasksChanged = glanceProvider.syncFromTasks;

  apiClient.onUnauthorized = () {
    taskProvider.resetState();
    authProvider.handleUnauthorized();
  };

  runApp(
    NoteeApp(
      authProvider: authProvider,
      taskProvider: taskProvider,
      profileProvider: profileProvider,
      themeProvider: themeProvider,
      glanceProvider: glanceProvider,
    ),
  );
}

class NoteeApp extends StatefulWidget {
  const NoteeApp({
    super.key,
    required this.authProvider,
    required this.taskProvider,
    required this.profileProvider,
    required this.themeProvider,
    required this.glanceProvider,
  });

  final AuthProvider authProvider;
  final TaskProvider taskProvider;
  final ProfileProvider profileProvider;
  final ThemeProvider themeProvider;
  final GlanceConnectionProvider glanceProvider;

  @override
  State<NoteeApp> createState() => _NoteeAppState();
}

class _NoteeAppState extends State<NoteeApp> {
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    _appRouter = AppRouter(widget.authProvider);
    widget.themeProvider.loadTheme();
    widget.authProvider.initialize();
    widget.glanceProvider.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.authProvider),
        ChangeNotifierProvider.value(value: widget.taskProvider),
        ChangeNotifierProvider.value(value: widget.profileProvider),
        ChangeNotifierProvider.value(value: widget.themeProvider),
        ChangeNotifierProvider.value(value: widget.glanceProvider),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          return MaterialApp.router(
            title: 'Notee Cue',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: theme.themeMode,
            routerConfig: _appRouter.router,
          );
        },
      ),
    );
  }
}
