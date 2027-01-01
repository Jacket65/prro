# Payment money-safety fixes — final plan

## Release rule and phase order

Implement in three phases; do not build Phase 3 before the backend contract is agreed.

**Keep card payments disabled in the app until Phase 3 ships.** Add a
`PaymentConfig`/config flag (default off) that disables the terminal option in the
payment dialog with a Ukrainian "temporarily unavailable" message and guards
`PayOrderUseCase`/handler as defense in depth. Phase 1 still leaves a charged-but-
unconfirmed sale with the cart parked/unresolved; the fix for that is Phase 3. Enabling
the card routes on the backend before then must not expose that gap. Enable the flag
only at the end of Phase 3 after its tests pass.

## Phase 1 (now): safe key/attempt lifecycle, completed-only success, card off

### 1.1 Persisted sale attempt, cart parking, and cart lock

- Replace the in-memory/dialog key with a persistent **payment attempt / sale record**
  in a SharedPreferences-backed store (not `OrdersBloc`, which is recreated with the
  seller screen). Record: `attemptId`/`saleId`, `idempotencyKey`, `method`, cart snapshot
  (all lines, options, quantities, unit prices, total), `ownerUsername`,
  `hadAmbiguousOutcome`, status/timestamps, later order/session ids.
- **Save the key and cart snapshot before `placeOrder`.** Immediately before placing
  the order, atomically persist the attempt and **move the entire active cart into the
  record, leaving an empty active cart**. `placeOrder` must send the attempt's cart
  snapshot, not the live active cart, so retries/reopened dialogs use the same key and
  items even if the cashier started another sale.
- **Lock the pinned attempt's cart.** The parked snapshot is immutable until resolved;
  block cart mutations/edits for that attempt and show why in the UI. The empty active
  cart belongs to the next sale, so an unresolved sale does not block the till for a
  different customer.
- Store attempts as a **list keyed by attempt/sale id and owner**, not one slot. Create
  a new attempt/key only for a new active-cart sale; never overwrite an unresolved
  attempt. Migrate the existing single pending-order prefs keys.
- Restore/recover the persisted attempt on screen recreation and app restart before
  allowing payment/cart edits. For definite no-order releases, restore the parked cart
  snapshot to the active cart; for terminal-never-launched failures, release the attempt
  and restore the snapshot so the cashier can pay cash.
- `PaymentDialog` uses the active attempt's key/method; closing/reopening the dialog
  never mints a new key for the same sale.

### 1.2 Tight key-release rules

- Keep the key pinned while the attempt outcome is unknown (timeout, network failure,
  terminal launched without a definite outcome, confirm unresolved).
- Rotate/release the key only after a definite result that safely ends the attempt:
  sale completed; first-attempt definite no-order failure; or provably-never-launched
  card attempt (order unpaid, snapshot restored for cash/new key).
- **Tighten "definite 4xx":** only a 4xx on the *first* try with no prior ambiguous
  outcome may prove no order exists. Once the attempt has had a timeout/network/unknown
  response, a later 4xx proves nothing about the first request and must not rotate the
  key. A 409 always means "may already exist" — keep the key and resolve/reuse it.
  Persist `hadAmbiguousOutcome` with the attempt.

### 1.3 Completed-only success and narrow record clearing

- `OrdersBloc._onPayOrder`: clear/park as completed only when
  `receipt.status == 'completed'`; otherwise keep the attempt/record and emit an
  unresolved error state. Refresh the pending-order banner on that state.
- `TerminalPaymentHandler`: a failed confirm never returns a pending receipt as
  success. Surface unresolved/error so the record survives.
- Clear a pending record only when (a) the order completed, or (b) a card attempt
  provably never launched the terminal (endpoint unavailable, token failure before
  launch, launch rejected before opening) — and only the matching attempt/order record.
  Remove clearing on `PaymentCancelledException`/cashier cancel and on any post-launch
  failure; all post-launch non-success outcomes are `unknown` in Phase 1.
- On provably-never-launched card failure: clear that matching order record, release
  the attempt, restore the cart snapshot to the active cart, and mint a new key for the
  chosen fallback method (e.g. cash). This fixes today's card→cash cash sale.
- On confirm failure after a verified charge, the attempt/record remains unresolved and
  the whole-cart snapshot stays parked — the cart is not available to be sold again.

### Phase 1 tests

Add/update tests for:
- cash timeout (key persisted before `placeOrder`, cart parked/empty, pinned attempt
  cannot be edited); switching to card is blocked while unknown; reopening dialog and
  app restart reuse the same key; a later 4xx/409 does not rotate the key;
