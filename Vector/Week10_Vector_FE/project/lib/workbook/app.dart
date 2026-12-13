import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/movie_card.dart';
import '../widgets/movie_poster.dart';
import '../widgets/movielog_button.dart';
import '../theme/app_theme.dart';
import 'core.dart';
import '../screens/about_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class WorkbookApp extends StatefulWidget {
  final int week;
  final AuthViewModel? auth;
  final MemberGateway? api;
  final Catalog? catalog;
  final String initialLocation;
  const WorkbookApp({
    super.key,
    this.week = 9,
    this.auth,
    this.api,
    this.catalog,
    this.initialLocation = '/movies',
  });
  @override
  State<WorkbookApp> createState() => _WorkbookAppState();
}

class _WorkbookAppState extends State<WorkbookApp> {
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
  late final api =
      widget.api ??
      MemberApiService(
        publicDio,
        authDio,
        prefix: widget.week == 8
            ? const String.fromEnvironment(
                'MOVIELOG_API_PREFIX',
                defaultValue: '/v7',
              )
            : const String.fromEnvironment(
                'MOVIELOG_API_PREFIX',
                defaultValue: '/v8',
              ),
      );
  final tmdb = TmdbCatalog(
    dotenv.isInitialized ? (dotenv.env['TMDB_ACCESS_TOKEN'] ?? '') : const String.fromEnvironment('TMDB_READ_ACCESS_TOKEN'),
  );
  late final catalog = widget.catalog ?? tmdb;
  late final favorites = FavoritesViewModel(auth, api, catalog);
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
        return path == '/login' || path == '/signup' ? null : '/login';
      }
      if (path == '/login' ||
          path == '/signup' ||
          path == '/session' ||
          path == '/') {
        return '/movies';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/my/about', builder: (_, _) => const AboutScreen()),
      GoRoute(path: '/', redirect: (_, _) => '/movies'),
      GoRoute(
        path: '/session',
        builder: (_, _) => SessionScreen(auth: auth),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => LoginScreen(auth: auth),
      ),
      GoRoute(
        path: '/signup',
        builder: (_, _) => SignupScreen(auth: auth),
      ),
      GoRoute(
        path: '/my/profile/edit',
        builder: (_, _) => ProfileEditScreen(auth: auth),
      ),
      GoRoute(
        path: '/my/ratings',
        builder: (_, _) => RatingsScreen(auth: auth, api: api),
      ),
      GoRoute(
        path: '/my/favorites',
        builder: (_, _) => FavoritesScreen(model: favorites),
      ),
      GoRoute(
        path: '/movies/search',
        builder: (_, _) => SearchScreen(catalog: catalog),
      ),
      GoRoute(
        path: '/movies/:id',
        builder: (_, state) => DetailScreen(
          key: ValueKey('${auth.generation}:${state.pathParameters['id']}'),
          id: int.tryParse(state.pathParameters['id']!) ?? 0,
          auth: auth,
          api: api,
          catalog: catalog,
          week: widget.week,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            MainScreen(auth: auth, path: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/movies',
            builder: (_, _) =>
                MoviesScreen(catalog: catalog, week: widget.week),
          ),
          GoRoute(path: '/home', redirect: (_, _) => '/movies'),
          GoRoute(
            path: '/profile',
            builder: (_, _) => ProfileScreen(auth: auth, week: widget.week),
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
      unawaited(auth.restore());
    }
  }

  @override
  void dispose() {
    router.dispose();
    favorites.dispose();
    if (widget.auth == null) auth.dispose();
    publicDio.close();
    authDio.close();
    tmdb.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'MovieLog Week ${widget.week}',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routerConfig: router,
  );
}

class MainScreen extends StatefulWidget {
  final AuthViewModel auth;
  final String path;
  final Widget child;
  const MainScreen({
    super.key,
    required this.auth,
    required this.path,
    required this.child,
  });
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.auth.loadMember());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: widget.child,
    bottomNavigationBar: NavigationBar(
      selectedIndex: widget.path == '/profile' ? 1 : 0,
      onDestinationSelected: (i) => context.go(i == 0 ? '/movies' : '/profile'),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.movie_outlined), label: '영화'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: '마이'),
      ],
    ),
  );
}

