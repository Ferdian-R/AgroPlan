const queries = require('../repositories/panenQueries');
const { query, transaction } = require('../repositories/store');
const v = require('./validation');
const { fail } = require('../middleware/errors');

exports.list = (user) => query(queries.selectRiwayatPanen1, [user]);

exports.get = async (user, id) => {
  const rows = await query(queries.selectById, [user, v.id(id)]);
  if (!rows.length) fail(404, 'Panen tidak ditemukan.');
  return rows[0];
};

exports.create = async (user, body) => {
  const cycle = v.id(body.id_siklus);
  const land = v.id(body.id_lahan);
  const date = v.date(body.tanggal_panen, 'Tanggal panen');
  const hasil = v.decimal(body.jumlah_hasil_ton, 'Hasil panen', 99999.999, 3);
  const catatan = v.text(body.catatan, 'Catatan', 10000, true);

  return transaction(async (connection) => {
    const rows = await query(queries.selectSiklusTanam1, [cycle, land, user], connection);
    if (!rows.length) fail(404, 'Siklus tidak ditemukan.');

    const s = rows[0];
    if (s.status_siklus !== 'Berjalan') fail(409, 'Siklus sudah selesai.');
    if (date < (s.tanggal_tanam_aktual || s.tanggal_rencana_tanam)) {
      fail(400, 'Tanggal panen tidak boleh sebelum tanggal tanam.');
    }
    if (s.produktivitas_referensi == null) {
      fail(409, 'Referensi produktivitas tidak tersedia.');
    }

    const estimasi = Number((Number(s.luas_lahan) * Number(s.produktivitas_referensi)).toFixed(3));
    if (estimasi > 99999.999) {
      fail(409, 'Estimasi melebihi kapasitas penyimpanan panen.');
    }

    const result = await query(
      queries.insertRiwayatPanen1,
      [cycle, land, s.nama_lahan, s.komoditas, s.luas_lahan, date, hasil, estimasi, catatan],
      connection
    );
    await query(queries.updateSiklusTanam1, [cycle], connection);

    return {
      id_panen: result.insertId,
      id_siklus: cycle,
      id_lahan: land,
      estimasi_hasil_ton: estimasi,
    };
  });
};
