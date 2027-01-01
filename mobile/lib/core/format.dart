String _two(int n) => n.toString().padLeft(2, '0');

String formatTime(DateTime time) {
  final t = time.toLocal();
  return '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
}
