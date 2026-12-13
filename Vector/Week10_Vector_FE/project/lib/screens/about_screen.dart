import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_text_styles.dart';
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('앱 정보')),
    body: ListView(padding: const EdgeInsets.all(32), children: [
      const SizedBox(height: 40),
      Image.asset('assets/icon/app_icon.png', height: 120),
      const SizedBox(height: 24),
      const Center(child: Text('MovieLog', style: AppTextStyles.title)),
      const SizedBox(height: 12),
      FutureBuilder<PackageInfo>(future: PackageInfo.fromPlatform(), builder: (context, snapshot) => Center(child: Text(
        snapshot.hasData ? '${snapshot.data!.version}+${snapshot.data!.buildNumber}' : snapshot.hasError ? '버전 정보를 불러오지 못했습니다' : '버전 확인 중', style: AppTextStyles.body))),
      const SizedBox(height: 64),
      SvgPicture.asset('assets/logos/tmdb.svg', height: 40),
      const SizedBox(height: 24),
      const Text('This product uses the TMDB API but is not endorsed or certified by TMDB.', style: AppTextStyles.body, textAlign: TextAlign.center),
    ]),
  );
}
