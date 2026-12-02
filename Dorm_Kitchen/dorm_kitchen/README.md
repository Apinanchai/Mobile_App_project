# Dorm Kitchen – Flutter app

The mobile app for Dorm Kitchen. See the [main README](../../README.md) for the overview, architecture and how to run the backend.

```bash
flutter pub get
flutter run      # Android emulator uses http://10.0.2.2:3000/api by default
flutter test
```

Code layout:
- `lib/screens/` – screens and the small stores that hold screen state
- `lib/services/` – API client, session (JWT), lookups and data mapping
- `test/` – widget tests for login, register, home, recipe detail, add recipe, favourites and profile
