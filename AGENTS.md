# Caderno Digital Agent Instructions

Caderno Digital replaces the handwritten sales ledger of a small Brazilian retail store. The MVP is a private Flutter and Dart app for Android phones, with a shared ledger for three employees. It supports creating, editing, and deleting sales, reporting totals by period, and calculating commissions and daily pay. It uses Firebase Authentication and Cloud Firestore on the Spark plan. After initial approval, employees can register sales offline and rely on Firestore to sync them.

## Working rules

- Write all code and repository documentation in English, including file names, identifiers, comments, and test descriptions. All user-facing interface text must be in Brazilian Portuguese (`pt-BR`), including labels, validation messages, errors, status messages, and accessibility descriptions. Keep quoted interface text in Brazilian Portuguese when documenting it. Format dates and Brazilian real amounts for the Brazilian locale.
- Place screens in `lib/views/screens/`, reusable widgets in `lib/views/widgets/`, Cubit state definitions in `lib/views/cubits/states/`, and Cubit classes in `lib/views/cubits/controllers/`.
- Add unit tests for every new feature under `test/` (`/home/cel/Development/digital-notebook/digital_notebook/test`). Cover the affected rules and states. Supplement unit tests with widget or integration tests when behavior depends on the UI or Firebase. See the [testing guide](docs/testing.md).
- Start every commit message with one of the prefixes below, followed by a space and a short description.

  | Prefix | Use |
  | --- | --- |
  | `feat:` | New feature |
  | `fix:` | Bug fix |
  | `docs:` | Documentation addition or update |
  | `refactor:` | Refactoring |

- For every commit the user requests, set the Git author to `Cadu-f12 <cadudailha68@gmail.com>`. Add `Co-authored-by: Codex CLI <noreply@openai.com>` as a Git trailer, separated from the rest of the commit message by a blank line.
- The Firebase CLI (`firebase`) and FlutterFire CLI (`flutterfire`) are already installed. Use them when the user requests Firebase or Firestore management or configuration. Check the target project before any remote operation. See the [Firebase guide](docs/firebase.md).
- Update this file and the relevant guides in `docs/` as part of any change that affects their content. Keep project-wide instructions here and record technical details in the appropriate guide.

## Google Drive sources

- `requirements.md` defines the MVP behavior. Follow the written requirements when screenshots or older notes differ. [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view)
- `project-context.md` explains the store's workflow, the project scope, and the reasons behind the decisions. [Project context](https://drive.google.com/file/d/1jNzyeZad3_fsNceZVqX87r_356g9w5kl/view)
- The visual reference table in `requirements.md` identifies the screenshots to use for each flow. [Screenshots](https://drive.google.com/drive/folders/19IG6QYFzWBMzNYvXNX8WQ8VYLXrsDOy7) · [Project folder](https://drive.google.com/drive/folders/1RKmLqAoBWwpwJ8Se-qwtx2LMAP7sIh7Z)

If a task depends on Drive materials you cannot access, request access through the authorized connector or ask the user for a local copy of the relevant files.

## Repository guides

- [Architecture](docs/architecture.md) covers directory layout and layer responsibilities.
- [Data model](docs/data-model.md) covers Firestore collections, fields, IDs, and integrity rules.
- [Business rules](docs/business-rules.md) covers sales, reports, commissions, and daily pay.
- [Firebase](docs/firebase.md) covers configuration, authorization, offline persistence, and CLI use.
- [Interface](docs/interface.md) covers navigation, workflows, accessibility, and visual references.
- [Testing](docs/testing.md) covers required tests, local execution, and acceptance checks.
