<h1 align="center">
  <img src="app/assets/resview-readme-header.png" alt="ResView: official PRC exam results and updates" width="900">
</h1>

ResView helps Philippine board exam takers follow official Professional Regulation Commission (PRC) result announcements, passer lists, exam updates, and alerts.

[Download ResView 1.0 for Android](https://github.com/j-davidv/ResView/releases/download/v1.0/ResView-1.0.apk). Requires Android 7.0 or newer.

## Table of contents

- [Problem](#problem)
- [Objectives](#objectives)
- [Sustainable Development Goals](#sustainable-development-goals)
- [Target users](#target-users)
- [Features](#features)
- [How it works](#how-it-works)
- [Tech stack](#tech-stack)
- [Getting started](#getting-started)
- [Project structure](#project-structure)
- [Privacy and data storage](#privacy-and-data-storage)
- [Known limitations](#known-limitations)
- [Developer notes](#developer-notes)

## Problem

PRC results, exam schedules, announcements, and passer lists appear in separate official notices and documents. Candidates need to find the notice for the right exam, sitting, and category, then check whether PRC has actually published results.

ResView brings those sources together by exam selection. It shows publication status, keeps earlier announcements available, and links back to the original PRC material.

## Objectives

- Make it easier to find PRC results and passer lists for a selected exam and sitting.
- Show the latest verified PRC updates and their original sources.
- Keep bookmarks, viewing history, exam selection, and saved alerts on the device.
- Label expected release dates as targets, not confirmation that results are out.

## Sustainable Development Goals

ResView relates to SDG 4: Quality Education by helping candidates access official exam schedules, results, and updates as they complete a professional qualification. It also has an indirect connection to SDG 8: Decent Work and Economic Growth, since licensure can be a step toward entering regulated professions. ResView provides information; it does not deliver training or guarantee employment. [SDG 4](https://sdgs.un.org/goals/goal4) · [SDG 8](https://sdgs.un.org/goals/goal8)

## Target users

ResView is for people taking Philippine licensure and board examinations.

| Task | How ResView helps |
| --- | --- |
| Finding results for an exam | Select an exam, sitting, and category to see matching PRC publications. |
| Checking whether results are available | See the current publication status, PRC schedule link, and last successful results check. |
| Opening a passer list | Follow the PRC or Google Drive source linked from the announcement. |
| Following official notices | View the latest verified PRC update and its history for the selected exam. |

## Features

### Exam selection

- Search or browse the exam catalog, then choose a sitting and category when needed.
- Domestic, special, and overseas sittings are listed separately.
- ResView saves the selection on the phone. Change it from Results or Settings.

### Results and official lists

- See verified PRC publications for the selected exam, sitting, and category.
- Open the announcement or its linked list of successful examinees.
- Keep earlier publications and lists accessible after PRC posts a newer result.
- When no verified result is available, see whether the exam is upcoming, in progress, or awaiting its target release date.
- Open the official schedule and see when ResView last checked for results.

### Exam updates

- Follow the latest verified PRC post associated with the selected exam across its sittings.
- Open the original PRC notice and view the available archive, newest first.
- The update archive covers posts dated January 1, 2026 onward in Philippine time.

### Alerts

- Save alerts in the app for new results, official exam updates, and verified schedule changes.
- Enable Push alerts in Settings to register the device for phone notifications. Push delivery also requires the Firebase and worker configuration described in [Developer notes](#developer-notes).
- Turn phone notifications off in Settings while keeping the local alert inbox.

### Saved items and document search

- Keep bookmarks and viewing history on the device.
- On supported Google Drive documents, use Find text in document to search for a name.
- ResView does not save the search text.

### Appearance and accessibility

- Kiko welcomes users on first launch and appears during loading and selected feedback.
- Choose the light or dark palette, or follow the system setting.
- Theme and motion effects respect Android's reduced-motion preference.
- Screens support TalkBack, large text, keyboard navigation, and landscape layouts.

## How it works

1. Choose an exam, sitting, and category. ResView saves this selection on the phone.
2. Results and Updates read the live public exam catalog and verified PRC publication data.
3. Open an announcement or list to view its original PRC or Google Drive source.
4. Refresh to check for new publications. If a check fails, previously loaded information stays visible with a notice.
5. Review saved alerts, bookmarks, and history from the app.

## Tech stack

| Area | Technology |
| --- | --- |
| App | Flutter, Dart, and Material 3 |
| Local storage | Device storage for exam selection, bookmarks, history, and alerts |
| Public catalog | Cloud Firestore |
| Optional phone alerts | Firebase Authentication and Firebase Cloud Messaging |
| Source documents | PRC websites and supported Google Drive documents |
| Background services | Python worker for PRC monitoring and notification processing |
| Android build | Gradle, Kotlin, and Android SDK |

## Getting started

### Requirements

- Flutter SDK with Dart 3.13.4 or later, within the version range in `app/pubspec.yaml`.
- Android Studio and an Android SDK.
- Java 17 for Android builds.
- Android 7.0 or newer on a device or emulator.

### Open and run the app

Open the `app/` folder as a Flutter project, or run these commands from the repository root in PowerShell:

```powershell
cd app
flutter pub get
flutter run -d <android-device-id>
```

Normal builds use the live public Firestore catalog in project `resview-9240c`. Browsing does not require private Firebase credentials or extra Dart defines.

### Build a release APK

Release builds require the local Android signing file `app/android/key.properties` and Firebase Android client configuration `app/android/app/google-services.json`. Both files are ignored by Git.

```powershell
cd app
flutter build apk --release
```

The APK is written to `app/build/app/outputs/flutter-apk/app-release.apk`. To build smaller APKs for individual processor types, run `flutter build apk --release --split-per-abi` instead. Install only the APK that matches the device architecture.

## Project structure

```text
app/
  android/       Android project, manifest, and native resources
  assets/        Kiko illustrations, icons, motion, and fonts
  lib/
    alerts/      Local alert inbox and push preferences
    data/        Exam, Firestore, and internet repositories
    domain/      Exam and publication models
    storage/     Bookmarks, history, and private device storage
    ui/          Screens, navigation, and shared components
firebase/        Firestore rules, indexes, and emulator tests
worker/          PRC source monitoring and notification service
```

## Privacy and data storage

- Browsing results and updates does not require an account.
- Exam selection, bookmarks, viewing history, and saved alerts stay on the device.
- Enabling Push alerts shares a notification token and the selected exam preference with Firebase so the service can route notifications. Disable Push alerts in Settings to stop phone delivery.
- Google Drive handles searches entered in its document viewer. ResView does not store that search text.
- Results, updates, and original source documents require an internet connection.
- ResView is independent and is not affiliated with the PRC.

## Known limitations

- PRC target dates can change. A target date does not confirm that results have been published.
- A text match in a passer list does not confirm a person's identity. A missing match does not mean the person failed.
- Updates depend on the verified PRC sources available to the catalog. The archive begins on January 1, 2026.
- Phone notifications require Android Firebase configuration and a deployed notification sender. Building the app alone does not enable delivery.
- Refreshing results and opening source documents require internet access. Cached information may be out of date if a refresh fails.

## Developer notes

- The Flutter project is in `app/`. Run `flutter analyze` and `flutter test` from that folder for local checks.
- App browsing uses the live public Firestore catalog by default. Use `FIRESTORE_PUBLIC_PROJECT_ID` to point at another public project, or set `RESVIEW_EXAM_UPDATES=false` to disable Updates.
- Push alerts require the Android Firebase app `org.resview.app`, Anonymous sign-in, FCM configuration, and the worker delivery setup. See [`app/README.md`](app/README.md) and [`worker/README.md`](worker/README.md).
- Runtime screens use live repositories. Synthetic fixtures and screenshot references are limited to tests.
