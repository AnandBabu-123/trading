import 'package:flutter/material.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';

/// Compact configurable tick-rate toolbar for testing normal & stress loads
/// (0..15 ticks/sec per stock = up to 150 ticks/sec overall).
class TickRateBar extends StatelessWidget {
  final MarketFeedService feed;

  const TickRateBar({super.key, required this.feed});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: feed.ticksPerSecPerStock,
        builder: (context, ratePerStock, _) {
          final totalPerSec = ratePerStock * 10;
          final bool isStress = ratePerStock >= 5;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    ratePerStock == 0
                        ? Icons.pause_circle_outline
                        : Icons.speed_rounded,
                    size: 16,
                    color: isStress ? AppTheme.lossRed : AppTheme.gainGreen,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ratePerStock == 0
                          ? 'Feed Paused'
                          : 'Feed Rate: $ratePerStock/s per stock ($totalPerSec ticks/s)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable: feed.emittedTicksTotal,
                    builder: (_, total, __) => Text(
                      'Ticks: $total',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: TickRatePreset.values.map((preset) {
                    final selected = ratePerStock == preset.ticksPerSecPerStock;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          preset.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? Colors.white
                                : AppTheme.textMuted,
                          ),
                        ),
                        selected: selected,
                        selectedColor: preset.ticksPerSecPerStock >= 5
                            ? AppTheme.lossRed.withValues(alpha: 0.75)
                            : AppTheme.accentBlue,
                        backgroundColor: AppTheme.bgElevated,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) =>
                            feed.setTicksPerSecPerStock(preset.ticksPerSecPerStock),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