- first-attempt definite 4xx releases/restores the cart; 409 keeps it;
- completed-only success; confirm failure stays unresolved; card never launched clears
  the matching record and restores the cart for cash fallback;
- card option disabled by the release flag;
- existing unsafe expectations (cancel clearing the record, pending receipt as success)
  are updated, not deleted.

## Phase 2 (next): refresh, startup restore, preserving cart/pending

### 2.1 Refresh tri-state, rotation, startup refresh

- Refresh result is tri-state: `refreshed`, `rejected` (explicit 401/403 from
  `/auth/refresh`), `transient` (network/timeout/5xx/429/malformed response). Only
  `rejected` clears tokens and emits `onUnauthorized`; transient failure preserves
  tokens, cart and pending records and surfaces a network error.
- **Rotation contract confirmed: the new refresh token arrives in response body
  `data.refresh_token`.** Parse it together with the access token from the
  `Authorization` header and save both atomically. A 2xx with missing/empty
  `data.refresh_token` is malformed/transient: do not clear the session.
- Add timeouts to `_refreshDio`.
- **Try refresh at startup:** `restoreSession`/`AuthStarted` must attempt a refresh when
  the access token is expired/missing but a refresh token exists. Success restores the
  session; server rejection goes to login (preserving pending records and cart rules
  below); transient failure keeps the restored session/offline state instead of
  forcing login.
- Missing/empty refresh token + expired access: navigate to login without clearing cart
  or pending records; do not loop failing requests.

### 2.2 Preserve cart and pending records across login/session boundaries

- Remove the pre-login cart clear in `AuthBloc` (`_onLoginRequested` and admin login);
  clear the active cart only after a *successful* login for a different owner. Preserve
  the cart for the same owner re-authenticating after expiry/forced login.
- Store the cart owner separately from the `username` pref (logout deletes `username`).
  Track owner in the persistent cart/attempt store; on successful login compare owners
  and clear only if they differ.
- Remove the `ShiftNone` → `ClearProducts` listener in `SellerScreen`; session end/
  forced login emits `ShiftNone` and must not wipe a preserved cart. Cart clearing is
  driven by explicit sale completion, different-owner login, or explicit user clear.
- Pending records list is per `username`, survives explicit logout, session expiry and
  forced login, and survives confirm 404 (keep the record and report shift closed).
- `AuthBloc` teardown must not clear pending records; only credentials/session state.
  Explicit logout may end the session but leaves cart owner/snapshot and records.

### Phase 2 tests

Cover points 3 and 5 and the new login paths: startup refresh with expired access and
valid refresh token; rotated refresh token saved from `data.refresh_token`; transient
vs rejected refresh; missing refresh forces login while cart/pending stay; login
success with same owner keeps cart, different owner clears it; `ShiftNone` does not
clear cart; logout deletes `username` but owner/records survive; pending records
survive logout/expiry/404 and don't overwrite across users; legacy record migration.

## Phase 3 (after backend contract agreed): amounts, verification, recovery, retry

### 3.0 Contract gates

Agree with backend before coding:

- `/payments/create` and `/payments/check` amount format (current money convention is
  decimal string `"45.00"`; `PaymentResult.fromJson` currently parses with
  `parseNullableInt`, which would read `"45.00"` as 45 kopecks). Parse exact via
  `kopecksFromString`/`kopecksFromJson`; test `"45.00"`, `"45"`, numeric forms.
- Final payment statuses and semantics of `success: false` (`PROCESSING` is not a final
  refusal; terminal error/timeout are unknown unless the contract says otherwise).
- Whether a terminal **declined/cancelled callback** (matching session/order id, no
  transaction id) guarantees no charge; only then classify it `notCharged`.
- Idempotency-Key requirements and scopes on `payments/create`, `payments/check`,
  `orders/{id}/confirm`; send caller-supplied keys on all three POSTs and reuse across
  retries.
- `GET /orders/{id}` behavior for pending/completed/closed shifts, repeat-confirm 409
  handling, and how pending without transaction id is meant to be resolved (no
  cancel/void route yet). Refresh rotation is already settled above.

### 3.1 Server total and customer-visible amount

- Charge the terminal with `order.totalKopecks`, never the cart total.
- After `placeOrder`, compare server total with the amount the cashier/customer saw. If
  they differ, do not launch the terminal: show the server total and ask the cashier to
  confirm; launch only after confirmation. Declining/abandoning must not charge.

