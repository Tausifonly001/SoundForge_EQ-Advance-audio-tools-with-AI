// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'studio_theme.dart';

class PrecisionVerticalFader extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final double step;
  final double defaultValue;
  final bool enabled;
  final bool selected;
  final Color activeColor;
  final ValueChanged<double>? onChanged;
  final VoidCallback? onSelect;
  final String? semanticsLabel;

  const PrecisionVerticalFader({
    super.key,
    required this.value,
    this.min = -24.0,
    this.max = 24.0,
    this.step = 0.1,
    this.defaultValue = 0.0,
    this.enabled = true,
    this.selected = false,
    this.activeColor = const Color(0xFF2DD4BF),
    this.onChanged,
    this.onSelect,
    this.semanticsLabel,
  });

  @override
  State<PrecisionVerticalFader> createState() => _PrecisionVerticalFaderState();
}

class _PrecisionVerticalFaderState extends State<PrecisionVerticalFader> {
  bool _dragging = false;
  double _rawValue = 0.0;
  double _lastEmitted = 0.0;

  double _quantize(double val) {
    final clamped = val.clamp(widget.min, widget.max);
    if (widget.step <= 0) return clamped;
    final snapped = (clamped / widget.step).round() * widget.step;
    return double.parse(snapped.clamp(widget.min, widget.max).toStringAsFixed(2));
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudioPalette.of(context);
    final canAdjust = widget.enabled && widget.onChanged != null;
    String formatVal(double v) => '${v >= 0 ? "+" : ""}${v.toStringAsFixed(1)} dB';
    final nextUp = _quantize(widget.value + widget.step);
    final nextDown = _quantize(widget.value - widget.step);

    final canIncrease = canAdjust && nextUp != widget.value;
    final canDecrease = canAdjust && nextDown != widget.value;

    return Semantics(
      container: true,
      slider: true,
      enabled: widget.enabled,
      selected: widget.selected,
      label: widget.semanticsLabel ?? 'Equalizer Band',
      value: formatVal(widget.value),
      increasedValue: canIncrease ? formatVal(nextUp) : null,
      decreasedValue: canDecrease ? formatVal(nextDown) : null,
      onIncrease: canIncrease ? () => widget.onChanged!(nextUp) : null,
      onDecrease: canDecrease ? () => widget.onChanged!(nextDown) : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackHeight = (constraints.maxHeight - 24.0).clamp(60.0, 400.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onSelect,
            onDoubleTap: () {
              if (!widget.enabled || widget.onChanged == null) return;
              widget.onSelect?.call();
              HapticFeedback.mediumImpact();
              widget.onChanged!(widget.defaultValue);
            },
            onVerticalDragStart: (_) {
              if (!widget.enabled || widget.onChanged == null) return;
              widget.onSelect?.call();
              HapticFeedback.selectionClick();
              setState(() {
                _dragging = true;
                _rawValue = widget.value;
                _lastEmitted = widget.value;
              });
            },
            onVerticalDragUpdate: (details) {
              if (!_dragging || !widget.enabled || widget.onChanged == null) return;
              final span = widget.max - widget.min;
              final delta = -(details.delta.dy / trackHeight) * span;
              _rawValue = (_rawValue + delta).clamp(widget.min, widget.max);
              final next = _quantize(_rawValue);
              if ((next - _lastEmitted).abs() >= widget.step * 0.5) {
                if ((_lastEmitted < widget.defaultValue && next >= widget.defaultValue) ||
                    (_lastEmitted > widget.defaultValue && next <= widget.defaultValue)) {
                  HapticFeedback.selectionClick();
                }
                _lastEmitted = next;
                widget.onChanged!(next);
              }
            },
            onVerticalDragEnd: (_) {
              if (_dragging) {
                setState(() => _dragging = false);
              }
            },
            onVerticalDragCancel: () {
              if (_dragging) {
                setState(() => _dragging = false);
              }
            },
            child: CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _VerticalFaderPainter(
                value: widget.value,
                min: widget.min,
                max: widget.max,
                defaultValue: widget.defaultValue,
                enabled: widget.enabled,
                dragging: _dragging,
                selected: widget.selected,
                activeColor: widget.activeColor,
                palette: palette,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _VerticalFaderPainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final double defaultValue;
  final bool enabled;
  final bool dragging;
  final bool selected;
  final Color activeColor;
  final StudioPalette palette;

  _VerticalFaderPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.defaultValue,
    required this.enabled,
    required this.dragging,
    required this.selected,
    required this.activeColor,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const vPad = 12.0;
    final trackTop = vPad;
    final trackBottom = size.height - vPad;
    final trackHeight = (trackBottom - trackTop).clamp(1.0, 1000.0);

    double valToY(double v) {
      final t = ((v - min) / (max - min)).clamp(0.0, 1.0);
      return trackBottom - t * trackHeight;
    }

    final zeroY = valToY(defaultValue);
    final thumbY = valToY(value);

    // Track groove
    final grooveRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, (trackTop + trackBottom) / 2), width: 6, height: trackHeight),
      const Radius.circular(3),
    );
    canvas.drawRRect(grooveRect, Paint()..color = palette.sliderTrackBg);

    // Zero notch tick
    canvas.drawLine(
      Offset(cx - 8, zeroY),
      Offset(cx + 8, zeroY),
      Paint()
        ..color = palette.textMuted.withValues(alpha: 0.55)
        ..strokeWidth = 1.2,
    );

    // Bipolar fill between zero and current thumb
    final fillTop = thumbY < zeroY ? thumbY : zeroY;
    final fillBottom = thumbY > zeroY ? thumbY : zeroY;
    if ((fillBottom - fillTop) > 1.0) {
      final fillColor = !enabled
          ? palette.textMuted.withValues(alpha: 0.45)
          : (value >= defaultValue ? activeColor : palette.skyAccent);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(cx - 3, fillTop, cx + 3, fillBottom),
          const Radius.circular(3),
        ),
        Paint()..color = fillColor,
      );
    }

    // Active drag halo
    if (dragging || selected) {
      canvas.drawCircle(
        Offset(cx, thumbY),
        dragging ? 15.0 : 12.0,
        Paint()..color = activeColor.withValues(alpha: dragging ? 0.24 : 0.12),
      );
    }

    // Hardware fader cap
    final capRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, thumbY), width: 22, height: 14),
      const Radius.circular(5),
    );
    final capFill = enabled ? (palette.isDark ? const Color(0xFFF1F5F9) : Colors.white) : palette.textMuted;
    final capBorder = palette.isDark ? const Color(0xFF0F172A) : palette.borderLine;
    canvas.drawRRect(capRect, Paint()..color = capFill);
    canvas.drawRRect(
      capRect,
      Paint()
        ..color = dragging ? activeColor : capBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = dragging ? 1.8 : 1.1,
    );
    canvas.drawLine(
      Offset(cx - 6, thumbY),
      Offset(cx + 6, thumbY),
      Paint()
        ..color = palette.isDark ? const Color(0xFF0F172A) : palette.textPrimary
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _VerticalFaderPainter old) =>
      old.value != value ||
      old.dragging != dragging ||
      old.selected != selected ||
      old.enabled != enabled ||
      old.activeColor != activeColor ||
      old.palette != palette;
}

