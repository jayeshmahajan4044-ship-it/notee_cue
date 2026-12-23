import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notee/core/network/api_client.dart';
import 'package:notee/core/network/token_storage.dart';
import 'package:notee/core/theme/app_colors.dart';
import 'package:notee/core/theme/app_theme.dart';
import 'package:notee/core/theme/theme_provider.dart';
import 'package:notee/core/utils/validators.dart';
import 'package:notee/features/authentication/data/models/user_model.dart';
import 'package:notee/features/authentication/data/repositories/auth_repository.dart';
import 'package:notee/features/authentication/presentation/providers/auth_provider.dart';
import 'package:notee/features/authentication/presentation/screens/onboarding_screen.dart';
import 'package:notee/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:notee/features/settings/presentation/screens/settings_screen.dart';
import 'package:notee/features/tasks/data/models/task_model.dart';
import 'package:notee/features/tasks/data/repositories/task_repository.dart';
import 'package:notee/features/tasks/presentation/providers/task_provider.dart';

class _InMemoryTokenStore implements SecureTokenStore {
  String? _token;
  String? _email;
  bool _onboarding = true;

  @override
  Future<void> clearToken() async => _token = null;

  @override
  Future<bool> isOnboardingSeen() async => _onboarding;

  @override
  Future<void> markOnboardingSeen() async => _onboarding = true;

  @override
  Future<String?> readRememberedEmail() async => _email;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> saveRememberedEmail(String? email) async => _email = email;

  @override
  Future<void> saveToken(String token) async => _token = token;
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(super.api);

  final UserModel _user = UserModel(
    id: 'user-1',
    name: 'Jane Doe',
    email: 'jane@notee.app',
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 1),
  );

  @override
  Future<UserModel> getMe() async => _user;
}

class _FakeTaskRepository extends TaskRepository {
  _FakeTaskRepository(super.api);

  @override
  Future<TaskPageResult> fetchTasks({
    int page = 1,
    int limit = 50,
    String? search,
    TaskStatusFilter status = TaskStatusFilter.all,
    TaskPriority? priority,
    DateTime? dateFrom,
    DateTime? dateTo,
    String sortBy = 'createdAt',
    String sortOrder = 'desc',
  }) async {
    final now = DateTime.now();
    final todayNoon = DateTime(now.year, now.month, now.day, 14, 30);
    final tomorrowMorning =
        DateTime(now.year, now.month, now.day + 1, 9, 0);

    final tasks = [
      TaskModel(
        id: 't1',
        userId: 'user-1',
        title: 'Finalize quarterly reading notes',
        description: 'Summarize chapters 4 and 5 before evening',
        priority: TaskPriority.high,
        dueDate: todayNoon,
        isCompleted: false,
        completedAt: null,
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now,
      ),
      TaskModel(
        id: 't2',
        userId: 'user-1',
        title: 'Pick up groceries & coffee beans',
        description: 'Oat milk, spinach, espresso roast',
        priority: TaskPriority.medium,
        dueDate: tomorrowMorning,
        isCompleted: false,
        completedAt: null,
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now,
      ),
      TaskModel(
        id: 't3',
        userId: 'user-1',
        title: 'Morning run in the park',
        description: '5 km steady pace',
        priority: TaskPriority.low,
        dueDate: todayNoon,
        isCompleted: true,
        completedAt: now.subtract(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now,
      ),
    ];

    return TaskPageResult(
      tasks: tasks,
      summary: const TaskSummary(
        total: 3,
        pending: 2,
        completed: 1,
        overdue: 0,
        upcoming: 2,
      ),
      page: 1,
      totalPages: 1,
      totalItems: 3,
      hasNextPage: false,
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppValidators evaluates email and password strength', () {
    expect(AppValidators.email('valid@notee.app'), isNull);
    expect(AppValidators.email('invalid-email'), isNotNull);
    expect(
      AppValidators.evaluatePasswordStrength('abc'),
      PasswordStrength.weak,
    );
    expect(
      AppValidators.evaluatePasswordStrength('Abcdef12!@#\$'),
      PasswordStrength.strong,
    );
  });

  test('ThemeProvider persists and restores Light, Dark, and System modes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final provider = ThemeProvider(prefs: prefs);
    await provider.loadTheme();
    expect(provider.themeMode, ThemeMode.system);

    await provider.setThemeMode(ThemeMode.dark);
    expect(provider.themeMode, ThemeMode.dark);

    final restored = ThemeProvider(prefs: prefs);
    await restored.loadTheme();
    expect(restored.themeMode, ThemeMode.dark);

    await restored.setThemeMode(ThemeMode.light);
    final restoredLight = ThemeProvider(prefs: prefs);
    await restoredLight.loadTheme();
    expect(restoredLight.themeMode, ThemeMode.light);
  });

  testWidgets('Dashboard renders real overview counts and tasks in Light and Dark themes',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final tokenStore = _InMemoryTokenStore();
    await tokenStore.saveToken('fake-jwt');
    final api = ApiClient(tokenStorage: tokenStore);
    final authProvider = AuthProvider(
      repository: _FakeAuthRepository(api),
      tokenStorage: tokenStore,
    );
    await authProvider.initialize();
    final taskProvider = TaskProvider(_FakeTaskRepository(api));
    final themeProvider = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: taskProvider),
          ChangeNotifierProvider.value(value: themeProvider),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: theme.themeMode,
            home: const DashboardScreen(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.textContaining('Jane'), findsOneWidget);
    expect(find.text('Create new task'), findsOneWidget);
    expect(find.text('Tasks overview'), findsOneWidget);
    expect(find.text('Finalize quarterly reading notes'), findsOneWidget);
    expect(find.text('All tasks · 3'), findsOneWidget);

    // Switch to dark theme and verify surface token updates
    await themeProvider.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, NoteeColors.dark.background);
  });

  testWidgets('Onboarding and Settings screens render without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tokenStore = _InMemoryTokenStore();
    final api = ApiClient(tokenStorage: tokenStore);
    final authProvider = AuthProvider(
      repository: _FakeAuthRepository(api),
      tokenStorage: tokenStore,
    );
    final taskProvider = TaskProvider(_FakeTaskRepository(api));
    final themeProvider = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: taskProvider),
          ChangeNotifierProvider.value(value: themeProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Let's get started"), findsOneWidget);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: taskProvider),
          ChangeNotifierProvider.value(value: themeProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Light mode'), findsOneWidget);
    expect(find.text('Dark mode'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
  });
}
