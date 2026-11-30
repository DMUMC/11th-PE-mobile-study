import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/member_info.dart';
import '../theme/app_colors.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/movielog_button.dart';

class MyScreen extends StatelessWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('내 프로필', style: TextStyle(color: AppColors.primary)),
        actions: [
          TextButton(
            key: const Key('logoutButton'),
            onPressed: auth.logout,
            child: const Text('로그아웃'),
          ),
        ],
      ),
      body: switch (auth.memberStatus) {
        MemberLoadStatus.idle || MemberLoadStatus.loading => const Center(
          child: CircularProgressIndicator(),
        ),
        MemberLoadStatus.error => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  auth.memberError ?? '내 정보를 불러오지 못했습니다.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                MovieLogButton(label: '다시 시도', onPressed: auth.loadMember),
              ],
            ),
          ),
        ),
        MemberLoadStatus.success => ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
          children: [
            _ProfileSummary(member: auth.member!),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('내가 등록한 평점'),
              subtitle: const Text('현재 로그인 세션에서 등록한 평점'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my/ratings'),
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_border),
              title: const Text('내 즐겨찾기'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my/favorites'),
            ),
          ],
        ),
      },
    );
  }
}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({required this.member});
  final MemberInfo member;

  @override
  Widget build(BuildContext context) {
    final date = member.createdAt.toLocal();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return Column(
      children: [
        const CircleAvatar(
          radius: 50,
          backgroundColor: AppColors.primaryContainer,
          backgroundImage: AssetImage(
            'assets/images/profile/profile_movielog.jpg',
          ),
        ),
        const SizedBox(height: 14),
        Text(member.nickname, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text('${date.year}.$month.$day 가입'),
        const SizedBox(height: 4),
        Text(member.email, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => context.push('/my/profile/edit'),
          child: const Text('프로필 수정'),
        ),
      ],
    );
  }
}