class PrecisionHorizontalControl extends StatefulWidget {
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final double step;
  final double defaultValue;
  final bool enabled;
  final Color activeColor;
  final ValueChanged<double>? onChanged;
  final String Function(double)? formatExactInput;
  final double Function(double)? displayToNormalized;
  final double Function(double)? normalizedToDisplay;

  const PrecisionHorizontalControl({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    this.step = 0.1,
    this.defaultValue = 0.0,
    this.enabled = true,
    this.activeColor = const Color(0xFF2DD4BF),
    this.onChanged,
    this.formatExactInput,
    this.displayToNormalized,
    this.normalizedToDisplay,
  });

  @override
  State<PrecisionHorizontalControl> createState() => _PrecisionHorizontalControlState();
}

class _PrecisionHorizontalControlState extends State<PrecisionHorizontalControl> {
  bool _dragging = false;
  double _rawValue = 0.0;
  double _lastEmitted = 0.0;

  double _quantize(double val) {
    final clamped = val.clamp(widget.min, widget.max);
    if (widget.step <= 0) return clamped;
    final snapped = (clamped / widget.step).round() * widget.step;
    return double.parse(snapped.clamp(widget.min, widget.max).toStringAsFixed(3));
  }

  void _nudge(int dir) {
    if (!widget.enabled || widget.onChanged == null) return;
    HapticFeedback.selectionClick();
    if (widget.normalizedToDisplay != null && widget.displayToNormalized != null) {
      final curDisp = widget.normalizedToDisplay!(widget.value);
      final nextDisp = (curDisp + dir * widget.step);
      final nextNorm = widget.displayToNormalized!(nextDisp).clamp(widget.min, widget.max);
      widget.onChanged!(nextNorm);
    } else {
      final next = _quantize(widget.value + dir * widget.step);
      widget.onChanged!(next);
    }
  }

