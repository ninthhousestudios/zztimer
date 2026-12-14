/// "0:05", "5:10", "1:30:00". Rounds up to whole seconds, so a countdown
/// shows 0:00 only at the boundary itself.
String formatRemaining(Duration d) {
  final total = (d.inMilliseconds + 999) ~/ 1000;
  final hours = total ~/ 3600;
  final minutes = total ~/ 60 % 60;
  final seconds = _pad(total % 60);
  return hours > 0 ? '$hours:${_pad(minutes)}:$seconds' : '$minutes:$seconds';
}

String _pad(int n) => n.toString().padLeft(2, '0');
