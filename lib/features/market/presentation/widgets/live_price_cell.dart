import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/market/models/stock_quote.dart';

/// Isolated live price + change cell bound to a single stock's [ValueListenable].
///
/// Displays a brief directional highlight flash (green up / red down) when
/// ticks arrive, updating only this cell without triggering parent list rebuilds.
class LivePriceCell extends StatefulWidget {
  final ValueListenable<StockQuote> quoteListenable;
  final CrossAxisAlignment alignment;

  const LivePriceCell({
    super.key,
    required this.quoteListenable,
    this.alignment = CrossAxisAlignment.end,
  });

  @override
  State<LivePriceCell> createState() => _LivePriceCellState();
}

class _LivePriceCellState extends State<LivePriceCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashController;
  late StockQuote _latestQuote;
  PriceMove _flashMove = PriceMove.none;

  @override
  void initState() {
    super.initState();
    _latestQuote = widget.quoteListenable.value;
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    widget.quoteListenable.addListener(_onQuoteTick);
  }

  @override
  void didUpdateWidget(covariant LivePriceCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quoteListenable != widget.quoteListenable) {
      oldWidget.quoteListenable.removeListener(_onQuoteTick);
      _latestQuote = widget.quoteListenable.value;
      _flashMove = PriceMove.none;
      _flashController.reset();
      widget.quoteListenable.addListener(_onQuoteTick);
    }
  }

  void _onQuoteTick() {
    final next = widget.quoteListenable.value;
    final moved = next.tickSequence != _latestQuote.tickSequence &&
        next.lastMove != PriceMove.none;

    setState(() {
      _latestQuote = next;
      if (moved) {
        _flashMove = next.lastMove;
      }
    });

    if (moved && mounted) {
      _flashController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    widget.quoteListenable.removeListener(_onQuoteTick);
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quote = _latestQuote;
    final changeColor =
        quote.isGain ? AppTheme.gainGreen : AppTheme.lossRed;
    final flashBaseColor = switch (_flashMove) {
      PriceMove.up => AppTheme.gainGreen,
      PriceMove.down => AppTheme.lossRed,
      PriceMove.none => Colors.transparent,
    };

    return Column(
      crossAxisAlignment: widget.alignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _flashController,
          builder: (context, child) {
            final alpha = _flashMove == PriceMove.none
                ? 0.0
                : (1.0 - _flashController.value) * 0.28;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: flashBaseColor.withValues(alpha: alpha),
                borderRadius: BorderRadius.circular(6),
              ),
              child: child,
            );
          },
          child: Text(
            Money.formatPaise(quote.ltpPaise),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              fontFeatures: AppTheme.tabularNumbers,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_flashMove != PriceMove.none)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(
                  _flashMove == PriceMove.up
                      ? Icons.arrow_drop_up
                      : Icons.arrow_drop_down,
                  size: 16,
                  color: _flashMove == PriceMove.up
                      ? AppTheme.gainGreen
                      : AppTheme.lossRed,
                ),
              ),
            Text(
              '${Money.formatSignedPaise(quote.changePaise)} (${Money.formatSignedPercent(quote.changePaise, quote.openPricePaise)})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: changeColor,
                fontFeatures: AppTheme.tabularNumbers,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

