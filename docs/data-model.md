# Firestore Data Model

The MVP uses four collections. DM-01 through DM-05 specify the full field types and validation rules. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)

| Collection | Document ID | Fields |
| --- | --- | --- |
| `employees` | Firestore-generated ID | `name`, `shortName`, and `color` are strings. Each employee has a distinct `color` in `#RRGGBB` format. `active` is a boolean. |
| `payment_methods` | Stable English `snake_case` ID assigned by the administrator | `name` is a string. `commissionRate` is an integer in basis points. `operationFeeRate` is an optional, nullable integer in basis points. `active` is a boolean. |
| `sales` | Firestore-generated ID allocated on the device before the write | `employeeRef` and `paymentMethodRef` are document references. `productName` is a string. `quantity` and `grossAmount` are positive integers. `soldAt`, `createdAt`, and `updatedAt` are timestamps. `notes` is an optional string. |
| `authorized_users` | Exact Firebase Authentication UID | `enabled` is a boolean, `employeeRef` references the linked employee, and `name` is an optional administrative label. |

Each Firestore repository owns a static `collectionName` constant and reuses it in queries, writes, and references. Keep document IDs as application metadata. Persist only the fields defined in the schema. The authentication repository uses the Firebase Auth SDK.

The ledger uses the snapshot ID for each sale and extracts employee and payment method IDs from the document references. It can read unresolved server timestamps and existing numeric values stored as doubles when they represent positive integers exactly. A malformed document is reported separately so the remaining records can still be displayed.

## Data integrity

- Reuse the sale ID across retries, synchronization, and edits. Sort and filter sales by `soldAt`. Set `createdAt` and `updatedAt` with server timestamps on creation. Update `updatedAt` on each mutation and preserve `createdAt` and `employeeRef`.
- Create sales with the active employee linked to the current UID and an active payment method. On edits, preserve the original employee and allow an existing inactive payment method to remain. Require an active destination when changing the payment method.
- Set `active: false` to retire employees and payment methods, preserving documents referenced by historical sales. Backfill explicit `active` values in legacy data before enforcing rules that depend on that field.
- Use integer cents for money and integer basis points from `0` to `10000` for rates. An absent, null, or zero operation fee rate means no fee applies. Handle invalid data and missing references explicitly.
- Resolve payment methods by the IDs configured in each environment. Use Drive examples as references or fictional test data. The administrator configures the actual records.

Calculate commissions, daily pay, and report totals on demand. See the [business rules](business-rules.md).