void notice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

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
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: auth.restore,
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
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.auth.consumeExpiry()) {
        notice(context, '세션이 만료되었습니다. 다시 로그인해주세요.');
      }
    });
  }

  Future<void> _load() async {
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
      notice(context, '이메일과 비밀번호를 확인해주세요.');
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
              key: const Key('email'),
              controller: email,
              enabled: ready && !busy,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: '이메일'),
            ),
            const SizedBox(height: 24),
            TextField(
              key: const Key('password'),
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
            TextButton(
              onPressed: busy ? null : () => context.push('/signup'),
              child: const Text('계정이 없나요? 회원가입'),
            ),
          ],
        ),
      );
    },
  );
}

class SignupScreen extends StatefulWidget {
  final AuthViewModel auth;
  const SignupScreen({super.key, required this.auth});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  bool busy = false;
  String? error;
  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.auth.publicDio.post(
        '${widget.auth.prefix}/members',
        data: {
          'nickname': name.text.trim(),
          'email': email.text.trim(),
          'password': password.text,
        },
      );
      if (mounted) {
        context.go('/login');
        notice(context, '회원가입이 완료되었습니다.');
      }
    } catch (e) {
      if (mounted) setState(() => error = apiError(e).message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('회원가입')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        TextField(
          controller: name,
          decoration: const InputDecoration(labelText: '닉네임'),
        ),
        TextField(
          controller: email,
          decoration: const InputDecoration(labelText: '이메일'),
        ),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: '비밀번호'),
        ),
        if (error != null) Text(error!),
        FilledButton(onPressed: busy ? null : save, child: const Text('가입하기')),
      ],
    ),
  );
}

