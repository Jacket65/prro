# AGENTS.md

Edit this file only; `CLAUDE.md` is a compatibility stub (`@AGENTS.md`) for Claude Code.

## Purpose and precedence

- `prro` ("Prro beta") is the **Flutter POS client for the Grains World Go backend**
  (deployed at `pos.coffeebeans.space`, dev host `pos.coffeebeans.space.test`),
  talking to its REST API (`/api/v1`) over HTTP.
- All user-facing UI strings, snackbars and error messages are **Ukrainian**.
- Targets are multi-platform (android/ios/web/windows/linux/macos); CI builds the
  Android APK.
- This file and current user instructions **override** generic skill, package or
  tool advice.

## Stack and dependency policy

- **Package-first, not package-only.** Before writing a helper, widget, parser,
  retry layer, formatter, etc., search existing `lib/` and installed
  dependencies first. Search pub.dev only for non-trivial, reusable, or
  likely-package-solved concerns — not every small helper.
- Evaluate candidates on publisher, maintenance/recency, SDK compatibility,
  platform support, license, security, API quality and transitive weight.
- Prefer, in this order: already-installed package → Flutter/Dart team package →
  Flutter Favorite / well-maintained package → small local code only when no
  suitable package exists.
- **Stack lock** — do not add a second package for an already-solved concern, and
  do not introduce dependency bloat:
  - `flutter_bloc` (not ChangeNotifier/Riverpod)
  - `dio` (not `http`)
  - `auto_route` (not `go_router`)
  - `freezed` / `json_serializable` (not hand-written JSON)
  - `mocktail` (not Mockito)
  - `flutter_test` (not `package:test`)
  - `get_it` + `injectable`
- Small utility packages are your call when justified; **ask before** introducing
  an architecture-level dependency, replacing a locked library, or changing the
  stack. Replace an existing library only when it is demonstrably unmaintained,
  incompatible, insecure or unsuitable, with the reason stated and prior
  approval.
- Never vendor/copy package source or rebuild a package's core feature.
- After adding a dependency: update `pubspec.lock`, use its public API directly,
  verify SDK/platform compatibility, check whether it ships Agent Skills
  (`dart run skills@ get -p <package>`), and state the rationale in the final
  summary.
- Official Flutter/Dart skills are procedural guides, not permission to ignore
  this repo's stack or architecture. Ignore a skill's `http`, `go_router`,
  `ChangeNotifier` or `mockito` instructions here.

## Critical POS invariants

- **Money** is `int` kopecks and exact parsing only: use `kopecksFromJson` /
  `kopecksFromString` from `core/utils/json.dart` together with
  `core/utils/money.dart`, or `kopecksFromDecimal` for `Decimal` cart values.
  Never use `parseDouble` or float arithmetic for money, and never cast decimal
  JSON to `num`. `parseDouble`/`parseInt` are for non-money values (quantities,
  steps, ids); `parseDecimal` is for exact non-money decimals.
- All HTTP goes through the injected `ApiClientI`. Mutating POSTs require an
  `Idempotency-Key` (`uuidV4()`) minted once per logical action and reused across
  retries and double-taps; it is never regenerated automatically (e.g. held in a
  dialog field, generated in `initState`, or persisted in `pending_order_store`).
  `ApiClient._mergeHeaders` only forwards it. Preserve `ApiException`
  codes/statuses.
- Unwrap the backend envelope with the shared helpers in
  `core/utils/envelope.dart`, never by hand. Every non-204 response uses
  `{"data": …, "error": …, "meta": …}`; **Go source is ground truth**, not the
  Swagger dump.
- Freezed models own equality/`copyWith`; do not hand-write `==`/`hashCode`/
  `copyWith`. Respect the freezed 4 traps documented in the architecture guide,
  DTO-vs-entity ownership, one contract with no pass-through service twins, and
  mock/prod `@Environment` annotation parity.
- Session, the order-first payment sequence (`pay` → `placeOrder` →
  `afterOrderCreated`) and terminal-payment verification rules stay as
  documented; **never move money before the order record exists**.

## Security and testing

- Never log or commit secrets, tokens or credentials; validate input at the API
  boundary; never disable TLS verification; evaluate dependency security.
- Add regression tests for fixes; cover money, serialization, auth and
  payment-sequencing changes. Test payment/auth/idempotency changes before
  considering them done. Never edit or delete a failing test just to pass CI.

## Architecture

- Feature-first: each feature owns `domain/` (contracts + entities), `data/`
  (implementations + wire DTOs) and `presentation/` (blocs, cubits, screens,
  widgets); `core/` holds genuinely shared code and app infrastructure.
- Dependencies point inward; enforced by `tool/check_boundaries.sh`.
- Read [`docs/architecture.md`](docs/architecture.md) before changing
  architecture, API, auth or payment: layer rules R1–R6, how to add a
  feature/resource, DTO/entity/envelope rules, HTTP, session/navigation,
  catalog → cart, payment flow and conventions.
- Backend gaps B1–B10 and client accommodations:
  [`docs/backend_gaps.md`](docs/backend_gaps.md).
- AI tooling contract (Skills, MCPs, hot reload): [`docs/ai_tooling.md`](docs/ai_tooling.md).

## Commands and generation

```bash
make deps                          # flutter pub get
make gen                           # dart run build_runner build
make run                           # debug run (mock backend unless API=<url>)
make analyze                       # flutter analyze
make test                          # flutter test
make apk-mock                      # debug mock APK
make apk-mock-release              # release mock APK
make apk-real API=<url>            # release real-backend APK
./tool/check_boundaries.sh         # layer-boundary check (CI step)
flutter test <path>                # single test file
dart fix --apply                   # resolve fixable lints, then read the diff
```

- Run `build_runner` **before** `flutter analyze` after any move or annotation
  change; stale generated paths produce misleading errors.
- Generated files are never hand-edited: `git mv` the `part` source, delete its
  generated output, and let `build_runner` rewrite it. Plain
  `dart run build_runner build` suffices (CI uses it).
- Use MCP `run_tests` / `analyze_files` when available; fall back to the CLI
  targets above.
- Base URL comes from `--dart-define=API_BASE_URL` via `core/config/env.dart`;
  `BACKEND_TYPE=mock` swaps every `@Environment('mock')` binding. Seeded dev
  credentials: `cashier1`/`cashier123`, plus `admin`/`manager1`/`manager2`/`cashier2`.

## Definition of done

- Package choice justified (or existing code/package reused); no duplicate
  stack; after dependency changes, `pubspec.lock` is updated and analyze,
  boundaries and affected tests pass.
- `./tool/check_boundaries.sh`, `flutter analyze` and affected tests pass;
  `build_runner` run when generation inputs changed.
- Generated files untouched by hand; no unrequested refactors or commits; UI
  text Ukrainian.
