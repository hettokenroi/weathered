import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/zoom_route.dart';
import 'home_screen.dart';

/// Xem thử thời tiết một nơi trước khi thêm vào danh sách.
class PreviewScreen extends ConsumerWidget {
  const PreviewScreen({super.key, required this.place});
  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final saved = user.places.indexOf(place);

    void open(int index) {
      ref.read(selectedPageProvider.notifier).state =
          index + (user.useLocation ? 1 : 0);
      // Màn này trượt xuống là lộ ra trang chính, danh sách không cần phóng.
      ref.read(homeZoomProvider).skip = true;
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          PlacePage(place: place, topInset: 44, bottomInset: 24, onList: null),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 14,
            right: 14,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextAction(
                  tr('Hủy', 'Cancel'),
                  color: AppColors.textPrimary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                TextAction(
                  saved < 0 ? tr('Thêm', 'Add') : tr('Mở', 'Open'),
                  bold: true,
                  color: AppColors.textPrimary,
                  onPressed: () {
                    if (saved >= 0) return open(saved);
                    ref.read(userProvider.notifier).addPlace(place);
                    open(user.places.length);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