class ProfileScreen extends StatelessWidget {
  final AuthViewModel auth;
  final int week;
  const ProfileScreen({super.key, required this.auth, required this.week});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: auth,
    builder: (context, _) {
      final m = auth.member ?? {},
          created = DateTime.tryParse(m['createdAt']?.toString() ?? '');
      return Scaffold(
        appBar: AppBar(
          title: const Text('내 프로필'),
          actions: [
            IconButton(tooltip: '앱 정보', icon: const Icon(Icons.info_outline), onPressed: () => context.push('/my/about')),
            TextButton(onPressed: auth.logout, child: const Text('로그아웃')),
          ],
        ),
        body:
            auth.memberStatus == MemberStatus.loading ||
                auth.memberStatus == MemberStatus.idle
            ? const Center(child: CircularProgressIndicator())
            : auth.memberStatus == MemberStatus.error
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('내 정보를 불러오지 못했어요.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: auth.loadMember,
                      child: const Text('다시 시도'),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 24),
                  const Center(
                    child: CircleAvatar(
                      radius: 64,
                      backgroundImage: AssetImage(
                        'assets/images/profile/profile_movielog.jpg',
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    m['nickname']?.toString() ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (created != null)
                    Text(
                      '${created.year}.${created.month.toString().padLeft(2, '0')}.${created.day.toString().padLeft(2, '0')} 가입',
                      textAlign: TextAlign.center,
                    ),
                  Text(
                    m['email']?.toString() ?? '',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: OutlinedButton(
                      onPressed: () => context.push('/my/profile/edit'),
                      child: const Text('프로필 수정'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card.outlined(
                    child: ListTile(
                      title: const Text('내가 등록한 평점'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/my/ratings'),
                    ),
                  ),
                  if (week >= 9)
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
    },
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
    final g = widget.auth.generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.auth.updateNickname(input.text);
      if (mounted && g == widget.auth.generation) {
        context.go('/profile');
        notice(context, '닉네임을 수정했습니다.');
      }
    } catch (e) {
      if (mounted && g == widget.auth.generation) {
        setState(
          () => error = apiError(e).code == 'MEMBER409_1'
              ? '이미 사용 중인 닉네임입니다.'
              : apiError(e).message,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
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
            key: const Key('nickname'),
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

class MoviesScreen extends StatefulWidget {
  final Catalog catalog;
  final int week;
  const MoviesScreen({super.key, required this.catalog, required this.week});
  @override
  State<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends State<MoviesScreen> {
  late final model = PagedMoviesViewModel(widget.catalog);
  final scroll = ScrollController();
  bool infinite = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(_scrolled);
    unawaited(model.reset());
  }

  void _scrolled() {
    if (infinite &&
        scroll.hasClients &&
        scroll.position.extentAfter < 240 &&
        model.nextError == null) {
      unawaited(model.next());
    }
  }

  @override
  void dispose() {
    scroll.removeListener(_scrolled);
    scroll.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('영화 목록'),
        actions: [
          if (widget.week >= 9)
            IconButton(
              tooltip: '검색',
              onPressed: () => context.push('/movies/search'),
              icon: const Icon(Icons.search),
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final g in const <int?, String>{
                  null: '전체',
                  18: '드라마',
                  10749: '로맨스',
                  28: '액션',
                  878: 'SF',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(g.value),
                      selected: model.genre == g.key,
                      onSelected: (_) {
                        if (scroll.hasClients) scroll.jumpTo(0);
                        unawaited(model.reset(genre: g.key));
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (widget.week >= 9)
            SwitchListTile(
              dense: true,
              title: const Text('무한 스크롤'),
              subtitle: const Text('끄면 더 보기 버튼으로 불러와요'),
              value: infinite,
              onChanged: (v) {
                setState(() => infinite = v);
                if (v) _scrolled();
              },
            ),
          Expanded(
            child: MoviePagesBody(
              model: model,
              scroll: scroll,
              infinite: infinite,
            ),
          ),
        ],
      ),
    ),
  );
}

class MoviePagesBody extends StatelessWidget {
  final PagedMoviesViewModel model;
  final ScrollController? scroll;
  final bool infinite;
  const MoviePagesBody({
    super.key,
    required this.model,
    this.scroll,
    this.infinite = false,
  });
  @override
  Widget build(BuildContext context) {
    if (model.loadingFirst) {
      return const Center(child: CircularProgressIndicator());
    }
    if (model.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(model.error!),
            TextButton(onPressed: model.retry, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    if (!model.started) return const Center(child: Text('검색어를 입력하고 검색해주세요.'));
    if (model.items.isEmpty) return const Center(child: Text('검색 결과가 없습니다.'));
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate((context, i) {
              final m = model.items[i];
              return MovieCard(
                movie: m,
                onTap: () => context.push('/movies/${m.id}'),
              );
            }, childCount: model.items.length),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 20,
              childAspectRatio: 0.53,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (model.nextError != null) Text(model.nextError!),
                if (model.loadingNext) const CircularProgressIndicator(),
                if (model.hasMore &&
                    !model.loadingNext &&
                    (!infinite || model.nextError != null))
                  FilledButton(
                    onPressed: model.next,
                    child: Text(
                      model.nextError == null ? '더 보기' : '다음 페이지 다시 시도',
                    ),
                  ),
                if (!model.hasMore) const Text('마지막 영화까지 확인했어요.'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SearchScreen extends StatefulWidget {
  final Catalog catalog;
  const SearchScreen({super.key, required this.catalog});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final model = PagedMoviesViewModel(widget.catalog);
  final input = TextEditingController();
  Timer? timer;
  bool auto = false;
  void submit() {
    timer?.cancel();
    final query = input.text.trim();
    unawaited(model.reset(query: query, fetch: query.isNotEmpty));
  }

  void changed(String value) {
    timer?.cancel();
    if (!auto) return;
    unawaited(model.reset(query: value.trim(), fetch: false));
    timer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) submit();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('영화 검색')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            key: const Key('search'),
            controller: input,
            textInputAction: TextInputAction.search,
            onChanged: changed,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: '영화 제목',
              suffixIcon: IconButton(
                onPressed: submit,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        SwitchListTile(
          dense: true,
          title: const Text('입력하면 자동 검색'),
          subtitle: const Text('입력을 멈춘 뒤 0.5초 후 검색'),
          value: auto,
          onChanged: (v) {
            timer?.cancel();
            setState(() => auto = v);
            if (v) changed(input.text);
          },
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: model,
            builder: (_, _) => MoviePagesBody(model: model),
          ),
        ),
      ],
    ),
  );
}

class FavoritesScreen extends StatefulWidget {
  final FavoritesViewModel model;
  const FavoritesScreen({super.key, required this.model});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(widget.model.load);
  }

  Future<void> open(int id) async {
    await context.push('/movies/$id');
    if (mounted) await widget.model.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final m = widget.model;
      return Scaffold(
        appBar: AppBar(
          title: const Text('내 즐겨찾기'),
          actions: [
            IconButton(onPressed: m.load, icon: const Icon(Icons.refresh)),
          ],
        ),
        body: m.loading
            ? const Center(child: CircularProgressIndicator())
            : m.error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('즐겨찾기를 불러오지 못했어요.'),
                    Text(m.error!),
                    FilledButton(onPressed: m.load, child: const Text('다시 시도')),
                  ],
                ),
              )
            : m.items.isEmpty
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_border, size: 64),
                    SizedBox(height: 16),
                    Text('아직 즐겨찾기한 영화가 없어요.'),
                  ],
                ),
              )
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: m.items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 20,
                  childAspectRatio: 0.53,
                ),
                itemBuilder: (context, i) {
                  final item = m.items[i];
                  return item.movie != null
                      ? MovieCard(
                          movie: item.movie!,
                          onTap: () => unawaited(open(item.id)),
                        )
                      : Card.outlined(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.broken_image_outlined,
                                  size: 44,
                                ),
                                Text('영화 #${item.id}'),
                                const Text(
                                  '영화 정보를 불러오지 못했어요.',
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: m.retrying.contains(item.id)
                                      ? null
                                      : () => m.retryMovie(item.id),
                                  child: const Text('이 영화 다시 시도'),
                                ),
                              ],
                            ),
                          ),
                        );
                },
              ),
      );
    },
  );
}

