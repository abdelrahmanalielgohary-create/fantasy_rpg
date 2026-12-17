/// Central route definitions for the application.
/// Each feature should register its own routes here or via a feature-specific router.
class AppRouter {
  /// Route name for the home screen (the main game page).
  static const String home = '/';

  /// Route name for the login / authentication screen (if added later).
  static const String login = '/login';

  /// Generates the initial route settings map for [MaterialApp].
  static Map<String, Widget Function(BuildContext)> get routes => {
    home: (context) => const GamePage(),
    login: (context) => const Scaffold(body: Center(child: Text('Login'))),
  };
}