  Future<void> _openExactDialog() async {
    if (!widget.enabled || widget.onChanged == null) return;
    final initial = widget.normalizedToDisplay != null
        ? widget.normalizedToDisplay!(widget.value).toStringAsFixed(widget.step >= 1 ? 0 : 2)
        : widget.value.toStringAsFixed(widget.step >= 1 ? 0 : 2);
    final palette = StudioPalette.of(context);
    final ctrl = TextEditingController(text: initial);
    final entered = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.cardBg,
        title: Text('Set ${widget.label}', style: TextStyle(fontSize: 15, color: palette.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          style: studioMonoStyle(fontSize: 14, color: palette.textPrimary, fontWeight: FontWeight.w500),
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (entered != null) {
      if (widget.displayToNormalized != null) {
        widget.onChanged!(widget.displayToNormalized!(entered).clamp(widget.min, widget.max));
      } else {
        widget.onChanged!(entered.clamp(widget.min, widget.max));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = StudioPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: palette.textMuted),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            _NudgeBtn(
              icon: Icons.remove,
              tooltip: 'Decrease ${widget.label}',
              onTap: widget.enabled ? () => _nudge(-1) : null,
            ),
            const SizedBox(width: 6),
            Semantics(
              button: true,
              enabled: widget.enabled,
              label: 'Set exact ${widget.label}',
              value: widget.valueText,
              child: GestureDetector(
                onTap: _openExactDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: palette.bgCanvas,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: _dragging ? widget.activeColor : palette.borderLine,
                    ),
                  ),
                  child: Text(
                    widget.valueText,
                    style: studioMonoStyle(
                      fontSize: 11.5,
                      color: widget.enabled ? widget.activeColor : palette.textMuted,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            _NudgeBtn(
              icon: Icons.add,
              tooltip: 'Increase ${widget.label}',
              onTap: widget.enabled ? () => _nudge(1) : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Builder(
          builder: (context) {
            final canAdjust = widget.enabled && widget.onChanged != null;
            final upVal = widget.normalizedToDisplay != null && widget.displayToNormalized != null
                ? widget.displayToNormalized!(widget.normalizedToDisplay!(widget.value) + widget.step).clamp(widget.min, widget.max)
                : _quantize(widget.value + widget.step);
            final downVal = widget.normalizedToDisplay != null && widget.displayToNormalized != null
                ? widget.displayToNormalized!(widget.normalizedToDisplay!(widget.value) - widget.step).clamp(widget.min, widget.max)
                : _quantize(widget.value - widget.step);
            final canInc = canAdjust && (upVal - widget.value).abs() > 1e-6;
            final canDec = canAdjust && (downVal - widget.value).abs() > 1e-6;
            String formatStep(double norm) {
              final d = widget.normalizedToDisplay != null ? widget.normalizedToDisplay!(norm) : norm;
              return d.toStringAsFixed(widget.step >= 1 ? 0 : 2);
            }
            final curText = widget.valueText.isNotEmpty ? widget.valueText : formatStep(widget.value);

            return Semantics(
              container: true,
              slider: true,
              enabled: widget.enabled,
              label: widget.label,
              value: curText,
              increasedValue: canInc ? formatStep(upVal) : null,
              decreasedValue: canDec ? formatStep(downVal) : null,
              onIncrease: canInc ? () => _nudge(1) : null,
              onDecrease: canDec ? () => _nudge(-1) : null,
              child: SizedBox(
            height: 34,
            child: LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = (constraints.maxWidth - 22.0).clamp(40.0, 2000.0);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () {
                  if (!widget.enabled || widget.onChanged == null) return;
                  HapticFeedback.mediumImpact();
                  widget.onChanged!(widget.defaultValue);
                },
                onHorizontalDragStart: (_) {
                  if (!widget.enabled || widget.onChanged == null) return;
                  HapticFeedback.selectionClick();
                  setState(() {
                    _dragging = true;
                    _rawValue = widget.value;
                    _lastEmitted = widget.value;
                  });
                },
                onHorizontalDragUpdate: (details) {
                  if (!_dragging || !widget.enabled || widget.onChanged == null) return;
                  final span = widget.max - widget.min;
                  final delta = (details.delta.dx / trackWidth) * span;
                  _rawValue = (_rawValue + delta).clamp(widget.min, widget.max);
                  final next = widget.normalizedToDisplay != null
                      ? _rawValue
                      : _quantize(_rawValue);
                  if ((next - _lastEmitted).abs() >= (widget.normalizedToDisplay != null ? 0.002 : widget.step * 0.5)) {
                    _lastEmitted = next;
                    widget.onChanged!(next);
                  }
                },
                onHorizontalDragEnd: (_) {
                  if (_dragging) setState(() => _dragging = false);
                },
                onHorizontalDragCancel: () {
                  if (_dragging) setState(() => _dragging = false);
                },
                child: CustomPaint(
                  size: Size(constraints.maxWidth, 34),
                  painter: _HorizontalSliderPainter(
                    value: widget.value,
                    min: widget.min,
                    max: widget.max,
                    defaultValue: widget.defaultValue,
                    enabled: widget.enabled,
                    dragging: _dragging,
                    activeColor: widget.activeColor,
                    palette: palette,
                  ),
                ),
              );
            },
          ),
          ),
        );
          },
        ),
      ],
    );
  }
}

class _NudgeBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _NudgeBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = StudioPalette.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: palette.sliderSlotBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: palette.borderLine),
            ),
            child: Icon(icon, size: 14, color: onTap != null ? palette.textPrimary : palette.textMuted.withValues(alpha: 0.45)),
          ),
        ),
      ),
    );
  }
}

