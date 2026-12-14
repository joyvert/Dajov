abstract final class DurationFormatter {
  static String format(Duration duration) {
    final Duration safeDuration =
        duration.isNegative ? Duration.zero : duration;
    final int hours = safeDuration.inHours;
    final int minutes = safeDuration.inMinutes.remainder(60);
    final int seconds = safeDuration.inSeconds.remainder(60);

    final String paddedSeconds = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final String paddedMinutes = minutes.toString().padLeft(2, '0');
      return '$hours:$paddedMinutes:$paddedSeconds';
    }
    return '$minutes:$paddedSeconds';
  }
}