class RatingDialog extends StatefulWidget {
  final bool showAddToFavorite;
  final RatingDto? current;
  final Future<void> Function(int, String?, bool) onSubmit;
  const RatingDialog({
    super.key,
    this.showAddToFavorite = false,
    this.current,
    required this.onSubmit,
  });
  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  late int score = widget.current?.score ?? 0;
  late final comment = TextEditingController(
    text: widget.current?.comment ?? '',
  );
  bool add = false, busy = false;
  String? error;
  Future<void> save() async {
    if (busy || score < 1) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onSubmit(
        score,
        comment.text,
        widget.showAddToFavorite && add,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final failure = apiError(e);
      if (const {
        'RATING409_1',
        'FAVORITE409_1',
        'FAVORIT409_1',
        'MEMBER404_1',
      }.contains(failure.code)) {
        Navigator.pop(context, failure);
      } else {
        setState(() => error = failure.message);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(widget.current == null ? '평점을 남겨주세요' : '평점 수정'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: '$i점',
                      onPressed: busy ? null : () => setState(() => score = i),
                      icon: Icon(
                        i <= score ? Icons.star : Icons.star_border,
                        size: 32,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('comment'),
              controller: comment,
              enabled: !busy,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(labelText: '코멘트 (선택, 최대 500자)'),
            ),
            if (widget.showAddToFavorite)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('즐겨찾기에도 추가'),
                value: add,
                onChanged: busy ? null : (v) => setState(() => add = v!),
              ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        MovieLogButton(
          label: '확인',
          loading: busy,
          onPressed: score < 1 ? null : save,
        ),
      ],
    ),
  );
}

class DetailScreen extends StatefulWidget {
  final int id, week;
  final AuthViewModel auth;
  final MemberGateway api;
  final Catalog catalog;
  const DetailScreen({
    super.key,
    required this.id,
    required this.week,
    required this.auth,
    required this.api,
    required this.catalog,
  });
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  dynamic movie;
  RatingDto? rating;
  bool loading = true, favorite = false, toggling = false;
  String? error, favoriteError;
  bool valid(int g) =>
      mounted &&
      g == widget.auth.generation &&
      widget.auth.status == AuthStatus.loggedIn;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final g = widget.auth.generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final m = await widget.catalog.movie(widget.id);
      if (!valid(g)) return;
      movie = m;
      if (widget.week >= 9) await refresh();
    } catch (e) {
      if (valid(g)) setState(() => error = '영화 상세를 불러오지 못했어요.');
    } finally {
      if (valid(g)) setState(() => loading = false);
    }
  }

  Future<void> refresh() async {
    final g = widget.auth.generation;
    try {
      final value = await widget.api.isFavorite(widget.id);
      if (valid(g)) {
        setState(() {
          favorite = value;
          favoriteError = null;
        });
      }
    } catch (e) {
      if (valid(g)) setState(() => favoriteError = apiError(e).message);
    }
  }

  Future<void> toggle() async {
    if (toggling) return;
    final g = widget.auth.generation;
    setState(() => toggling = true);
    try {
      if (favorite) {
        await widget.api.removeFavorite(widget.id);
      } else {
        await widget.api.addFavorite(widget.id);
      }
      if (valid(g)) await refresh();
    } catch (e) {
      if (mounted && valid(g)) notice(context, apiError(e).message);
    } finally {
      if (valid(g)) setState(() => toggling = false);
    }
  }

  Future<void> rate() async {
    final g = widget.auth.generation;
    final saved = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        current: rating,
        showAddToFavorite: widget.week >= 9 && !favorite && rating == null,
        onSubmit: (score, comment, add) async {
          final value = rating == null
              ? await widget.api.saveRating(
                  widget.id,
                  score,
                  comment,
                  alreadyFavorite: favorite,
                  addToFavorites: add,
                  combined: widget.week >= 9,
                )
              : await widget.api.updateRating(rating!, score, comment);
          if (valid(g)) setState(() => rating = value);
        },
      ),
    );
    if (!mounted || !valid(g)) return;
    if (saved is ApiError) notice(context, saved.message);
    if (saved == true) {
      notice(context, '평점을 저장했습니다.');
      if (widget.week >= 9) await refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('영화 상세')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: TextButton(onPressed: load, child: Text('$error 다시 시도')),
          )
        : ListView(
            padding: const EdgeInsets.all(24),
            children: [
              SizedBox(
                height: 320,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: MoviePoster(source: movie.image as String),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                movie.title as String,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(movie.metadata as String),
              const SizedBox(height: 16),
              Text(movie.synopsis as String),
              const SizedBox(height: 24),
              if (rating != null) Text('내 평점: ${rating!.score} / 5'),
              if (favoriteError != null)
                Column(
                  children: [
                    Text(favoriteError!),
                    TextButton(
                      onPressed: refresh,
                      child: const Text('즐겨찾기 상태 다시 시도'),
                    ),
                  ],
                ),
              if (widget.week >= 9)
                OutlinedButton.icon(
                  onPressed: toggling || favoriteError != null ? null : toggle,
                  icon: Icon(favorite ? Icons.bookmark : Icons.bookmark_border),
                  label: Text(
                    toggling
                        ? '처리 중…'
                        : favorite
                        ? '즐겨찾기 해제'
                        : '즐겨찾기 추가',
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: favoriteError != null ? null : rate,
                child: Text(rating == null ? '평점 남기기' : '평점 수정'),
              ),
            ],
          ),
  );
}

