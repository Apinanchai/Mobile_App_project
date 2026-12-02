# Dorm Kitchen

A recipe app for university students who cook in their dorm rooms. Find dishes you can make with the equipment you have, compare them by cost, save favourites, and share your own recipes.

Team project for a mobile app development course at Mae Fah Luang University.

| Home feed | Recipe detail | Dark theme |
|---|---|---|
| ![Home feed](docs/screenshots/dk-home.jpg) | ![Recipe detail](docs/screenshots/dk-recipe.jpg) | ![Dark theme](docs/screenshots/dk-dark.jpg) |

*Screens from the UI design (`UI_wireframe/`, 30 screens). The design also covers an English version and a dark theme, which are not built in the app yet.*

## Features

- Register, log in, and stay signed in with JWT
- Browse and search recipes, filter by equipment and category, sort by cost
- Create, edit and delete your own recipes step by step, with photos
- Favourites, likes, threaded comments and notifications
- Report a recipe or comment
- Admin dashboard: manage recipes, users and roles, review reports

## Architecture

```
Flutter app ──HTTP/JSON──▶ Express route → requireAuth (JWT) → requireRole / requireRecipeOwner
                                         → controller → model → MySQL
```

| Part | Tech |
|---|---|
| Mobile app | Flutter (Dart), `http`, `image_picker` |
| API | Node.js 18+, Express, MVC structure, 49 REST endpoints |
| Database | MySQL 8 / MariaDB (XAMPP works), 14 tables |
| Security | argon2id password hashing, JWT with server-side revocation, role-based access (user / admin), recipe ownership checks, rate limiting on login/register, Helmet |
| Tests | 253 backend tests with Jest + Supertest (115 unit, 138 API against a separate test database), Flutter widget tests, Postman collection |

## Project structure

```
Dorm_Kitchen/dorm_kitchen/   Flutter app (lib/screens, lib/services, test/)
backend/                     Express API (src/, database/, tests/, postman/)
UI_wireframe/                UI design screens (PDF)
```

The backend has its own detailed README (in Thai) with every endpoint, error code and request format: [`backend/README.md`](backend/README.md).

## Run it locally

**Backend** (needs Node.js 18+ and MySQL 8 or XAMPP)

```bash
cd backend
npm install
cp .env.example .env      # then set DB_USER, DB_PASSWORD and a long JWT_SECRET
npm run db:setup          # creates the dorm_kitchen database with sample data
npm run dev               # http://localhost:3000/api
```

**App**

```bash
cd Dorm_Kitchen/dorm_kitchen
flutter pub get
flutter run
```

On the Android emulator the app reaches the API at `10.0.2.2:3000`. On a real phone, set `PUBLIC_URL` in `backend/.env` to your computer's LAN address.

Sample accounts are listed in [`backend/README.md`](backend/README.md). All of them use test-only passwords.

## Tests

```bash
cd backend
npm test             # all 253 tests
npm run test:unit    # unit tests, no database needed
npm run test:api     # API tests, uses a separate dorm_kitchen_test database

cd ../Dorm_Kitchen/dorm_kitchen
flutter test
```
