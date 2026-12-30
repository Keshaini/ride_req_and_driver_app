import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/api_client.dart';
import 'screens/dispatcher_screen.dart';
import 'screens/driver_trips_screen.dart';
import 'screens/login_screen.dart';
import 'screens/request_trip_screen.dart';
import 'services/auth_service.dart';
import 'services/local_store.dart';
import 'services/trip_service.dart';
import 'state/auth_state.dart';
import 'state/booking_state.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final store = LocalStore(prefs);
  final api = ApiClient();
  final tripService = TripService(api);
  final auth = AuthState(AuthService(api), store, api);
  final booking = BookingState(tripService, store);

  auth.onLoggedIn = (user) => booking.loadPendingFor(user.id);
  auth.onLoggedOut = () {
    booking.clearSession();
    // Remove any open screens so the sign-in screen is shown.
    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  };

  // Sign in again from the saved session, if there is one.
  await auth.restoreSession();

  runApp(
    MultiProvider(
      providers: [
        Provider<TripService>.value(value: tripService),
        ChangeNotifierProvider<AuthState>.value(value: auth),
        ChangeNotifierProvider<BookingState>.value(value: booking),
      ],
      child: const RideApp(),
    ),
  );
}

class RideApp extends StatelessWidget {
  const RideApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ride Request',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B6EF3)),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Chooses the first screen from the signed-in user's role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthState>().user;
    if (user == null) return const LoginScreen();
    switch (user.role) {
      case 'passenger':
        return const RequestTripScreen();
      case 'driver':
        return const DriverTripsScreen();
      case 'dispatcher':
        return const DispatcherScreen();
      default:
        return const _UnsupportedRoleScreen();
    }
  }
}

class _UnsupportedRoleScreen extends StatelessWidget {
  const _UnsupportedRoleScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride Request'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthState>().logout(),
          ),
        ],
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This account has no screen in the app. '
            'Sign in as a passenger, a driver or the dispatcher.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
