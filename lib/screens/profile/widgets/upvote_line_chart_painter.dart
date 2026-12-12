import 'package:flutter/material.dart';

/// Grafik garis upvote sederhana tanpa dependency tambahan.
class UpvoteLineChartPainter extends CustomPainter {
  UpvoteLineChartPainter({
    required this.values,
    required this.labels,
    required this.lineColor,
    required this.gridColor,
    required this.pointFillColor,
    required this.labelStyle,
    required this.valueStyle,
  });

  final List<int> values;
  final List<String> labels;
  final Color lineColor;
  final Color gridColor;
  final Color pointFillColor;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  static const List<int> _stepCandidates = [
    1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 5000, 10000,
  ];

  TextPainter _layoutText(String text, TextStyle style) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    // ── Skala sumbu Y yang rapi ──────────────────────────────────────
    final maxVal = values.fold<int>(0, (a, b) => b > a ? b : a);
    var step = _stepCandidates.last;
    for (final c in _stepCandidates) {
      if (c * 4 >= maxVal) {
        step = c;
        break;
      }
    }
    final intervals = maxVal == 0 ? 4 : ((maxVal + step - 1) ~/ step);
    final yMax = step * (intervals < 1 ? 1 : intervals);
    final tickCount = yMax ~/ step;

    // ── Area plot ────────────────────────────────────────────────────
    final yLabelPainters = List<TextPainter>.generate(
      tickCount + 1,
      (i) => _layoutText('${step * i}', labelStyle),
    );
    final yLabelWidth = yLabelPainters.fold<double>(
      0,
      (a, tp) => tp.width > a ? tp.width : a,
    );
    const topPad = 18.0;
    const bottomPad = 18.0;
    const rightPad = 10.0;
    final leftPad = yLabelWidth + 8;

    final plotLeft = leftPad;
    final plotRight = size.width - rightPad;
    final plotTop = topPad;
    final plotBottom = size.height - bottomPad;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    // ── Gridlines & label sumbu Y ────────────────────────────────────
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= tickCount; i++) {
      final y = plotBottom - plotHeight * (i / tickCount);
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);
      final tp = yLabelPainters[i];
      tp.paint(canvas, Offset(leftPad - 6 - tp.width, y - tp.height / 2));
    }

    // ── Titik data ───────────────────────────────────────────────────
    final n = values.length;
    final points = List<Offset>.generate(n, (i) {
      final x = n == 1 ? plotLeft + plotWidth / 2 : plotLeft + plotWidth * (i / (n - 1));
      final y = plotBottom - plotHeight * (values[i] / yMax);
      return Offset(x, y);
    });

    // ── Area semi-transparan di bawah garis ──────────────────────────
    final areaPath = Path()..moveTo(points.first.dx, plotBottom);
    for (final p in points) {
      areaPath.lineTo(p.dx, p.dy);
    }
    areaPath
      ..lineTo(points.last.dx, plotBottom)
      ..close();
    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom));
    canvas.drawPath(areaPath, areaPaint);

    // ── Garis ────────────────────────────────────────────────────────
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < n; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // ── Titik tiap data (titik terakhir lebih besar) ─────────────────
    final isDense = n > 15;
    final dotFill = Paint()..color = pointFillColor;
    final dotStroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    if (!isDense) {
      for (var i = 0; i < n - 1; i++) {
        canvas.drawCircle(points[i], 3, dotFill);
        canvas.drawCircle(points[i], 3, dotStroke);
      }
    } else {
      // Pada tampilan padat (misal 30/31 hari), hanya sorot titik bernilai > 0 agar tidak bertumpuk
      for (var i = 0; i < n - 1; i++) {
        if (values[i] > 0) {
          canvas.drawCircle(points[i], 2.5, dotFill);
          canvas.drawCircle(points[i], 2.5, dotStroke);
        }
      }
    }

    final last = points.last;
    canvas.drawCircle(last, isDense ? 5 : 6, Paint()..color = lineColor);
    canvas.drawCircle(
      last,
      isDense ? 5 : 6,
      Paint()
        ..color = pointFillColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Angka pada titik terakhir
    final valueTp = _layoutText('${values.last}', valueStyle);
    var valueX = last.dx - valueTp.width / 2;
    if (valueX + valueTp.width > size.width) {
      valueX = size.width - valueTp.width;
    }
    final valueY = (last.dy - 10 - valueTp.height).clamp(0.0, size.height);
    valueTp.paint(canvas, Offset(valueX, valueY));

    // ── Label sumbu X ────────────────────────────────────────────────
    final spacing = n > 1 ? plotWidth / (n - 1) : plotWidth;
    for (var i = 0; i < n; i++) {
      if (isDense) {
        // Tampilkan label tanggal pada: tgl 1, kelipatan 5 (5, 10, 15, 20, 25), dan hari terakhir (28/30/31)
        final dayNum = i + 1;
        final isLast = i == n - 1;
        final isMilestone = dayNum == 1 || dayNum % 5 == 0;
        if (!isLast && !isMilestone) continue;
        if (!isLast && dayNum == 30 && n == 31) continue; // Jangan tabrak tgl 31
      } else {
        final every = spacing < 24 ? 2 : 1;
        final isLast = i == n - 1;
        if (!isLast && i % every != 0) continue;
        if (every > 1 && !isLast && i == n - 2) continue;
      }
      final tp = _layoutText(labels[i], labelStyle);
      var x = points[i].dx - tp.width / 2;
      if (x < plotLeft - 4) x = plotLeft - 4;
      if (x + tp.width > size.width) x = size.width - tp.width;
      tp.paint(canvas, Offset(x, plotBottom + 4));
    }
  }

  @override
  bool shouldRepaint(covariant UpvoteLineChartPainter oldDelegate) {
    return oldDelegate.values.toString() != values.toString() ||
        oldDelegate.labels.toString() != labels.toString() ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.pointFillColor != pointFillColor ||
        oldDelegate.labelStyle != labelStyle ||
        oldDelegate.valueStyle != valueStyle;
  }
}
