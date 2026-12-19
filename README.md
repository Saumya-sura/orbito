# Orbito

> **Offline-first personal productivity workspace built with Flutter, BLoC, Hive, and Supabase.**

[![Deploy Orbito to GitHub Pages](https://github.com/Saumya-sura/orbito/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/Saumya-sura/orbito/actions/workflows/deploy-pages.yml)
[![Live Web App](https://img.shields.io/badge/Live%20Demo-GitHub%20Pages-0284C7?style=flat-square&logo=github)](https://saumya-sura.github.io/orbito/)

🌐 **Live Web App:** [https://saumya-sura.github.io/orbito/](https://saumya-sura.github.io/orbito/)

Orbito brings daily planning, deep-focus sessions, habit tracking, long-term goal milestones, voice capture, knowledge notes, and an offline document vault into a single cross-platform workspace synced across devices.

---

## Key Features

- **Planner & Day-Part Kanban:** Daily tasks, timeline/Kanban day-part views, morning startup & evening shutdown rituals, and global undo support.
- **Focus Mode & Soundscapes:** Deep-focus session timer with ambient soundscapes, focus alarms, completion chimes, and web/native lifecycle bridges.
- **Habits, Goals & Progress Hub:** Habit streak tracking, goal pace burn-up, momentum curve, orbital rings, life-balance radar, and year-in-pixels charts powered by `fl_chart`.
- **Assistant & Voice Capture:** Natural-language task parsing, voice braindump parsing (`speech_to_text` + `flutter_tts`), next-best-action suggestions, and ghost-task triage.
- **Knowledge Base & Document Vault:** Markdown notes (`flutter_markdown`), research link metadata previews, and local/web document storage.
- **Android Home-Screen Widgets:** Interactive home-screen widgets (`home_widget`) with deep-link routing (`orbito` MethodChannel) and background sync on resume.
- **Offline-First Cloud Sync:** Local persistence with **Hive** paired with bidirectional **Supabase** sync, conflict diff inspection, and JSON backup/restore.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework & Language** | Flutter (Dart `^3.12.1`) |
| **State Management & DI** | `flutter_bloc` / `bloc`, `equatable`, `get_it` |
| **Navigation** | `go_router` |
| **Local Storage** | `hive`, `hive_flutter`, `path_provider` |
| **Cloud Backend** | `supabase_flutter` |
| **Charts, Calendar & Voice** | `fl_chart`, `table_calendar`, `flutter_markdown`, `speech_to_text`, `flutter_tts` |
| **Platform Integration** | `home_widget` (Android interactive widgets) |

---

## Architecture

```text
lib/
├── app.dart                  # App lifecycle, widget deep-link handling & theme setup
├── main.dart                 # Service locator initialization & widget background callback
├── core/
│   ├── di/                   # get_it dependency injection
│   ├── network/              # Supabase client & auth wrapper
│   ├── router/               # GoRouter route definitions
│   ├── services/             # Focus timer, audio, alarms, undo, backup & home widgets
│   ├── storage/              # Hive local storage initialization & reload
│   ├── sync/                 # Offline-first Supabase sync manager
│   └── theme/                # Calm light/dark theme & palette
├── features/
│   ├── assistant/            # NLP task parser, voice braindump, next-best-action engine
│   ├── dashboard/            # Daily overview & quick capture
│   ├── focus/                # Focus timer & ambient soundscape controls
│   ├── goals/                # Goal tracking & milestone pacing
│   ├── habits/               # Habit cubit & streak tracking
│   ├── insights/             # Weekly/daily productivity insights
│   ├── knowledge_base/       # Markdown notes & workspace knowledge
│   ├── planner/              # Day-part Kanban, timeline & task editing
│   ├── progress/             # Charts (radar, burn-up, momentum, year-in-pixels)
│   ├── settings/             # Sync conflict diff, queue inspector, shortcuts & onboarding
│   └── vault/                # Cross-platform document vault
└── shared/                   # Reusable cards, command palette, ambient canvas & enums
```

---

## Getting Started

```bash
# 1. Install dependencies
flutter pub get

# 2. Run static analysis & automated tests
flutter analyze --no-fatal-infos
flutter test

# 3. Run the app (offline-first works immediately; pass Supabase keys for cloud sync)
flutter run \
  --dart-define=SUPABASE_URL=your_supabase_url \
  --dart-define=SUPABASE_ANON_KEY=your_supabase_anon_key
```

---

## CI/CD & Deployment

Every push to `main` or `master` runs [`.github/workflows/deploy-pages.yml`](.github/workflows/deploy-pages.yml) to verify `flutter analyze`, execute the `flutter test` suite, build the release web bundle, and deploy automatically to GitHub Pages.
