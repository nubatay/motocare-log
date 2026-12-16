# MotoCare Log

A Flutter app that helps motorcycle riders track maintenance, mileage, and service reminders.

## Features
- Manage account (register, 30-day login session)
- Manage motorcycles (add, switch, edit, archive)
- Manage odometer (readings, daily distance, estimated mileage)
- Manage service records and service intervals
- Renewal dates, reminders, and expense summary

## Tech stack
- Flutter and Dart
- Supabase (PostgreSQL, Auth, row-level security)

## Development model
Incremental with a light Agile approach. See the task board for progress.

## Setup
1. Install Flutter and run `flutter pub get`.
2. Create a Supabase project and run the SQL schema.
3. Get the project URL and publishable key from your Supabase project settings.
   The publishable key (or legacy anon key) is intended for client apps; never
   use a service-role key in the app.
4. Pass both values at build/run time:

   ```sh
   flutter run -d chrome --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your_publishable_key
   flutter build apk --release --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your_publishable_key
   ```

   The app stops at startup with a clear error if either value is missing.
   Keep email confirmation enabled if desired; newly registered users without
   an immediate session are prompted to confirm their email before signing in.

## Status
In development for a school project, due Dec 4.