class _HorizontalSliderPainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final double defaultValue;
  final bool enabled;
  final bool dragging;
  final Color activeColor;
  final StudioPalette palette;

  _HorizontalSliderPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.defaultValue,
    required this.enabled,
    required this.dragging,
    required this.activeColor,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const hPad = 11.0;
    final cy = size.height / 2;
    final left = hPad;
    final right = size.width - hPad;
    final width = (right - left).clamp(1.0, 2000.0);

    double valToX(double v) {
      final t = ((v - min) / (max - min)).clamp(0.0, 1.0);
      return left + t * width;
    }

    final originX = (min < 0 && max > 0) ? valToX(defaultValue) : left;
    final thumbX = valToX(value);

    // Base track
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(left, cy - 3, right, cy + 3),
        const Radius.circular(3),
      ),
      Paint()..color = palette.sliderTrackBg,
    );

    // Origin tick if bipolar
    if (min < 0 && max > 0) {
      canvas.drawLine(
        Offset(originX, cy - 7),
        Offset(originX, cy + 7),
        Paint()
          ..color = palette.textMuted.withValues(alpha: 0.55)
          ..strokeWidth = 1.2,
      );
    }

    // Active fill
    final fLeft = thumbX < originX ? thumbX : originX;
    final fRight = thumbX > originX ? thumbX : originX;
    if ((fRight - fLeft) > 1.0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(fLeft, cy - 3, fRight, cy + 3),
          const Radius.circular(3),
        ),
        Paint()..color = enabled ? activeColor : palette.textMuted.withValues(alpha: 0.45),
      );
    }

    // Active drag halo
    if (dragging) {
      canvas.drawCircle(
        Offset(thumbX, cy),
        14,
        Paint()..color = activeColor.withValues(alpha: 0.24),
      );
    }

    // Thumb knob
    final knobColor = enabled ? (palette.isDark ? const Color(0xFFF1F5F9) : Colors.white) : palette.textMuted;
    final borderCol = dragging ? activeColor : (palette.isDark ? const Color(0xFF0F172A) : palette.borderLine);
    canvas.drawCircle(Offset(thumbX, cy), 8.5, Paint()..color = knobColor);
    canvas.drawCircle(
      Offset(thumbX, cy),
      8.5,
      Paint()
        ..color = borderCol
        ..style = PaintingStyle.stroke
        ..strokeWidth = dragging ? 2.0 : 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _HorizontalSliderPainter old) =>
      old.value != value ||
      old.dragging != dragging ||
      old.enabled != enabled ||
      old.activeColor != activeColor ||
      old.palette != palette;
}
