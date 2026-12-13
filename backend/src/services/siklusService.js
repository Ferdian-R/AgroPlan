const queries = require('../repositories/siklusQueries');
const { query, transaction } = require('../repositories/store');
const validation = require('./validation');
const { fail } = require('../middleware/errors');

const owned = queries.selectSiklusTanam1;

exports.list = async (user, filters) => {
  let sql = queries.selectSiklusTanam2;
  const params = [user];
  if (filters.id_lahan) {
    sql += queries.andS1;
    params.push(validation.id(filters.id_lahan));
  }
  if (filters.status) {
    sql += queries.andS2;
    params.push(validation.choice(filters.status, 'Status', ['Berjalan', 'Selesai']));
  }
  return query(sql + queries.orderBy1, params);
};

exports.create = async (user, body) => {
  const land = validation.id(body.id_lahan);
  const komoditas = validation.text(body.komoditas, 'Komoditas', 50);
  const rencana = validation.date(body.tanggal_rencana_tanam, 'Tanggal rencana');
  const aktual = body.tanggal_tanam_aktual
    ? validation.date(body.tanggal_tanam_aktual, 'Tanggal aktual')
    : null;
  const catatan = validation.text(body.catatan, 'Catatan', 10000, true);

  return transaction(async (connection) => {
    const lahan = await query(queries.selectLahan1, [land, user], connection);
    if (!lahan.length) fail(404, 'Lahan tidak ditemukan.');

    const referensi = await query(queries.selectReferensiKomoditas1, [komoditas], connection);
    if (!referensi.length) fail(400, 'Komoditas tidak didukung.');

    const result = await query(queries.insertSiklusTanam1,
      [land, referensi[0].nama_komoditas, rencana, aktual, catatan], connection);
    await query(queries.insertJadwalPerawatan1,
      [result.insertId, land, aktual || rencana, referensi[0].id_komoditas], connection);
    return (await query(owned, [result.insertId, user], connection))[0];
  });
};

exports.finish = async (user, id) => {
  const result = await query(queries.updateSiklusTanam1, [validation.id(id), user]);
  if (!result.affectedRows) fail(404, 'Siklus tidak ditemukan.');
};

exports.changeDate = async (user, id, body) => {
  const tanggal = validation.date(body.tanggal_tanam_baru, 'Tanggal tanam');
  return transaction(async (connection) => {
    const rows = await query(owned + queries.forUpdate1, [validation.id(id), user], connection);
    if (!rows.length) fail(404, 'Siklus tidak ditemukan.');

    const siklus = rows[0];
    if (siklus.status_siklus !== 'Berjalan') {
      fail(409, 'Tanggal siklus yang sudah selesai tidak dapat diubah.');
    }
    if (siklus.tanggal_rencana_tanam === tanggal &&
        (!siklus.tanggal_tanam_aktual || siklus.tanggal_tanam_aktual === tanggal)) {
      return siklus;
    }

    // Simpan perubahan siklus dan penyesuaian jadwal dalam transaksi yang sama.
    await query(queries.updateSiklusTanam2, [tanggal, tanggal, id], connection);
    await query(queries.updateJadwalPerawatan1, [tanggal, id], connection);
    return (await query(owned, [id, user], connection))[0];
  });
};

exports.owned = owned;
