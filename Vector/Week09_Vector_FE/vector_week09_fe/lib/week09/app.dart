import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/tmdb_movie_service.dart';
import '../theme/app_theme.dart';
import 'favorite_api_service.dart';
import 'favorites_view_model.dart';
import 'favorites_screen.dart';
import 'movie_page.dart';
import 'movie_record_api_service.dart';
import 'movie_detail_view_model.dart';
import 'movie_detail_screen.dart';
import 'movie_list_screen.dart';
import 'movie_search_screen.dart';
import 'rating_dialog.dart';
import 'session.dart';

class Week09App extends StatefulWidget {
  final AuthViewModel? auth;
  final PagedMovieService? movies;
  final FavoriteGateway? favorites;
  final RecordGateway? records;
  final String initialLocation;
  const Week09App({
    super.key,
    this.auth,
    this.movies,
    this.favorites,
    this.records,
    this.initialLocation = '/movies',
  });
  @override
  State<Week09App> createState() => _Week09AppState();
}

class _Week09AppState extends State<Week09App> {
  late final publicDio = Dio(
    BaseOptions(
      baseUrl: const String.fromEnvironment(
        'MEMBER_API_URL',
        defaultValue: 'http://localhost:3000',
      ),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  late final authDio = Dio(publicDio.options.copyWith());
  late final auth =
      widget.auth ??
      AuthViewModel(
        publicDio,
        authDio,
        const SecureTokenStorage(),
        prefix: const String.fromEnvironment(
          'AUTH_API_PREFIX',
          defaultValue: '/v7',
        ),
      );
  final tmdb = TmdbMovieService(
    token: const String.fromEnvironment('TMDB_READ_ACCESS_TOKEN'),
  );
  late final PagedMovieService movies = widget.movies ?? tmdb;
  late final favorites =
      widget.favorites ??
      FavoriteApiService(
        authDio,
        prefix: const String.fromEnvironment(
          'MOVIELOG_API_PREFIX',
          defaultValue: '/v8',
        ),
      );
  late final records =
      widget.records ??
      MovieRecordApiService(
        authDio,
        prefix: const String.fromEnvironment(
          'MOVIELOG_API_PREFIX',
          defaultValue: '/v8',
        ),
      );
  late final favoriteModel = FavoritesViewModel(favorites, movies, auth);
  late final router = GoRouter(
    initialLocation: widget.initialLocation,
    refreshListenable: auth,
    redirect: (_, state) {
      final path = state.uri.path;
      if (auth.status == AuthStatus.initializing ||
          auth.status == AuthStatus.verificationFailed) {
        return path == '/session' ? null : '/session';
      }
      if (auth.status != AuthStatus.loggedIn) {
        return path == '/login' ? null : '/login';
      }
      if (path == '/login' || path == '/session' || path == '/') {
        return '/movies';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, _) => LoginScreen(auth: auth),
      ),
      GoRoute(
        path: '/session',
        builder: (_, _) => SessionScreen(auth: auth),
      ),
      GoRoute(path: '/', redirect: (_, _) => '/movies'),
      GoRoute(
        path: '/movies/search',
        builder: (_, _) => MovieSearchScreen(service: movies),
      ),
      GoRoute(
        path: '/movies/:id',
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['id']!);
          return id == null
              ? const Scaffold(body: Center(child: Text('잘못된 영화 ID입니다.')))
              : Week09MovieDetailScreen(
                  key: ValueKey('${auth.epoch}:$id'),
                  model: MovieDetailViewModel(
                    id,
                    movies,
                    favorites,
                    records,
                    auth,
                  ),
                );
        },
      ),
      GoRoute(
        path: '/my/favorites',
        builder: (_, _) => FavoritesScreen(model: favoriteModel),
      ),
      GoRoute(
        path: '/my/ratings',
        builder: (_, _) => MemberRatingsScreen(auth: auth, records: records),
      ),
      GoRoute(
        path: '/my/profile/edit',
        builder: (_, _) => ProfileEditScreen(auth: auth),
      ),
      ShellRoute(
        builder: (context, state, child) => Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            selectedIndex: state.uri.path == '/profile' ? 1 : 0,
            onDestinationSelected: (i) =>
                context.go(i == 0 ? '/movies' : '/profile'),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.movie_outlined),
                label: '영화',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: '마이',
              ),
            ],
          ),
        ),
        routes: [
          GoRoute(
            path: '/movies',
            builder: (_, _) => MovieListScreen(service: movies),
          ),
          GoRoute(path: '/home', redirect: (_, _) => '/movies'),
          GoRoute(
            path: '/profile',
            builder: (_, _) => ProfileScreen(auth: auth),
          ),
        ],
      ),
    ],
  );
  @override
  void initState() {
    super.initState();
    if (widget.auth == null) {
      authDio.interceptors.add(AuthInterceptor(auth));
      unawaited(auth.restoreSession());
    }
  }

  @override
  void dispose() {
    router.dispose();
    favoriteModel.dispose();
    if (widget.auth == null) auth.dispose();
    publicDio.close();
    authDio.close();
    tmdb.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'MovieLog',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routerConfig: router,
  );
}

