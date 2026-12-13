const crypto = require('crypto');
const store = require('../repositories/store');
const queries = require('../repositories/laporanQueries');
const photos = require('./laporanService');
const v = require('./validation');
const { fail } = require('../middleware/errors');

// Endpoint percobaan: laporan dan ID operasi ditulis dalam transaksi yang sama.
function createOfflineLaporanService(repository = store, photoStore = photos) {
  return async (user, body, file) => {
    if (!body || typeof body !== 'object' || Array.isArray(body)) fail(400, 'Data operasi tidak valid.');
    const op = body.operation_id;
    if (typeof op !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(op)) fail(400, 'ID operasi tidak valid.');
    const land = v.id(body.id_lahan), cycle = v.id(body.id_siklus);
    const date = v.date(body.tanggal_lapor, 'Tanggal laporan');
    const kind = v.text(body.jenis_kondisi, 'Kondisi', 50);
    const severity = v.choice(body.tingkat_keparahan, 'Tingkat keparahan', ['Rendah', 'Sedang', 'Tinggi']);
    const note = v.text(body.catatan, 'Catatan', 10000, true) || '';
    const photoHash = file ? crypto.createHash('sha256').update(file.buffer).digest('hex') : null;
    const hash = crypto.createHash('sha256').update(JSON.stringify({ type: 'laporan-baru', land, cycle, date, kind, severity, note, photoHash })).digest('hex');

    // Jika commit tidak pasti, foto tidak dihapus: mungkin sudah terhubung
    // ke laporan yang tersimpan. Pembersihan file yatim perlu rekonsiliasi.
    const photo = await photoStore.savePhoto(file);
    let reused = false;
    let rejectedBeforeCommit = false;
    let result;
    try {
      result = await repository.transaction(async (connection) => {
      try {
      const query = (sql, params) => repository.query(sql, params, connection);
      await query('INSERT INTO offline_operations (id_pengguna, operation_id, payload_hash) VALUES (?,?,?) ON DUPLICATE KEY UPDATE operation_id=operation_id', [user, op, hash]);
      const [operation] = await query('SELECT payload_hash, result_json FROM offline_operations WHERE id_pengguna=? AND operation_id=? FOR UPDATE', [user, op]);
      if (operation.payload_hash !== hash) fail(409, 'ID operasi sudah digunakan untuk perubahan lain.', 'OPERATION_ID_REUSED');
      if (operation.result_json != null) {
        reused = true;
        return typeof operation.result_json === 'string' ? JSON.parse(operation.result_json) : operation.result_json;
      }
      const [active] = await query(queries.selectSiklusTanam1, [cycle, land, user, 'Berjalan']);
      if (!active) fail(409, 'Lahan atau siklus aktif tidak tersedia. Laporan belum dikirim.', 'OFFLINE_CONFLICT');
      const inserted = await query(queries.insertLaporanKondisi1, [cycle, land, date, kind, severity, note, photo]);
      const [report] = await query(queries.selectLaporanKondisi1 + queries.andP3, [user, inserted.insertId]);
      await query('UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?', [JSON.stringify(report), user, op]);
      return report;
      } catch (error) {
        rejectedBeforeCommit = true;
        throw error;
      }
      });
    } catch (error) {
      if (rejectedBeforeCommit && photo) await photoStore.erase(photo);
      throw error;
    }
    if (reused && photo) await photoStore.erase(photo);
    return result;
  };
}

module.exports = { createOfflineLaporanService, create: createOfflineLaporanService() };
