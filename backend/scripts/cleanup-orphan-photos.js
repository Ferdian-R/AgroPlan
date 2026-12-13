require('dotenv').config();
const fs = require('fs/promises');
const path = require('path');

const PHOTO_NAME_RE = /^[a-f0-9]{32}\.(jpg|png|webp)$/;
const DEFAULT_GRACE_MS = 15 * 60 * 1000; // 15 menit agar upload aktif tidak ikut terhapus

function extractPhotosFromJson(raw, targetSet) {
  if (!raw) return;
  try {
    const parsed = typeof raw === 'string' ? JSON.parse(raw) : raw;
    if (parsed && typeof parsed === 'object') {
      if (typeof parsed.foto_lahan === 'string' && PHOTO_NAME_RE.test(parsed.foto_lahan)) {
        targetSet.add(parsed.foto_lahan);
      }
      if (typeof parsed.foto_url === 'string' && PHOTO_NAME_RE.test(parsed.foto_url)) {
        targetSet.add(parsed.foto_url);
      }
    }
  } catch (_) {}
}

/**
 * Rekonsiliasi & pembersihan file foto yatim di folder uploads/ yang tidak lagi
 * direferensikan oleh tabel lahan, laporan_kondisi, maupun offline_operations.
 */
async function reconcileOrphanPhotos({
  queryFn,
  uploadDir = path.resolve(process.env.AGROPLAN_UPLOAD_DIR || path.resolve(__dirname, '../uploads')),
  apply = false,
  minAgeMs = DEFAULT_GRACE_MS,
  now = Date.now(),
} = {}) {
  if (typeof queryFn !== 'function') {
    throw new TypeError('queryFn wajib disediakan untuk memeriksa referensi database.');
  }

  let entries;
  try {
    entries = await fs.readdir(uploadDir, { withFileTypes: true });
  } catch (err) {
    if (err.code === 'ENOENT') {
      return { scanned: 0, referenced: 0, orphansFound: 0, deleted: 0, skippedRecent: 0, files: [] };
    }
    throw err;
  }

  const candidateFiles = entries
    .filter((e) => e.isFile() && PHOTO_NAME_RE.test(e.name))
    .map((e) => e.name);

  const referenced = new Set();
  const lahanRows = await queryFn('SELECT foto_lahan FROM lahan WHERE foto_lahan IS NOT NULL');
  for (const row of lahanRows) {
    if (typeof row.foto_lahan === 'string') referenced.add(row.foto_lahan);
  }

  const laporanRows = await queryFn('SELECT foto_url FROM laporan_kondisi WHERE foto_url IS NOT NULL');
  for (const row of laporanRows) {
    if (typeof row.foto_url === 'string') referenced.add(row.foto_url);
  }

  try {
    const opRows = await queryFn(
      'SELECT result_json FROM offline_operations WHERE result_json IS NOT NULL'
    );
    for (const row of opRows) {
      extractPhotosFromJson(row.result_json, referenced);
    }
  } catch (_) {
    // Tabel offline_operations bersifat opsional pada instalasi lama sebelum migrasi 004.
  }

  const orphans = [];
  let skippedRecent = 0;

  for (const name of candidateFiles) {
    if (referenced.has(name)) continue;
    const fullPath = path.join(uploadDir, name);
    try {
      const stat = await fs.stat(fullPath);
      if (now - stat.mtimeMs < minAgeMs) {
        skippedRecent++;
        continue;
      }
      orphans.push(name);
    } catch (err) {
      if (err.code !== 'ENOENT') throw err;
    }
  }

  let deleted = 0;
  if (apply) {
    for (const name of orphans) {
      const fullPath = path.join(uploadDir, name);
      try {
        await fs.unlink(fullPath);
        deleted++;
      } catch (err) {
        if (err.code !== 'ENOENT') throw err;
      }
    }
  }

  return {
    scanned: candidateFiles.length,
    referenced: referenced.size,
    orphansFound: orphans.length,
    deleted,
    skippedRecent,
    files: orphans,
  };
}

async function main() {
  const apply = process.argv.includes('--apply');
  const store = require('../src/repositories/store');
  try {
    const result = await reconcileOrphanPhotos({
      queryFn: (sql, params) => store.query(sql, params),
      apply,
    });
    console.log(
      JSON.stringify(
        {
          mode: apply ? 'apply' : 'dry-run',
          ...result,
        },
        null,
        2
      )
    );
  } finally {
    await store.db.end();
  }
}

if (require.main === module) {
  main().catch((err) => {
    console.error('Gagal merekonsiliasi foto yatim:', err.message);
    process.exitCode = 1;
  });
}

module.exports = { reconcileOrphanPhotos };
