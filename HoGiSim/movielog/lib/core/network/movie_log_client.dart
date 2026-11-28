import 'package:dio/dio.dart';

const movieLogOrigin = 'https://workbook.devnoco.com';

Dio createMovieLogClient() => Dio(
  BaseOptions(
    baseUrl: movieLogOrigin,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
  ),
);
