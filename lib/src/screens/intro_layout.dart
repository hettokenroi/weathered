import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/icons.dart';
import '../widgets/sky.dart';

/// Khung của màn xin quyền vị trí và màn đăng nhập.
class IntroLayout extends StatelessWidget {
  const IntroLayout({
    super.key,
    required this.look,
    required this.art,
    required this.title,
    required this.text,
    required this.actions,
    this.topBar,
  });

  final SkyLook look;
  final WeatherArt art;
  final String title;
  final String text;
  final List<Widget> actions;
  final Widget? topBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        SkyBackground(SkyScene(look)),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 440,
                      minHeight: box.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 8, 32, 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            children: [
                              SizedBox(
                                height: 44,
                                width: double.infinity,
                                child: topBar,
                              ),
                              SizedBox(height: box.maxHeight * 0.06),
                              WeatherIcon(art, size: 104),
                              const SizedBox(height: 34),
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: AppText.title,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                text,
                                textAlign: TextAlign.center,
                                style: AppText.body,
                              ),
                              const SizedBox(height: 32),
                            ],
                          ),
                          Column(spacing: 12, children: actions),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
