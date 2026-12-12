import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'genre_widgets.dart';

/// Hands a PNG and a caption to the system share sheet. Swapped in tests.
final shareImageProvider = Provider<Future<void> Function(Uint8List png, String text)>((ref) {
  return (png, text) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/beatdown_result.png');
    await file.writeAsBytes(png, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: text,
      ),
    );
  };
});

/// What goes on a result card.
class ShareCardData {
  const ShareCardData({
    required this.winner,
    required this.loser,
    required this.scoreLine,
    required this.trackLine,
    this.footnote,
  });
  final String winner;
  final String loser;
  final String scoreLine;
  final String trackLine;
  final String? footnote;

  String get caption => '$winner took it $scoreLine over $loser on Beatdown.';
}

/// Shows the themed result card with a Share button underneath.
Future<void> showShareCard(BuildContext context, ShareCardData data) {
  final boundary = GlobalKey();
  return showDialog<void>(
    context: context,
    barrierColor: GenreTheme.of(context).colors.bg.withValues(alpha: 0.94),
    builder: (dialogContext) => Consumer(
      builder: (dialogContext, ref, _) {
        final t = dialogContext.gt;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RepaintBoundary(
                  key: boundary,
                  child: ResultShareCard(data: data),
                ),
                const SizedBox(height: 14),
                GenreButton(
                  label: 'Share',
                  icon: BdIcons.share,
                  expand: true,
                  big: true,
                  onPressed: () async {
                    final png = await _capture(boundary);
                    if (png == null) {
                      if (dialogContext.mounted) showToast(dialogContext, 'Could not make the image.');
                      return;
                    }
                    try {
                      await ref.read(shareImageProvider)(png, data.caption);
                    } catch (_) {
                      if (dialogContext.mounted) showToast(dialogContext, 'Sharing is not available here.');
                    }
                  },
                ),
                const SizedBox(height: 10),
                GenreButton(
                  label: 'Close',
                  kind: ButtonKind.secondary,
                  expand: true,
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
                SizedBox(height: t.radius.clamp(0, 4)),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<Uint8List?> _capture(GlobalKey key) async {
  try {
    final obj = key.currentContext?.findRenderObject();
    if (obj is! RenderRepaintBoundary) return null;
    final image = await obj.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// The picture that gets shared: winner, score and track in the genre's look.
class ResultShareCard extends StatelessWidget {
  const ResultShareCard({super.key, required this.data});
  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final t = context.gt;
    final c = t.colors;
    return Container(
      color: c.bg,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BdIcon(BdIcons.mic, size: 22, color: c.accent),
              const SizedBox(width: 8),
              Text('BEATDOWN', style: t.label(16, color: c.text)),
              const Spacer(),
              Text(t.vocab('venue').toUpperCase(), style: t.label(11, color: c.textMuted)),
            ],
          ),
          const SizedBox(height: 22),
          BdIcon(BdIcons.crown, size: 34, color: c.accent),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(data.winner.toUpperCase(), maxLines: 1, style: t.headline(40, color: c.accentText)),
          ),
          const SizedBox(height: 4),
          Text(t.vocab('winner'), style: t.tagline(18)),
          const SizedBox(height: 18),
          Container(height: 2, color: c.accent),
          const SizedBox(height: 14),
          Text('${data.scoreLine}  over  ${data.loser}', style: t.label(17, color: c.text)),
          const SizedBox(height: 6),
          Text(data.trackLine, style: t.body(14, color: c.textMuted)),
          if (data.footnote != null) ...[
            const SizedBox(height: 6),
            Text(data.footnote!, style: t.body(14, color: c.accentText, bold: true)),
          ],
        ],
      ),
    );
  }
}
