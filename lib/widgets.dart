import 'package:cupertino_ui/cupertino_ui.dart';

const accentColor = CupertinoColors.systemIndigo;

/// The status card: what happens next, and Start/Stop. Static: it only
/// changes when the settings change or a beep happens.
class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.running,
    required this.headline,
    required this.caption,
    required this.onToggle,
    this.notice,
  });

  final bool running;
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
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        color: resolve(CupertinoColors.secondarySystemGroupedBackground),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(
            running ? CupertinoIcons.bell_fill : CupertinoIcons.bell_slash,
            size: 44,
            color: running ? resolve(accentColor) : secondary,
          ),
          const SizedBox(height: 12),
          // Shrinks instead of overflowing with large system fonts.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              headline,
              style: TextStyle(
                color: resolve(CupertinoColors.label),
                fontSize: 44,
                fontWeight: FontWeight.w300,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            textAlign: TextAlign.center,
            style: TextStyle(color: secondary, fontSize: 15),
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
