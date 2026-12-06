// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dsp_engine.dart';
import 'studio_theme.dart';

class EqCurveWidget extends StatefulWidget {
  final DspController controller;
  final double height;

  const EqCurveWidget({super.key, required this.controller, this.height = 195});

  @override
  State<EqCurveWidget> createState() => _EqCurveWidgetState();
}

class _EqCurveWidgetState extends State<EqCurveWidget> {
  static const EdgeInsets _pad = EdgeInsets.fromLTRB(34, 16, 14, 22);
  String? _draggingId;
  double _dragFreq = 1000.0;
  double _dragGain = 0.0;
  Offset? _lastTapPos;

  double _freqToX(double freq, Size size) {
    final plotW = math.max(1.0, size.width - _pad.left - _pad.right);
    final t = math.log(freq.clamp(20.0, 20000.0) / 20.0) / math.log(1000.0);
    return _pad.left + t * plotW;
  }

  double _xToFreq(double x, Size size) {
    final plotW = math.max(1.0, size.width - _pad.left - _pad.right);
    final t = ((x - _pad.left) / plotW).clamp(0.0, 1.0);
    return (20.0 * math.pow(1000.0, t)).roundToDouble();
  }

  double _dbToY(double db, Size size) {
    final plotH = math.max(1.0, size.height - _pad.top - _pad.bottom);
    final t = (24.0 - db.clamp(-24.0, 24.0)) / 48.0;
    return _pad.top + t * plotH;
  }

  double _bandDisplayY(ParametricFilter b, Size size) {
    if (b.type == 'peaking' || b.type == 'lowshelf' || b.type == 'highshelf') {
      return _dbToY(b.gain, size);
    }
    final normQ = (math.log(b.q.clamp(0.1, 18.0) / 0.1) / math.log(180.0)) * 2.0 - 1.0;
    return _dbToY(normQ * 14.0, size);
  }

  ParametricFilter? _hitTest(Offset pos, Size size) {
    ParametricFilter? closest;
    double bestDist = 30.0;
    for (final b in widget.controller.parametricBands) {
      final bx = _freqToX(b.freq, size);
      final by = _bandDisplayY(b, size);
      final d = (Offset(bx, by) - pos).distance;
      if (d < bestDist) {
        bestDist = d;
        closest = b;
      }
    }
    return closest;
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudioPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, widget.height);
        final plotW = math.max(1.0, size.width - _pad.left - _pad.right);
        final plotH = math.max(1.0, size.height - _pad.top - _pad.bottom);

