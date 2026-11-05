// Runs before every test file: point the app at a separate test database.
require('dotenv').config({ quiet: true });
process.env.NODE_ENV = 'test';
process.env.DB_NAME = process.env.DB_NAME_TEST || 'dorm_kitchen_test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret-please-change-0123456789';
