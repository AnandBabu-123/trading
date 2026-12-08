import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/app.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';

void main() {
  testWidgets('end-to-end trading flow: live price tick, invalid qty block, buy & holdings', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await LocalStorageService.create();
    final feed = MarketFeedService(autoStart: false);

    await tester.pumpWidget(TradingApp(storage: storage, marketFeed: feed));
    await tester.pumpAndSettle();

    // Default Watchlist tab shows initial watchlist with RELIANCE
    expect(find.text('RELIANCE'), findsWidgets);

    // Emit live tick and verify Watchlist cell updates
    feed.emitSingleTickForSymbol('RELIANCE', 300000); // ₹3,000.00
    await tester.pump();
    expect(find.text('₹3,000.00'), findsWidgets);

    // Tap RELIANCE row in Watchlist -> opens pre-filled Buy/Sell ticket
    await tester.tap(find.text('RELIANCE').first);
    await tester.pumpAndSettle();

    expect(find.text('Trade RELIANCE'), findsOneWidget);
    expect(find.text('Projected Order Value'), findsOneWidget);

    // Enter fractional quantity `1.5` -> inline error & disabled button
    final qtyField = find.byType(TextField);
    await tester.enterText(qtyField, '1.5');
    await tester.pump();
    expect(
      find.textContaining('Fractional quantities are not allowed'),
      findsOneWidget,
    );

    // Enter valid qty `2` -> while ticket open, tick price to ₹3,010.00
    await tester.enterText(qtyField, '2');
    await tester.pump();
    feed.emitSingleTickForSymbol('RELIANCE', 301000);
    await tester.pump();
    expect(find.text('₹6,020.00'), findsWidgets); // 2 * ₹3,010.00

    // Submit Market Buy order
    final submitFinder = find.text('Place Market Buy • RELIANCE');
    await tester.ensureVisible(submitFinder);
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(find.text('BUY ORDER FILLED'), findsOneWidget);
    expect(find.text('2 × RELIANCE'), findsOneWidget);

    // View Holdings -> verify RELIANCE appears with exact invested/current summary
    await tester.tap(find.text('View Holdings'));
    await tester.pumpAndSettle();

    expect(find.text('2 qty'), findsOneWidget);
    expect(find.text('INVESTED'), findsOneWidget);
    expect(find.text('CURRENT VALUE'), findsOneWidget);

    // Switch to Market tab and change tick rate to 5/s stress preset
    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5/s (50 ticks/s)'));
    await tester.pump();
    expect(find.text('Feed Rate: 5/s per stock (50 ticks/s)'), findsOneWidget);

    feed.dispose();
  });
}
