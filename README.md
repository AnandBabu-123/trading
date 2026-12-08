# 021 Trading App (Flutter)

A Flutter equity-trading simulation app featuring multi-watchlist management, a single-source-of-truth live market feed capable of high-frequency stress loads (`50–100+ ticks/sec`), a live Buy/Sell market order ticket, and a real-time Holdings P&L portfolio persisted across app restarts.

---

## Run Instructions

No environment variables, API keys, or code-generation steps are required:

```bash
flutter pub get
flutter run
```

To verify static analysis and automated tests:

```bash
flutter analyze
flutter test
```

---

## Implemented Features

1. **Watchlists** (`lib/features/watchlist/`)
   - Create, rename, and delete multiple watchlists.
   - Add/remove stocks via a searchable 10-stock picker bottom sheet.
   - Reorder stocks via drag (`ReorderableListView`) with stable `ValueKey`s so live quote bindings never go stale or shift to the wrong row.
   - Clear empty states and full local persistence across restarts.
   - Tap any row to open the pre-filled Buy/Sell Ticket.

2. **Live Prices & Mock Market Feed** (`lib/features/market/`)
   - Covers the 10 required NSE stocks: `RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`.
   - Single-source `MarketFeedService` powering Market, Watchlists, Trade Ticket, and Holdings simultaneously.
   - Per-symbol `ValueNotifier<StockQuote>` + `ValueListenableBuilder` inside `LivePriceCell` ensures **only the changed stock cell rebuilds** with a directional flash (green up / red down) and `tabularFigures` alignment.
   - Interactive tick-rate control bar supporting **Paused (0/s)**, **1/s (10 ticks/s)**, **3/s (30 ticks/s)**, **Stress 5/s (50 ticks/s)**, and **Extreme 10/s (100 ticks/s)**.

3. **Buy / Sell Order Ticket & Order History** (`lib/features/trade/`)
   - Pre-fills instrument from Watchlist, Market, or Holdings (plus inline dropdown when accessed directly via the **Trade** tab).
   - Updates live LTP and live `qty × LTP` projected order value in real time while open.
   - Strict validation blocking fractional (`1.5`), zero, negative, empty quantity, insufficient cash balance (Buy), or quantity exceeding holdings (Sell).
   - Executes at exact current LTP at submit time, deducts/credits wallet (starting balance **₹5,00,000.00**), navigates to `OrderConfirmationScreen`, and persists **Wallet**, **Holdings**, and **Order History**.

4. **Holdings & Portfolio P&L** (`lib/features/holdings/`)
   - Shows `symbol`, `qty`, `avg cost`, `LTP`, `current value`, and live P&L (`₹` and `%`).
   - Top aggregate summary (`Invested`, `Current Value`, `Total P&L ₹ & %`) matches the exact sum of holding rows at every tick snapshot.
   - Sortable by **P&L** (default descending), **Symbol**, and **Current Value** — rank reordering only refreshes the list order when two holdings actually swap rank while individual cells update per symbol.
   - Removes holdings cleanly when sold down to `0` shares and shows an empty state when no holdings exist.

---

## Architecture & Precision Notes

* **Zero Floating-Point Drift (`lib/core/utils/money.dart`):** All currency amounts (LTP, wallet balance, order values, invested cost basis, and P&L) are stored and computed in integer **paise** (`₹1.00 = 100 paise`).
* **Stress-Safe Reactivity (`MarketFeedService`):** Timer batching caps background timer frequency at 50Hz while staggering round-robin stock emissions evenly up to 100+ ticks/sec, and coalesces aggregate summary updates to prevent UI thread starvation.
* **Persistence (`LocalStorageService`):** Uses `shared_preferences` JSON storage for watchlists, active watchlist selection, wallet balance, holdings, and order history.
