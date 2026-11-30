import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/network/auth_interceptor.dart';
import 'core/network/movie_log_client.dart';
import 'core/storage/email_preferences.dart';
import 'core/storage/token_storage.dart';
import 'core/network/tmdb_client.dart';
import 'data/genre_preference_store.dart';
import 'data/models/tmdb_movie_dto.dart';
import 'data/services/auth_api_service.dart';
import 'data/services/favorite_api_service.dart';
import 'data/services/movie_record_api_service.dart';
import 'data/services/member_api_service.dart';
import 'data/services/sign_up_service.dart';
import 'data/services/rating_api_service.dart';
import 'data/services/tmdb_movie_service.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/movie_detail_screen.dart';
import 'screens/movie_search_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/movies_screen.dart';
import 'screens/my_screen.dart';
import 'screens/my_ratings_screen.dart';
import 'screens/sign_up_screen.dart';
import 'screens/start_screen.dart';
import 'theme/app_theme.dart';
import 'view_models/auth_view_model.dart';
import 'view_models/favorite_detail_view_model.dart';
import 'view_models/favorites_view_model.dart';
import 'view_models/paged_movies_view_model.dart';
import 'view_models/movie_home_view_model.dart';
import 'view_models/movie_list_view_model.dart';
import 'view_models/movie_detail_view_model.dart';
import 'view_models/my_ratings_view_model.dart';
import 'view_models/sign_up_view_model.dart';

