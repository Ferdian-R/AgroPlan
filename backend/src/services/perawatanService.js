const queries = require('../repositories/perawatanQueries');
const { query, transaction } = require('../repositories/store');
const v = require('./validation');
const { fail } = require('../middleware/errors');

exports.list = async (user, filters) => {
  let sql = queries.selectJadwalPerawatan1;
  const params = [user];
  if (filters.id_lahan) {
    sql += queries.andJ1;
    params.push(v.id(filters.id_lahan));
  }
  if (filters.id_siklus) {
    sql += queries.andJ2;
    params.push(v.id(filters.id_siklus));
  }
  if (filters.status && filters.status !== 'Semua') {
    sql += queries.andJ3;
    params.push(v.choice(filters.status, 'Status', ['Belum', 'Selesai', 'Ditunda']));
  }
  return query(sql + queries.orderBy1, params);
};

exports.get = async (user, id) => {
  const rows = await query(queries.selectJadwalPerawatan1 + queries.andId, [user, v.id(id)]);
  if (!rows.length) fail(404, 'Jadwal tidak ditemukan.');
  return rows[0];
};

exports.update = async (user, id, body) => {
  const old = await exports.get(user, id);
  if (body.id_lahan !== undefined && v.id(body.id_lahan) !== old.id_lahan) {
    fail(400, 'Lahan jadwal tidak dapat diubah.');
  }

  const name = v.text(body.nama_kegiatan ?? old.nama_kegiatan, 'Nama kegiatan', 100);
  const kind = v.text(body.jenis_perawatan ?? old.jenis_perawatan, 'Jenis', 100);
  const date = v.date(body.tanggal_pelaksanaan ?? old.tanggal_pelaksanaan, 'Tanggal');
  const note = body.catatan === undefined ? old.catatan : v.text(body.catatan, 'Catatan', 10000, true);

  await query(queries.updateDetail, [name, kind, date, note, v.id(id), user]);
  return exports.get(user, id);
};

exports.create = async (user, body) => {
  const land = v.id(body.id_lahan);
  const cycle = v.id(body.id_siklus);
  const name = v.text(body.nama_kegiatan, 'Nama kegiatan', 100);
  const kind = v.text(body.jenis_perawatan, 'Jenis', 100, true) || name;
  const date = v.date(body.tanggal_pelaksanaan, 'Tanggal');
  const note = v.text(body.catatan, 'Catatan', 10000, true);

  return transaction(async (connection) => {
    const rows = await query(queries.selectSiklusTanam1, [cycle, land, user, 'Berjalan'], connection);
    if (!rows.length) fail(404, 'Siklus aktif tidak ditemukan.');
    const result = await query(
      queries.insertJadwalPerawatan1,
      [cycle, land, name, kind, date, note],
      connection
    );
    return { id_jadwal: result.insertId };
  });
};

exports.status = async (user, id, body) => {
  const status = v.choice(body.status_pelaksanaan, 'Status', ['Belum', 'Selesai', 'Ditunda']);
  const tanggalTunda = status === 'Ditunda' ? v.date(body.tanggal_ditunda, 'Tanggal tunda') : null;
  const result = await query(queries.updateJadwalPerawatan1, [status, tanggalTunda, v.id(id), user]);
  if (!result.affectedRows) fail(404, 'Jadwal tidak ditemukan.');
};

exports.remove = async (user, id) => {
  const result = await query(queries.deleteJadwalPerawatan1, [v.id(id), user]);
  if (!result.affectedRows) fail(404, 'Jadwal tidak ditemukan.');
};

exports.estimasi = (user) => query(queries.selectLahan1, [user]);
