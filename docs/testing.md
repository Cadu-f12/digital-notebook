# Testing and Validation

Every new feature requires unit tests under `test/` (`/home/cel/Development/digital-notebook/digital_notebook/test`). Organize `*_test.dart` files by the component under test. Use fictional data and replaceable dependencies so unit tests can run without production authentication or remote services.

## Coverage by layer

- **Services** — test business rules with repository test doubles. Cover sales attribution, payment method validation, integer-cent arithmetic, rounding per payment method, and date boundaries in `America/Sao_Paulo` where relevant.
- **Cubits** — test the classes in `lib/views/cubits/controllers/` using service test doubles and assert the states they emit from `lib/views/cubits/states/`. For authentication, cover a first access awaiting authorization and access denied when the record has `enabled: false`.
- **Models and repositories** — verify data conversion, optional fields, provisional timestamps, and operations that route by document ID. Test Firestore queries and Security Rules with emulators when the change depends on Firestore behavior.
- **Widgets and workflows** — supplement unit tests with widget or integration tests for UI behavior, navigation, edit actions, and Brazilian Portuguese messages.

## Local runs and acceptance checks

Run `flutter test` for the suite and `flutter analyze` for static analysis from the repository root. To run a single test file, pass its path to `flutter test`. For Firebase tests, use emulators or a test environment with fictional data.

For the daily ledger, seed sales before, at, and after both day bounds using at least two employee references and an inactive payment method with a sale. Verify that the query includes the first instant of the selected day, excludes the first instant of the next day, and returns sales in chronological order for both employees. Confirm on a narrow viewport that the ledger scrolls horizontally while the bottom bar remains visible.

For sales mutations, verify both creation entry points, integer cents, original seller attribution on cross-account edits, inactive payment methods, local versus acknowledged writes, draft recovery after rejection, and explicit deletion confirmation. Android acceptance includes an offline restart with pending writes and rejection after a confirmed revocation. Use authorized test accounts and fictional sales in the emulators.

For reporting, verify store-local day, month, year, and daylight-saving boundaries, current rate changes on historical sales, and cent rounding per method. Verify the difference between missing and invalid fee configuration, cached and confirmed empty periods, and date corrections that move sales between periods. Test nonconsecutive dates, daily pay of zero, incomplete daily pay, separate entries per employee, and state clearing after access denial. Check the shared blue palette and employee-colored names and bars on Android in portrait with enlarged text.

When changing authorization or synchronization, validate the applicable scenarios on Android devices or emulators. Cover first access, approval and revocation, queued sales surviving an offline restart, and synchronization without duplicates after reconnecting. When changing Firestore Security Rules, test allowed and denied operations. Verify that another authorized employee can edit a sale while its original attribution is preserved, and that writes are rejected after revocation. The MVP implementation notes contain the complete acceptance scenarios. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)
