Future<List<R>> mapBounded<T, R>(
  List<T> items,
  Future<R> Function(T) load, {
  int concurrency = 4,
}) async {
  if (concurrency < 1) throw ArgumentError.value(concurrency, 'concurrency');
  final results = <int, R>{};
  var next = 0;
  await Future.wait(
    List.generate(concurrency < items.length ? concurrency : items.length, (
      _,
    ) async {
      while (next < items.length) {
        final index = next++;
        results[index] = await load(items[index]);
      }
    }),
  );
  return List.generate(items.length, (index) => results[index] as R);
}