### 3.2 Verification, confirm recovery, banner verification, manual no-charge

- Confirm only on verified success, contract-defined final success status, and exact
  `amount == order.totalKopecks`. Missing/mismatched amount, `PROCESSING`, terminal
  error/timeout, transport errors stay `unknown` and keep the record.
- On any `confirmOrder` error (including 409), call `GET /orders/{id}` before reporting:
  completed → settled, clear record+parked sale; pending → report failure/keep; lookup
  failure → keep/report unknown.
- `FinishPendingOrderUseCase.confirm`: if stored `transactionId` exists, call
  `verifyPayment` (with idempotency key) first and confirm only on verified success +
  matching amount. Without a transaction id, require explicit unverified/manual
  confirmation with warning; never auto-confirm.
- Persist the transaction id as soon as the callback delivers it, before verification.
- **Declined/cancelled callback:** if the contract guarantees no charge, treat matching
  declined/cancelled callback as `notCharged`, clear/release the attempt so cash can be
  taken. Terminal error/timeout remain `unknown`.
- **Cashier "not charged" check:** provide an explicit action after the cashier checks
  the bank app; require confirmation, mark the sale not charged, release/restore its
  parked snapshot so cash is allowed, and write an audit log entry (username, order/
  attempt id, transaction/session id, timestamp, action) to Talker and a persistent
  audit list.

### 3.3 Always-on callbacks and restart recovery

- Persist the terminal session before `launchTerminal`: session id, order/attempt id,
  amount, currency, username, keys. Persist the transaction id as soon as a callback
  arrives.
- Initialize the deep-link listener at app startup and keep it alive outside any
  payment flow; handle the initial link at startup. Route callbacks by matching
  `orderId` to persisted sessions/attempts and resume verification/confirmation.
  Unmatched callbacks from another/old session are ignored and must not fail or end a
  different active session (`_validateCallback` currently throws on mismatch).
- Rename **"Скасувати оплату"** to a non-misleading action such as **"Закрити
  очікування"**, with guidance that it does not cancel the charge and the operation can
  only be cancelled/finished on the terminal. Closing the view keeps listening for the
  callback; it never tears down the session or clears the record.

### 3.4 Retry guard and parked-sale resolution

- The whole cart is already parked in the attempt/pending record in Phase 1; never
  remove "matching lines" from a live cart. On settlement, discard the parked snapshot
  or restore it only for definite no-order/no-charge outcomes.
- Retrying an unresolved sale: check `GET /orders/{id}` and any stored transaction
  verification first; completed → clear record+snapshot; verified success → confirm;
  otherwise block a new charge and surface the banner.
- Cash fallback for the same unresolved sale is allowed only after definite
  no-order/no-charge (declined/cancelled guarantee, manual not-charged, never-launched).
  An unknown card charge blocks switching that sale to cash.
- Other sales always proceed; unresolved records are a list, cash for a different sale
  is always allowed, and card is allowed only for a different sale after Phase 3.
- Enable the card-payments flag only after these tests pass.

### Phase 3 tests

Add tests for the requested points and the new rules:
1. cash→card timeout/dialog reopen/restart: one key, no second order, cart locked;
2. paid/charged confirm failure then banner confirm clears the parked sale+record; a
   new cart/line with the same product id is untouched;
3. forced login preserves cart/pending; startup refresh restores; transient refresh does
   not log out; rejected refresh logs out but keeps records;
4. server total differs from shown amount → ask before launch, decline does not charge,
   confirm charges server total; amount string `"45.00"` parsing; verification mismatch
   blocks confirm;
5. pending records survive logout/expiry/404, per-user isolation, migration, multi-slot
   cash/new-sale allowed;
7. banner confirm verifies stored transaction before confirming; manual confirm warning;
8. confirm 409/error → `GET /orders/{id}` completed treated as success, pending or
   lookup failure stays unresolved;
plus declined/cancelled callback→cash, manual not-charged audit, always-on callback and
restart matching/stale-callback ignore, cancel label/no teardown, card flag off.

## Docs and validation

- Update `docs/architecture.md` and `docs/backend_gaps.md` for the attempt store, cart
  parking/ownership, refresh rotation (`data.refresh_token`), startup refresh,
  callbacks, card release flag, and backend contract outcomes.
- Run `dart run build_runner build` on model/freezed changes, then `flutter analyze`,
  `./tool/check_boundaries.sh`, and `make test`.
- Do not hand-edit generated files; do not add packages; UI strings Ukrainian.
