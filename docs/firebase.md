# Firebase and Firestore

The MVP uses anonymous Firebase Authentication and Cloud Firestore on the Spark plan. RI-02 through RI-05 specify infrastructure, authorization, and synchronization. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)

## Configuration and tools

The environment already has the Firebase CLI and FlutterFire CLI. Use `firebase` for requested project operations, such as running emulators or deploying rules and indexes. Use `flutterfire` to generate or update the configuration connecting the Flutter app to Firebase. Run the tools from the repository root and check the target in `.firebaserc` and `firebase.json` before changing remote resources. Run `firebase --version` and `flutterfire --version` to check the installed tools.

| File | Purpose |
| --- | --- |
| `.firebaserc` | Firebase CLI projects and aliases. |
| `firebase.json` | Tool configuration and paths to the rules and index files. |
| `firestore.rules` and `firestore.indexes.json` | Firestore access rules and index definitions. |
| `lib/firebase_options.dart` and `android/app/google-services.json` | FlutterFire and Android client configuration. |

Use the standard Firebase client configuration. Keep admin credentials, service account keys, and tokens out of the repository and the APK. The administrator configures `employees`, `payment_methods`, and `authorized_users` directly in Firebase using the store's real data.

## Session and authorization

1. Wait for Firebase to restore the session. If no session exists and the device is online, sign in anonymously. Reuse that UID on later launches and authorization checks.
2. Check `authorized_users/{uid}` and its link to an active employee on the server. Initial approval requires server confirmation of `enabled: true` and a valid link. The client can fetch only its own authorization document, including before approval. Deny client listing and writes for the collection.
3. Keep the confirmed approval and employee association tied to the UID for offline use. Recheck on online launches and on reconnection. When the server confirms revocation or an invalid link, clear local approval and hide the ledger. A UID-bound record of prior approval distinguishes a deleted authorization from a pending first access. A network failure alone preserves the last known state.
4. Firestore Security Rules enforce access and validate queued writes on reconnection. Each new sale must belong to the employee linked to the requesting account. Show an error for rejected writes and preserve the original sale attribution.

A UID without an authorization document or prior approval is awaiting authorization on first access. A server-confirmed `enabled: false` means access is denied, including on first access. See the [interface guide](interface.md) for how the authentication screen displays each state.

## Persistence and concurrent edits

- Use Firestore's persistent cache and write queue. Load employees and payment methods after initial online approval. If the confirmed employee association or an eligible payment method is unavailable in the cache, retain the draft and prompt the user to reconnect.
- Use Firestore metadata to distinguish pending writes from server acknowledgments. Verify that queued operations survive a restart and sync using the same document IDs.
- Apply partial updates and use Firestore's native last-write-wins behavior for overlapping edits. Store column order as a local preference per installation.
