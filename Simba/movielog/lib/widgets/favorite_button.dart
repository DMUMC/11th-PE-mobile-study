import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../view_models/favorite_detail_view_model.dart';

/// 영화 상세 제목 오른쪽의 북마크 버튼.
/// 요청 중에는 북마크 자리에만 인디케이터를 보여주고, 결과는 Snackbar로 안내한다.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  Future<void> _toggle(BuildContext context, FavoriteDetailViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    await vm.toggle();
    if (!context.mounted || vm.isDisposed) return;
    final message =
        vm.errorMessage ?? (vm.isFavorite ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.');
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoriteDetailViewModel>(
      builder: (context, vm, _) {
        final busy = vm.isLoading || vm.isSaving;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 56,
              height: 48,
              child: busy
                  ? const Center(
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.violet,
                        ),
                      ),
                    )
                  // 첫 여부 조회에 실패하면 같은 자리에 "다시 확인" 버튼을 둔다.
                  : !vm.hasLoadedStatus
                  ? IconButton(
                      tooltip: '즐겨찾기 여부 다시 확인',
                      color: AppColors.violet,
                      onPressed: vm.load,
                      icon: const Icon(Icons.refresh),
                    )
                  : IconButton(
                      tooltip: vm.isFavorite ? '즐겨찾기 해제' : '즐겨찾기 추가',
                      color: AppColors.violet,
                      iconSize: 30,
                      onPressed: () => _toggle(context, vm),
                      icon: Icon(
                        vm.isFavorite ? Icons.bookmark : Icons.bookmark_border,
                      ),
                    ),
            ),
            Text(
              !vm.hasLoadedStatus && !busy ? '다시 확인' : '즐겨찾기',
              style: const TextStyle(fontSize: 12, color: AppColors.gray),
            ),
          ],
        );
      },
    );
  }
}
