
import '../models/health_data.dart';

/// Largest-Triangle-Three-Buckets (LTTB) algorithm for point decimation.

List<ChartDataPoint> decimateLTTB(
    List<ChartDataPoint> data, int threshold) {
  final n = data.length;
  if (n <= threshold || threshold <= 2) return List.unmodifiable(data);

  final sampled = <ChartDataPoint>[];
  sampled.add(data.first);

  final bucketSize = (n - 2) / (threshold - 2);
  int a = 0; 

  for (int i = 0; i < threshold - 2; i++) {
    // Calculate bucket bounds
    final bucketStart = ((i + 1) * bucketSize + 1).floor();
    final bucketEnd =
        (((i + 2) * bucketSize + 1).floor()).clamp(0, n - 1);

    // Average of next bucket (for reference point)
    final nextBucketStart = bucketEnd;
    final nextBucketEnd =
        (((i + 3) * bucketSize + 1).floor()).clamp(0, n - 1);

    double avgX = 0, avgY = 0;
    int count = 0;
    for (int j = nextBucketStart; j < nextBucketEnd; j++) {
      avgX += data[j].time.millisecondsSinceEpoch.toDouble();
      avgY += data[j].value;
      count++;
    }
    if (count > 0) {
      avgX /= count;
      avgY /= count;
    }

    // Find point in current bucket with maximum triangle area
    final ax = data[a].time.millisecondsSinceEpoch.toDouble();
    final ay = data[a].value;

    double maxArea = -1;
    int maxIdx = bucketStart;

    for (int j = bucketStart; j < bucketEnd; j++) {
      final bx = data[j].time.millisecondsSinceEpoch.toDouble();
      final by = data[j].value;
      final area = ((ax - avgX) * (by - ay) - (ax - bx) * (avgY - ay)).abs();
      if (area > maxArea) {
        maxArea = area;
        maxIdx = j;
      }
    }

    sampled.add(data[maxIdx]);
    a = maxIdx;
  }

  sampled.add(data.last);
  return List.unmodifiable(sampled);
}

/// Simple moving average smoothing
List<ChartDataPoint> movingAverage(
    List<ChartDataPoint> data, int windowSize) {
  if (data.length < windowSize) return data;
  final smoothed = <ChartDataPoint>[];
  for (int i = 0; i < data.length; i++) {
    final start = (i - windowSize + 1).clamp(0, data.length - 1);
    final window = data.sublist(start, i + 1);
    final avg = window.map((p) => p.value).reduce((a, b) => a + b) /
        window.length;
    smoothed.add(ChartDataPoint(time: data[i].time, value: avg));
  }
  return smoothed;
}
