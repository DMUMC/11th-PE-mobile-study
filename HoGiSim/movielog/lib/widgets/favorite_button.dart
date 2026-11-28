import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../view_models/favorite_detail_view_model.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<FavoriteDetailViewModel>();
    final selected = model.isFavorite;
    return IconButton(
      key: const Key('favoriteButton'),
      tooltip: selected == null
          ? '즐겨찾기 상태 다시 확인'
          : selected
          ? '즐겨찾기 해제'
          : '즐겨찾기에 추가',
      onPressed: model.isBusy
          ? null
          : () async {
              final message = await model.toggle();
              if (context.mounted &&
                  message != null &&
                  ModalRoute.of(context)?.isCurrent == true) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(message)));
              }
            },
      icon: model.isBusy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: '즐겨찾기 확인 중',
              ),
            )
          : Icon(selected == true ? Icons.bookmark : Icons.bookmark_border),
    );
  }
}
