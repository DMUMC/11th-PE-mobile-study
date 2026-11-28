import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/movielog_button.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const Spacer(),
              Image.asset(
                'assets/logos/movielog_logo.png',
                width: 82,
                height: 82,
              ),
              const SizedBox(height: 36),
              const Text(
                '영화의 순간을\n기록하세요',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 34,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '보고 싶은 영화부터 나만의 평점까지\n한곳에서 관리해요',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 16,
                ),
              ),
              const Spacer(),
              if (auth.status == AuthStatus.checkFailed) ...[
                Text(auth.message!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                MovieLogButton(
                  key: const Key('restoreRetryButton'),
                  label: '다시 시도',
                  width: double.infinity,
                  onPressed: auth.restoreSession,
                ),
                if (auth.canStartOver)
                  TextButton(
                    onPressed: auth.logout,
                    child: const Text('다시 로그인'),
                  ),
              ] else
                const CircularProgressIndicator(semanticsLabel: '로그인 상태 확인 중'),
            ],
          ),
        ),
      ),
    );
  }
}
