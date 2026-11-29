import 'dart:async';

import 'package:flutter/material.dart';

import 'movie_list_screen.dart';
import 'movie_page.dart';
import 'paged_movies_view_model.dart';

class MovieSearchScreen extends StatefulWidget {
  final PagedMovieService service;
  const MovieSearchScreen({super.key, required this.service});
  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  late final model = PagedMoviesViewModel(widget.service);
  final input = TextEditingController();
  Timer? debounce;
  bool automatic = false;
  void submit() {
    debounce?.cancel();
    final query = input.text.trim();
    unawaited(model.reset(query: query, fetch: query.isNotEmpty));
  }

  void changed(String value) {
    debounce?.cancel();
    if (!automatic) return;
    // Invalidate old in-flight requests immediately, even while waiting for debounce.
    unawaited(model.reset(query: value.trim(), fetch: false));
    debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) submit();
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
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
            key: const Key('movie-search-input'),
            controller: input,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => submit(),
            onChanged: changed,
            decoration: InputDecoration(
              labelText: '영화 제목',
              hintText: '예: 인터스텔라',
              suffixIcon: IconButton(
                tooltip: '검색',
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
          value: automatic,
          onChanged: (v) {
            debounce?.cancel();
            setState(() => automatic = v);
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
