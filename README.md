# Digital Notebook

Digital Notebook (**Caderno Digital** in Brazilian Portuguese) is an Android application designed to simplify sales tracking and employee commission calculations for a small retail store.

## About

The store currently records sales in a handwritten notebook, identifying each employee by an abbreviated name and a distinctive color. Sales are organized by payment method, and daily, monthly, and annual totals must be calculated manually.

The application digitizes this familiar workflow, making sales registration faster and providing transparent sales and commission calculations without requiring employees to perform manual arithmetic.

## Features

- Daily sales ledger organized by payment method, inspired by the physical notebook.
- Create, edit, and delete sales records.
- Date selection and customizable payment-method column order.
- Daily, monthly, and annual sales reports, with employee and payment-method breakdowns.
- Employee commission calculations for selected working days, using current commission rates.
- Employee-specific colors with accessible contrast.
- Brazilian Portuguese interface and BRL currency formatting.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Android application development |
| Dart | Application programming language |
| `flutter_bloc` | Cubit state management and Flutter widget integration |
| Firebase | Cloud infrastructure (Spark plan) |
| Cloud Firestore | Shared cloud data persistence |

The MVP is intended for private use by a small store with three employees. Initial authorization requires an internet connection and uses anonymous Firebase Authentication. After approval, employees can record sales offline and Firestore synchronizes them when the device reconnects. APK files will be distributed privately.

## Project Documentation

The Flutter source lives in `lib/`. The `views/` directory contains screens, reusable widgets, and Cubits. State definitions live in `views/cubits/states/` and Cubit classes live in `views/cubits/controllers/`. See the [architecture guide](docs/architecture.md) for the full layout.

The planning documents and approved interface prototypes are available in the private project folder:

- [Project context](https://docs.google.com/document/d/1jNzyeZad3_fsNceZVqX87r_356g9w5kl/edit): business context, objectives, decisions, and implementation guidance.
- [System requirements](https://drive.google.com/file/d/1UUzZc-88XfAJGxoEQb1I77hJd9B2rki6/view): authoritative infrastructure, data modeling, and interface requirements.
- [Interface prototypes](https://drive.google.com/drive/folders/19IG6QYFzWBMzNYvXNX8WQ8VYLXrsDOy7): approved visual references.
- [Project folder](https://drive.google.com/drive/folders/1RKmLqAoBWwpwJ8Se-qwtx2LMAP7sIh7Z): all planning resources.

Access to these documents requires authorization.

## Project Status

Planning and interface prototyping are complete. Implementation is the next stage.

This repository is private and intended for internal development.
