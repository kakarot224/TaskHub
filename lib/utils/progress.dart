// lib/utils/progress.dart

double calculateProgress(int total, int completed) {
  if (total == 0) return 0;
  return completed / total;
}