GoRouter createAppRouter({
  required AuthViewModel auth,
  String initialLocation = '/splash',
  GenrePreferenceStore? genrePreferenceStore,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: auth,
    redirect: (_, state) {
      final path = state.uri.path;
      final entering = path == '/login' || path == '/signup';
      final splash = path == '/splash';
      switch (auth.status) {
        case AuthStatus.initializing:
        case AuthStatus.checkFailed:
        case AuthStatus.clearing:
          if (splash) return null;
          final preserve =
              auth.status != AuthStatus.clearing &&
              path != '/login' &&
              path != '/start';
          return Uri(
            path: '/splash',
            queryParameters: preserve ? {'next': state.uri.toString()} : null,
          ).toString();
        case AuthStatus.signedOut:
        case AuthStatus.signingIn:
          if (splash && state.uri.queryParameters['next'] == '/signup') {
            return '/signup';
          }
          return entering ? null : '/login';
        case AuthStatus.signedIn:
          final next = Uri.tryParse(state.uri.queryParameters['next'] ?? '');
          if (splash &&
              next != null &&
              !next.hasAuthority &&
              !next.hasScheme &&
              (next.path == '/home' ||
                  next.path == '/movies' ||
                  next.path.startsWith('/movies/') ||
                  next.path == '/my' ||
                  next.path == '/my/ratings' ||
                  next.path == '/my/favorites' ||
                  next.path == '/my/profile/edit')) {
            return next.toString();
          }
          return splash || entering || path == '/start' ? '/home' : null;
      }
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/start', redirect: (_, _) => '/login'),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/signup',
        builder: (context, _) => ChangeNotifierProvider(
          create: (_) => SignUpViewModel(context.read<SignUpService>()),
          child: const SignUpScreen(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, _) => ChangeNotifierProvider(
                  create: (_) =>
                      MovieHomeViewModel(context.read<TmdbMovieService>())
                        ..loadPopular(),
                  child: const HomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/movies',
                builder: (context, state) => ChangeNotifierProvider(
                  create: (_) => MovieListViewModel(
                    context.read<TmdbMovieService>(),
                    preferenceStore: genrePreferenceStore,
                    initialGenres:
                        state.uri.queryParametersAll.containsKey('genre')
                        ? state.uri.queryParametersAll['genre']!
                              .map(int.tryParse)
                              .whereType<int>()
                              .toList()
                        : null,
                  )..loadInitial(),
                  child: const MoviesScreen(),
                ),
                routes: [
                  GoRoute(
                    path: 'search',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => ChangeNotifierProvider(
                      create: (_) => PagedMoviesViewModel(),
                      child: const MovieSearchScreen(),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/my',
                builder: (_, _) => const MyScreen(),
                routes: [
                  GoRoute(
                    path: 'ratings',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, _) => ChangeNotifierProvider(
                      create: (_) => MyRatingsViewModel(
                        context.read<RatingApiService>(),
                        context.read<AuthViewModel>(),
                      ),
                      child: const MyRatingsScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'favorites',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, _) => ChangeNotifierProvider(
                      key: ValueKey(
                        context.select(
                          (AuthViewModel auth) => auth.sessionVersion,
                        ),
                      ),
                      create: (_) => FavoritesViewModel(
                        context.read<FavoriteApiService>(),
                        context.read<TmdbMovieService>(),
                        context.read<AuthViewModel>(),
                      )..refresh(),
                      child: const FavoritesScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'profile/edit',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => const EditProfileScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/movies/:movieId',
        builder: (context, state) {
          final movieId = int.tryParse(state.pathParameters['movieId'] ?? '');
          if (movieId == null || movieId <= 0) {
            return const MovieNotFoundScreen();
          }
          final extra = state.extra;
          final initial = extra is TmdbMovieDto && extra.id == movieId
              ? extra
              : null;
          final version = context.select(
            (AuthViewModel auth) => auth.sessionVersion,
          );
          return MultiProvider(
            key: ValueKey((movieId, version)),
            providers: [
              ChangeNotifierProvider(
                create: (_) => MovieDetailViewModel(
                  context.read<TmdbMovieService>(),
                  movieId,
                  context.read<RatingApiService>(),
                  context.read<MovieRecordApiService>(),
                  movie: initial,
                )..load(),
              ),
              ChangeNotifierProvider(
                lazy: false,
                create: (_) => FavoriteDetailViewModel(
                  context.read<FavoriteApiService>(),
                  context.read<AuthViewModel>(),
                  movieId,
                )..refresh(),
              ),
            ],
            child: const MovieDetailPage(),
          );
        },
      ),
    ],
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const MovieLogApp());
}

class MovieLogApp extends StatefulWidget {
  const MovieLogApp({
    this.service,
    this.workbookClient,
    this.protectedClient,
    this.tokenStorage = const SecureTokenStorage(FlutterSecureStorage()),
    this.emailPreferences = const SharedEmailPreferences(),
    this.initialLocation = '/splash',
    this.genrePreferenceStore,
    super.key,
  });

  final TmdbMovieService? service;
  final Dio? workbookClient;
  final Dio? protectedClient;
  final TokenStorage tokenStorage;
  final EmailPreferences emailPreferences;
  final String initialLocation;
  final GenrePreferenceStore? genrePreferenceStore;

  @override
  State<MovieLogApp> createState() => _MovieLogAppState();
}

class _MovieLogAppState extends State<MovieLogApp> {
  late final Dio _publicDio;
  late final Dio _authDio;
  late final AuthViewModel _auth;
  late final AuthInterceptor _interceptor;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _publicDio = widget.workbookClient ?? createMovieLogClient();
    _authDio = widget.protectedClient ?? createMovieLogClient();
    _auth = AuthViewModel(
      widget.tokenStorage,
      AuthApiService(_publicDio),
      MemberApiService(_authDio),
    );
    _interceptor = AuthInterceptor(
      () => _auth.session,
      (version) => unawaited(_auth.expireSession(version)),
    );
    _authDio.interceptors.add(_interceptor);
    _router = createAppRouter(
      auth: _auth,
      initialLocation: widget.initialLocation,
      genrePreferenceStore: widget.genrePreferenceStore,
    );
    unawaited(_auth.restoreSession());
  }

  @override
  void dispose() {
    _router.dispose();
    _auth.dispose();
    _authDio.interceptors.remove(_interceptor);
    if (widget.workbookClient == null) _publicDio.close(force: true);
    if (widget.protectedClient == null) _authDio.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _auth),
      Provider<EmailPreferences>.value(value: widget.emailPreferences),
      Provider<SignUpService>(create: (_) => SignUpService(_publicDio)),
      Provider<RatingApiService>(
        create: (_) => RatingApiService(_publicDio, _authDio),
      ),
      Provider<FavoriteApiService>(create: (_) => FavoriteApiService(_authDio)),
      Provider<MovieRecordApiService>(
        create: (_) => MovieRecordApiService(_authDio),
      ),
      Provider<TmdbMovieService>(
        create: (_) => widget.service ?? TmdbMovieService(createTmdbClient()),
        dispose: (_, service) {
          if (widget.service == null) service.close();
        },
      ),
    ],
    child: MaterialApp.router(
      title: 'MovieLog',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
    ),
  );
}

class MainShell extends StatefulWidget {
  const MainShell({required this.navigationShell, super.key});
  final StatefulNavigationShell navigationShell;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<AuthViewModel>().loadMember());
    });
  }

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        key: const Key('mainNavigationBar'),
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.movie_outlined),
            selectedIcon: Icon(Icons.movie),
            label: '영화',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '마이',
          ),
        ],
      ),
    ),
  );
}
