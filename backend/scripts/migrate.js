require('dotenv').config();
const fs = require('fs/promises');
const path = require('path');
const mysql = require('mysql2/promise');
const { ensureAuthSchema } = require('../src/services/authService');

/**
 * Menjalankan seluruh migrasi SQL (001..004) dan seed referensi secara idempoten
 * pada database target yang dikonfigurasi di .env.
 */
async function runMigrations() {
  const dbName = process.env.DB_NAME || 'agroplan_db';
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST || '127.0.0.1',
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    multipleStatements: true,
    dateStrings: true,
    ...(String(process.env.DB_SSL || '').toLowerCase() === 'true' ? {
      ssl: { rejectUnauthorized: String(process.env.DB_SSL_REJECT_UNAUTHORIZED || 'true').toLowerCase() !== 'false' },
    } : {}),
  });

  try {
    if (process.env.DB_SKIP_CREATE !== 'true') {
      await conn.query(`CREATE DATABASE IF NOT EXISTS \`${dbName.replace(/`/g, '')}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
    }
    await conn.changeUser({ database: dbName });

    const migrationsDir = path.resolve(__dirname, '../database/migrations');
    for (const file of ['001_initial.sql', '002_fcm_notifications.sql', '004_offline_operations.sql']) {
      const sql = await fs.readFile(path.join(migrationsDir, file), 'utf8');
      await conn.query(sql);
      console.log(`✔ Migrasi diterapkan: ${file}`);
    }

    // 003_auth_verification menggunakan ALTER TABLE; ensureAuthSchema memeriksa kolom/indeks secara idempoten
    await ensureAuthSchema(conn);
    console.log('✔ Migrasi diterapkan: 003_auth_verification (idempotent schema check)');

    const seedPath = path.resolve(__dirname, '../database/seeds/001_referensi.sql');
    const seedSql = await fs.readFile(seedPath, 'utf8');
    await conn.query(seedSql);
    console.log('✔ Seed referensi komoditas & template jadwal diselaraskan');
  } finally {
    await conn.end();
  }
}

if (require.main === module) {
  runMigrations().catch((err) => {
    console.error('Gagal menjalankan migrasi database:', err.message);
    process.exitCode = 1;
  });
}

module.exports = { runMigrations };
