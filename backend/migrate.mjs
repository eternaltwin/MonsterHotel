import pg from 'pg';
import { postgresDatabase } from './repository.mjs';
import { migrate } from './migrations.mjs';

const { DATABASE_URL } = process.env;
if (!DATABASE_URL) throw new Error('DATABASE_URL is required');
const pool = new pg.Pool({ connectionString: DATABASE_URL });
try {
  const count = await migrate(postgresDatabase(pool), new URL('./db/', import.meta.url));
  console.log(count ? `Applied migrations: ${count}` : 'Database schema is up to date');
} finally {
  await pool.end();
}