class SessionScreen extends StatelessWidget {
  final AuthViewModel auth;
  const SessionScreen({super.key, required this.auth});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('MovieLog')),
    body: Center(
      child: auth.status == AuthStatus.verificationFailed
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('로그인 상태를 확인하지 못했어요.'),
                TextButton(
                  onPressed: auth.restoreSession,
                  child: const Text('다시 시도'),
                ),
              ],
            )
          : const CircularProgressIndicator(),
    ),
  );
}

class LoginScreen extends StatefulWidget {
  final AuthViewModel auth;
  const LoginScreen({super.key, required this.auth});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), password = TextEditingController();
  bool remember = false, ready = false;
  @override
  void initState() {
    super.initState();
    _restoreEmail();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.auth.consumeExpiry()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('세션이 만료되었습니다. 다시 로그인해주세요.')),
        );
      }
    });
  }

  Future<void> _restoreEmail() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        email.text = p.getString('rememberedEmail') ?? '';
        remember = email.text.isNotEmpty;
        ready = true;
      });
    }
  }

  Future<void> login() async {
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim()) ||
        password.text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('이메일과 비밀번호를 확인해주세요.')));
      return;
    }
    final p = await SharedPreferences.getInstance();
    if (remember) {
      await p.setString('rememberedEmail', email.text.trim());
    } else {
      await p.remove('rememberedEmail');
    }
    if (mounted) await widget.auth.login(email.text, password.text);
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.auth,
    builder: (_, _) {
      final busy = widget.auth.status == AuthStatus.loggingIn;
      return Scaffold(
        appBar: AppBar(title: const Text('로그인')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 56),
            Icon(
              Icons.movie,
              size: 72,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            const Text(
              'MovieLog에 로그인',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 40),
            TextField(
              controller: email,
              enabled: ready && !busy,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: '이메일'),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: password,
              enabled: !busy,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호'),
            ),
            CheckboxListTile(
              value: remember,
              onChanged: busy ? null : (v) => setState(() => remember = v!),
              title: const Text('이메일 저장'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            if (widget.auth.error != null) Text(widget.auth.error!),
            const SizedBox(height: 40),
            FilledButton(
              onPressed: busy || !ready ? null : login,
              child: Text(busy ? '로그인 중…' : '로그인'),
            ),
          ],
        ),
      );
    },
  );
}

