/// Charts that move like the rest of the app: marks have mass, bend when the
/// data change, and answer a finger.
///
/// | To show | Use |
/// |---|---|
/// | one thing over time | `LineChart` |
/// | amounts side by side | `BarChart` |
/// | how a whole splits, over time | `StackedBars` |
/// | how one whole splits | `SegmentedBar` |
/// | a trend inside a tile | `Sparkline` |
/// | the busy hours of a week | `HourHeatmap` |
/// | the active days of some months | `CalendarHeat` |
/// | balance between a few things | `RadarChart` |
/// | amounts against their limits | `MeterList` |
///
/// Every chart plays its entrance when it scrolls into view, fits its width and
/// the text size, and has words for when there is no data. On the dark floor,
/// pass `onFloor: true`. Give each one a `semanticLabel` that says what it is
/// about: the numbers are added for you.
///
/// Charts take taps. Inside something that can be tapped as a whole, wrap them
/// in an `IgnorePointer`.
library;

export 'bar_chart.dart';
export 'calendar_heat.dart';
export 'chart_legend.dart';
export 'chart_scale.dart' show ChartFormat;
export 'hour_heatmap.dart';
export 'line_chart.dart';
export 'meter_list.dart';
export 'radar_chart.dart';
export 'segmented_bar.dart';
export 'sparkline.dart';
export 'stacked_bars.dart';