        return Semantics(
          container: true,
          label: 'Interactive Equalizer Curve. ${widget.controller.parametricBands.length} bands active.',
          hint: 'Drag band nodes to adjust gain or frequency. Double-tap to add or flatten a band. Long-press a node to solo.',
          child: Container(
            height: size.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [palette.cardBgHi, palette.bgCanvas],
              ),
              border: Border.all(color: palette.borderLine),
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                _lastTapPos = d.localPosition;
                final hit = _hitTest(d.localPosition, size);
                if (hit != null) {
                  widget.controller.selectBand(hit.id);
                }
              },
              onLongPress: () {
                if (_lastTapPos == null) return;
                final hit = _hitTest(_lastTapPos!, size);
                if (hit != null) {
                  HapticFeedback.heavyImpact();
                  widget.controller.selectBand(hit.id);
                  widget.controller.toggleSoloBand(hit.id);
                }
              },
            onDoubleTap: () {
              if (_lastTapPos == null) return;
              final hit = _hitTest(_lastTapPos!, size);
              if (hit == null) {
                final t = ((_lastTapPos!.dy - _pad.top) / plotH).clamp(0.0, 1.0);
                final db = ((24.0 - t * 48.0) * 10.0).round() / 10.0;
                widget.controller.addBand(
                  freq: _xToFreq(_lastTapPos!.dx, size),
                  gain: db,
                );
              } else {
                // Double-tapping a node resets that band flat
                widget.controller.updateBand(hit.id, gain: 0.0);
              }
            },
            onPanStart: (d) {
              final hit = _hitTest(d.localPosition, size);
              if (hit != null) {
                HapticFeedback.selectionClick();
                _draggingId = hit.id;
                _dragFreq = hit.freq;
                _dragGain = hit.gain;
                widget.controller.selectBand(hit.id);
              }
            },
            onPanUpdate: (d) {
              if (_draggingId == null) return;
              final band = widget.controller.parametricBands
                  .where((b) => b.id == _draggingId)
                  .firstOrNull;
              if (band == null) return;

              final isCustom = widget.controller.consoleMode == EqConsoleMode.custom;
              if (isCustom) {
                // Smooth relative log-frequency drag (never jumps on touch!)
                final curT = math.log(_dragFreq.clamp(20.0, 20000.0) / 20.0) / math.log(1000.0);
                final nextT = (curT + d.delta.dx / plotW).clamp(0.0, 1.0);
                _dragFreq = (20.0 * math.pow(1000.0, nextT)).roundToDouble();
              } else {
                _dragFreq = band.freq;
              }

              // Smooth relative gain drag (never jumps on touch!)
              _dragGain = (_dragGain - (d.delta.dy / plotH) * 48.0).clamp(-24.0, 24.0);
              final quantizedGain = (_dragGain * 10.0).round() / 10.0;

              if (band.type == 'peaking' || band.type == 'lowshelf' || band.type == 'highshelf') {
                widget.controller.updateBand(band.id, freq: _dragFreq, gain: quantizedGain);
              } else {
                final t = (_dragGain.clamp(-14.0, 14.0) / 14.0 + 1.0) / 2.0;
                final nextQ = (0.1 * math.pow(180.0, t) * 100.0).round() / 100.0;
                widget.controller.updateBand(band.id, freq: _dragFreq, q: nextQ);
              }
            },
            onPanEnd: (_) => setState(() => _draggingId = null),
            onPanCancel: () => setState(() => _draggingId = null),
            child: ValueListenableBuilder<List<double>>(
              valueListenable: widget.controller.fftNotifier,
              builder: (context, fftBins, _) {
                return CustomPaint(
                  size: size,
                  painter: _EqCurvePainter(
                    controller: widget.controller,
                    palette: palette,
                    pad: _pad,
                    draggingId: _draggingId,
                    fftBins: fftBins,
                    freqToX: (f) => _freqToX(f, size),
                    dbToY: (db) => _dbToY(db, size),
                    bandY: (b) => _bandDisplayY(b, size),
                  ),
                );
              },
            ),
          ),
          ),
        );
      },
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  final DspController controller;
  final StudioPalette palette;
  final EdgeInsets pad;
  final String? draggingId;
  final List<double> fftBins;
  final double Function(double) freqToX;
  final double Function(double) dbToY;
  final double Function(ParametricFilter) bandY;

  _EqCurvePainter({
    required this.controller,
    required this.palette,
    required this.pad,
    required this.draggingId,
    required this.fftBins,
    required this.freqToX,
    required this.dbToY,
    required this.bandY,
  });

  void _drawDashedCurve(
    Canvas canvas,
    Rect plotRect,
    double Function(double) evalDb,
    Color color,
    double strokeWidth,
  ) {
    const steps = 120;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (int i = 0; i < steps; i += 2) {
      final f1 = 20.0 * math.pow(1000.0, i / steps);
      final f2 = 20.0 * math.pow(1000.0, (i + 1) / steps);
      canvas.drawLine(
        Offset(freqToX(f1), dbToY(evalDb(f1))),
        Offset(freqToX(f2), dbToY(evalDb(f2))),
        p,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plotRect = Rect.fromLTWH(
      pad.left,
      pad.top,
      size.width - pad.left - pad.right,
      size.height - pad.top - pad.bottom,
    );

    final gridPaint = Paint()
      ..color = palette.textMuted.withValues(alpha: 0.14)
      ..strokeWidth = 1;

    final zeroPaint = Paint()
      ..color = palette.textMuted.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;

    const freqs = [20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0];
    const fLabels = ['20', '50', '100', '200', '500', '1k', '2k', '5k', '10k', '20k'];
    for (int i = 0; i < freqs.length; i++) {
      final x = freqToX(freqs[i]);
      canvas.drawLine(Offset(x, plotRect.top), Offset(x, plotRect.bottom), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: fLabels[i],
          style: studioMonoStyle(color: palette.textMuted, fontSize: 9, fontWeight: FontWeight.w500),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, plotRect.bottom + 5));
    }

    for (final db in [24.0, 12.0, 0.0, -12.0, -24.0]) {
      final y = dbToY(db);
      canvas.drawLine(Offset(plotRect.left, y), Offset(plotRect.right, y), db == 0 ? zeroPaint : gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '${db > 0 ? '+' : ''}${db.toInt()}',
          style: studioMonoStyle(
            color: db == 0 ? palette.textPrimary : palette.textMuted,
            fontSize: 9,
            fontWeight: db == 0 ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(plotRect.left - tp.width - 6, y - tp.height / 2));
    }

    canvas.save();
    canvas.clipRect(plotRect);

    // Optional real-time FFT spectrum analyzer bars (Visualizer API opt-in)
    if (controller.fftEnabled && fftBins.isNotEmpty) {
      final barCount = fftBins.length;
      final barPaint = Paint()..color = palette.cyanAccent.withValues(alpha: 0.16);
      final binW = plotRect.width / barCount;
      for (int i = 0; i < barCount; i++) {
        final mag = fftBins[i].clamp(0.0, 1.0);
        if (mag <= 0.02) continue;
        final h = plotRect.height * mag * 0.72;
        final left = plotRect.left + i * binW + 1.0;
        final right = left + math.max(1.0, binW - 2.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(left, plotRect.bottom - h, right, plotRect.bottom),
            const Radius.circular(2),
          ),
          barPaint,
        );
      }
    }

    // Headroom ceiling line when gain/boost elevates peak near 0 dBFS
    if (controller.volumeBoostDb > 0.5 || controller.hasClippingRisk || controller.hasHeavyLimitingRisk) {
      final headroomDb = (0.0 - controller.volumeBoostDb).clamp(-24.0, 24.0);
      final ceilY = dbToY(headroomDb);
      final ceilColor = (controller.hasClippingRisk ? palette.coralPeak : palette.amberWarn).withValues(alpha: 0.45);
      final ceilPaint = Paint()
        ..color = ceilColor
        ..strokeWidth = 1.2;
      for (double x = plotRect.left; x < plotRect.right; x += 10.0) {
        canvas.drawLine(Offset(x, ceilY), Offset(math.min(x + 5.0, plotRect.right), ceilY), ceilPaint);
      }
    }

    // Layer 2 PostEQ Headphone Correction dashed curve overlay
    if (controller.postEqEnabled && controller.postEqBands.isNotEmpty) {
      _drawDashedCurve(
        canvas,
        plotRect,
        (f) => controller.evaluatePostEqDb(f),
        palette.emeraldOk.withValues(alpha: 0.72),
        1.5,
      );
    }

    // Ghost A/B Comparison curve
    if (controller.hasGhostSlotCurve) {
      _drawDashedCurve(
        canvas,
        plotRect,
        (f) => controller.evaluateOtherSlotDb(f),
        palette.textMuted.withValues(alpha: 0.48),
        1.5,
      );
    }

    // Opposite channel curve in L/R split mode
    if (controller.channelSplitMode) {
      final otherIsRight = controller.editingChannel != 'R';
      _drawDashedCurve(
        canvas,
        plotRect,
        (f) => controller.evaluateCompositeDb(f, includePreamp: true, useRightChannel: otherIsRight),
        palette.indigoAccent.withValues(alpha: 0.65),
        1.6,
      );
    }

    final zeroY = dbToY(0);
    final selected = controller.selectedBand;
    const steps = 160;

    if (selected != null && selected.enabled) {
      final selPath = Path()..moveTo(plotRect.left, zeroY);
      for (int i = 0; i <= steps; i++) {
        final f = 20.0 * math.pow(1000.0, i / steps);
        final db = DspController.evaluateFilterDb(selected, f);
        selPath.lineTo(freqToX(f), dbToY(db));
      }
      selPath.lineTo(plotRect.right, zeroY);
      selPath.close();
      canvas.drawPath(
        selPath,
        Paint()..color = palette.skyAccent.withValues(alpha: 0.14),
      );
    }

    final curvePath = Path();
    final fillPath = Path()..moveTo(plotRect.left, zeroY);
    for (int i = 0; i <= steps; i++) {
      final f = 20.0 * math.pow(1000.0, i / steps);
      final db = controller.evaluateCompositeDb(f, includePreamp: true);
      final x = freqToX(f);
      final y = dbToY(db);
      if (i == 0) {
        curvePath.moveTo(x, y);
      } else {
        curvePath.lineTo(x, y);
      }
      fillPath.lineTo(x, y);
    }
    fillPath.lineTo(plotRect.right, zeroY);
    fillPath.close();

    final gradientShader = LinearGradient(
      colors: [palette.cyanAccent, palette.skyAccent, palette.indigoAccent],
    ).createShader(plotRect);

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            palette.cyanAccent.withValues(alpha: 0.18),
            palette.skyAccent.withValues(alpha: 0.14),
            palette.indigoAccent.withValues(alpha: 0.10),
          ],
        ).createShader(plotRect),
    );

    canvas.drawPath(
      curvePath,
      Paint()
        ..shader = controller.bypassed ? null : gradientShader
        ..color = palette.textMuted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    canvas.restore();

    for (int i = 0; i < controller.parametricBands.length; i++) {
      final b = controller.parametricBands[i];
      final bx = freqToX(b.freq);
      final by = bandY(b);
      final isSel = selected?.id == b.id;
      final isDrag = draggingId == b.id;
      final isSolo = controller.soloBandId == b.id;
      final r = isDrag ? 11.5 : (isSel ? 10.0 : 8.0);

      if (isSel || isDrag || isSolo) {
        canvas.drawCircle(
          Offset(bx, by),
          isDrag ? 18.0 : 15.0,
          Paint()..color = (isSolo ? palette.amberWarn : palette.cyanAccent).withValues(alpha: isDrag ? 0.28 : 0.16),
        );
      }

      canvas.drawCircle(
        Offset(bx, by),
        r,
        Paint()
          ..color = !b.enabled
              ? palette.textMuted.withValues(alpha: 0.4)
              : (isSolo
                  ? palette.amberWarn
                  : (isSel ? palette.cyanAccent : (palette.isDark ? palette.textPrimary : Colors.white))),
      );
      canvas.drawCircle(
        Offset(bx, by),
        r,
        Paint()
          ..color = palette.isDark ? palette.bgCanvas : palette.borderLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSel ? 2.0 : 1.3,
      );

      final numTp = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: !b.enabled ? Colors.white70 : (palette.isDark ? palette.bgCanvas : palette.textPrimary),
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numTp.paint(canvas, Offset(bx - numTp.width / 2, by - numTp.height / 2));

      if (isDrag) {
        final badge =
            '${b.freq.round()}Hz • ${b.gain >= 0 ? '+' : ''}${b.gain.toStringAsFixed(1)}dB • Q${b.q.toStringAsFixed(1)}';
        final tp = TextPainter(
          text: TextSpan(
            text: badge,
            style: studioMonoStyle(color: palette.textPrimary, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final bw = tp.width + 14;
        final bxBox = (bx - bw / 2).clamp(plotRect.left, plotRect.right - bw);
        final byBox = by > plotRect.top + 32 ? by - 32 : by + 16;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(bxBox, byBox, bw, 20), const Radius.circular(6)),
          Paint()..color = palette.cardBg.withValues(alpha: 0.94),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(bxBox, byBox, bw, 20), const Radius.circular(6)),
          Paint()
            ..color = palette.cyanAccent.withValues(alpha: 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        tp.paint(canvas, Offset(bxBox + 7, byBox + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) => true;
}
