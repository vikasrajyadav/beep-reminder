import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

const accentColor = CupertinoColors.systemIndigo;

/// The status card: a ring that fills up until the next beep, and Start/Stop.
class TimerCard extends StatelessWidget {
  const TimerCard({
    super.key,
    required this.running,
    required this.progress,
    required this.headline,
    required this.caption,
    required this.onToggle,
    this.notice,
  });

  final bool running;

  /// 0 to 1.
  final double progress;
  final String headline;
  final String caption;
  final String? notice;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    Color resolve(Color color) => CupertinoDynamicColor.resolve(color, context);
    final secondary = resolve(CupertinoColors.secondaryLabel);
    final stop = resolve(CupertinoColors.systemRed);

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: resolve(CupertinoColors.secondarySystemGroupedBackground),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 220,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOut,
              builder: (context, value, child) => CustomPaint(
                painter: _RingPainter(
                  value,
                  track: resolve(CupertinoColors.systemFill),
                  fill: resolve(accentColor),
                ),
                child: child,
              ),
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Shrinks instead of overflowing with large system fonts.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          headline,
                          style: TextStyle(
                            color: resolve(CupertinoColors.label),
                            fontSize: 48,
                            fontWeight: FontWeight.w300,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      caption,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: secondary, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (notice != null) ...[
            const SizedBox(height: 14),
            Text(
              notice!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: resolve(CupertinoColors.systemOrange),
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              color: running
                  ? stop.withValues(alpha: 0.14)
                  : resolve(accentColor),
              borderRadius: BorderRadius.circular(14),
              onPressed: onToggle,
              child: Text(
                running ? 'Stop' : 'Start',
                style: TextStyle(
                  color: running ? stop : CupertinoColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress, {required this.track, required this.fill});

  final double progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 8.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (progress <= 0) return;
    paint.color = fill;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.fill != fill;
}

/// An iOS bottom sheet with Cancel and Done around a wheel picker.
/// Returns true when Done is pressed.
Future<bool> showWheelSheet(
  BuildContext context, {
  required String title,
  required Widget picker,
}) async {
  final done = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (context) => Container(
      color: CupertinoDynamicColor.resolve(
        CupertinoColors.secondarySystemGroupedBackground,
        context,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CupertinoButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: CupertinoTheme.of(context)
                        .textTheme
                        .navTitleTextStyle,
                  ),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            SizedBox(height: 216, child: picker),
          ],
        ),
      ),
    ),
  );
  return done ?? false;
}

/// A grouped list section in the iOS Settings style.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.header,
    required this.children,
    this.footer,
  });

  final String header;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: CupertinoDynamicColor.resolve(
        CupertinoColors.secondaryLabel,
        context,
      ),
    );
    return CupertinoListSection.insetGrouped(
      header: Text(header.toUpperCase(), style: style),
      footer: footer == null ? null : Text(footer!, style: style),
      children: children,
    );
  }
}
