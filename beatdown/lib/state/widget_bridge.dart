import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// App Group shared with the home screen widget extension. It must match the
/// group added to both targets in Xcode (see WIDGET.md).
const widgetAppGroup = 'group.com.beatdown.app';
const widgetName = 'BeatdownWidget';

/// Pushes the numbers the home screen widget shows. Does nothing (quietly)
/// until the widget extension and App Group exist.
Future<void> pushWidgetData({
  required String genre,
  required int rank,
  required int rp,
  required String tier,
  required int streak,
  required String record,
}) async {
  try {
    await HomeWidget.setAppGroupId(widgetAppGroup);
    await HomeWidget.saveWidgetData<String>('genre', genre);
    await HomeWidget.saveWidgetData<int>('rank', rank);
    await HomeWidget.saveWidgetData<int>('rp', rp);
    await HomeWidget.saveWidgetData<String>('tier', tier);
    await HomeWidget.saveWidgetData<int>('streak', streak);
    await HomeWidget.saveWidgetData<String>('record', record);
    await HomeWidget.updateWidget(iOSName: widgetName);
  } catch (e) {
    debugPrint('Widget update skipped: $e');
  }
}