class RatingsScreen extends StatefulWidget {
  final AuthViewModel auth;
  final MemberGateway api;
  const RatingsScreen({super.key, required this.auth, required this.api});
  @override
  State<RatingsScreen> createState() => _RatingsScreenState();
}

class _RatingsScreenState extends State<RatingsScreen> {
  List<RatingDto> items = [];
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final g = widget.auth.generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (widget.auth.member == null) await widget.auth.loadMember();
      if (!mounted || g != widget.auth.generation) return;
      final list = await widget.api.ratings(widget.auth.member!['id'] as int);
      if (mounted && g == widget.auth.generation) setState(() => items = list);
    } catch (e) {
      if (mounted && g == widget.auth.generation) {
        setState(() => error = apiError(e).message);
      }
    } finally {
      if (mounted && g == widget.auth.generation) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> edit(RatingDto r) async {
    final g = widget.auth.generation;
    RatingDto? updated;
    final saved = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        current: r,
        onSubmit: (score, comment, _) async {
          updated = await widget.api.updateRating(r, score, comment);
        },
      ),
    );
    if (!mounted || g != widget.auth.generation) return;
    if (saved == true && updated != null) {
      setState(
        () => items = [
          for (final item in items) item.id == r.id ? updated! : item,
        ],
      );
    }
    if (saved is ApiError) notice(context, saved.message);
  }

  Future<void> remove(RatingDto r) async {
    final g = widget.auth.generation;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('평점 삭제'),
        content: const Text('이 평점을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || g != widget.auth.generation) return;
    try {
      await widget.api.deleteRating(r.id);
      if (mounted && g == widget.auth.generation) {
        setState(() => items.removeWhere((e) => e.id == r.id));
      }
    } catch (e) {
      if (mounted && g == widget.auth.generation) {
        notice(context, apiError(e).message);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('내가 등록한 평점'),
      actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(
            child: TextButton(onPressed: load, child: Text('$error 다시 시도')),
          )
        : items.isEmpty
        ? const Center(child: Text('아직 등록한 평점이 없습니다.'))
        : ListView(
            children: [
              for (final r in items)
                Card.outlined(
                  child: ListTile(
                    title: Text('영화 #${r.movieId}'),
                    subtitle: Text('★ ${r.score} / 5\n${r.comment ?? ''}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => edit(r),
                          child: const Text('수정'),
                        ),
                        TextButton(
                          onPressed: () => remove(r),
                          child: const Text('삭제'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}