class ProfileScreen extends StatelessWidget {
  final AuthViewModel auth;
  const ProfileScreen({super.key, required this.auth});
  @override
  Widget build(BuildContext context) {
    final m = auth.member ?? {};
    final created = DateTime.tryParse(m['createdAt']?.toString() ?? '');
    return Scaffold(
      appBar: AppBar(
        title: const Text('내 프로필'),
        actions: [
          TextButton(onPressed: auth.logout, child: const Text('로그아웃')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          const CircleAvatar(radius: 60, child: Icon(Icons.person, size: 64)),
          const SizedBox(height: 24),
          Text(
            m['nickname']?.toString() ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          if (created != null)
            Text(
              '${created.year}.${created.month.toString().padLeft(2, '0')}.${created.day.toString().padLeft(2, '0')} 가입',
              textAlign: TextAlign.center,
            ),
          Text(m['email']?.toString() ?? '', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Center(
            child: OutlinedButton(
              onPressed: () => context.push('/my/profile/edit'),
              child: const Text('프로필 수정'),
            ),
          ),
          const SizedBox(height: 32),
          Card.outlined(
            child: ListTile(
              title: const Text('내가 등록한 평점'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my/ratings'),
            ),
          ),
          Card.outlined(
            child: ListTile(
              title: const Text('내 즐겨찾기'),
              leading: const Icon(Icons.bookmark_border),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my/favorites'),
            ),
          ),
        ],
      ),
    );
  }
}

class MemberRatingsScreen extends StatefulWidget {
  final AuthViewModel auth;
  final RecordGateway records;
  const MemberRatingsScreen({
    super.key,
    required this.auth,
    required this.records,
  });
  @override
  State<MemberRatingsScreen> createState() => _MemberRatingsScreenState();
}

class _MemberRatingsScreenState extends State<MemberRatingsScreen> {
  List<RatingDto> items = [];
  String? error;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final e = widget.auth.epoch;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = unwrap(
        await widget.auth.publicDio.get(
          '${widget.auth.prefix}/members/${widget.auth.member!['id']}/ratings',
        ),
      );
      final values = data is Map ? data['ratings'] as List : data as List;
      if (mounted && e == widget.auth.epoch) {
        setState(
          () =>
              items = values.map((j) => RatingDto.fromJson(j as Map)).toList(),
        );
      }
    } catch (e2) {
      if (mounted && e == widget.auth.epoch) {
        setState(() => error = apiFailure(e2).message);
      }
    } finally {
      if (mounted && e == widget.auth.epoch) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('내가 등록한 평점')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: TextButton(onPressed: load, child: Text('$error · 다시 시도')),
          )
        : items.isEmpty
        ? const Center(child: Text('아직 등록한 평점이 없습니다.'))
        : ListView(
            children: [
              for (final r in items)
                ListTile(
                  title: Text('영화 #${r.movieId}'),
                  subtitle: Text('★ ${r.score} / 5'),
                  trailing: TextButton(
                    onPressed: () async {
                      final e = widget.auth.epoch;
                      final result = await showDialog<Object>(
                        context: context,
                        barrierDismissible: false,
                        builder: (_) => RatingDialog(
                          current: r,
                          onSubmit: (score, comment, _) async {
                            await widget.records.update(r, score, comment);
                          },
                        ),
                      );
                      if (mounted && e == widget.auth.epoch) {
                        if (result == true) await load();
                        if (result is ApiFailure && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(result.message)),
                          );
                        }
                      }
                    },
                    child: const Text('수정'),
                  ),
                ),
            ],
          ),
  );
}

class ProfileEditScreen extends StatefulWidget {
  final AuthViewModel auth;
  const ProfileEditScreen({super.key, required this.auth});
  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final initial = widget.auth.member?['nickname']?.toString() ?? '';
  late final input = TextEditingController(text: initial);
  bool busy = false;
  String? error;
  Future<void> back() async {
    if (busy) return;
    if (input.text != initial) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('변경 내용을 버릴까요?'),
          content: const Text('저장하지 않은 내용은 사라집니다.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('계속 수정'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('나가기'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) context.go('/profile');
  }

  Future<void> save() async {
    final value = input.text.trim();
    if (value.runes.length < 2 || value.runes.length > 12) {
      setState(() => error = '닉네임은 2~12자로 입력해주세요.');
      return;
    }
    final e = widget.auth.epoch;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final m = Map<String, dynamic>.from(
        unwrap(
          await widget.auth.authDio.patch(
            '${widget.auth.prefix}/members/me',
            data: {'nickname': value},
          ),
        ) as Map,
      );
      if (mounted && e == widget.auth.epoch) {
        widget.auth.member = m;
        context.go('/profile');
      }
    } catch (e2) {
      if (mounted && e == widget.auth.epoch) {
        setState(
          () => error = apiFailure(e2).code == 'MEMBER409_1'
              ? '이미 사용 중인 닉네임입니다.'
              : apiFailure(e2).message,
        );
      }
    } finally {
      if (mounted && e == widget.auth.epoch) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && input.text == initial,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(back());
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('프로필 수정'),
        leading: BackButton(onPressed: back),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          TextFormField(
            initialValue: widget.auth.member?['email']?.toString(),
            enabled: false,
            decoration: const InputDecoration(labelText: '이메일 (변경할 수 없습니다)'),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: input,
            enabled: !busy,
            maxLength: 12,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: '닉네임',
              helperText: '2~12자',
              errorText: error,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? '저장 중…' : '저장'),
          ),
        ],
      ),
    ),
  );
}
