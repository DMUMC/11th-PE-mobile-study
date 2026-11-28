import 'package:dio/dio.dart';

import '../../data/models/common_response.dart';

String? apiErrorCode(Object error) => CommonResponse.errorFrom(error)?.code;
String? apiErrorMessage(Object error) =>
    CommonResponse.errorFrom(error)?.message;

bool isSessionError(Object error) =>
    error is DioException &&
    error.response?.statusCode == 401 &&
    switch (apiErrorCode(error)) {
      'AUTH401_2' || 'AUTH401_3' || 'AUTH401_4' => true,
      _ => false,
    };
