const crypto = require('crypto');
const queries = require('../repositories/laporanQueries');
const photoStorage = require('./photoStorage');
const { query, transaction } = require('../repositories/store');
const v = require('./validation');
const { fail } = require('../middleware/errors');

const select = queries.selectLaporanKondisi1;
const erase = photoStorage.remove;

/** Memvalidasi magic bytes JPEG/PNG/WebP dan menyimpan foto dengan nama acak. */
async function savePhoto(file) {
  if (!file) return null;
  const b = file.buffer;
  let ext;
  if (b.length >= 3 && b[0] === 255 && b[1] === 216 && b[2] === 255) {
    ext = 'jpg';
  } else if (b.length >= 8 && b.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
    ext = 'png';
  } else if (
    b.length >= 12 &&
    b.toString('ascii', 0, 4) === 'RIFF' &&
    b.toString('ascii', 8, 12) === 'WEBP'
  ) {
    ext = 'webp';
  } else {
    fail(400, 'Isi foto harus JPEG, PNG, atau WebP.');
  }

  const expectedMime = { jpg: 'image/jpeg', png: 'image/png', webp: 'image/webp' }[ext];
  if (file.mimetype !== expectedMime) {
    fail(400, 'Jenis foto tidak sesuai isi.');
  }

  const name = `${crypto.randomBytes(16).toString('hex')}.${ext}`;
  await photoStorage.put(name, b, file.mimetype);
  return name;
}

function parseFields(body, old = {}) {
  return {
    tanggal: v.date(body.tanggal_lapor ?? old.tanggal_lapor, 'Tanggal laporan'),
    jenis: v.text(body.jenis_kondisi ?? old.jenis_kondisi, 'Kondisi', 50),
    parah: v.choice(
      body.tingkat_keparahan ?? old.tingkat_keparahan,
      'Tingkat keparahan',
      ['Rendah', 'Sedang', 'Tinggi']
    ),
    catatan: v.text(body.catatan ?? old.catatan, 'Catatan', 10000, true) || '',
  };
}

exports.erase = erase;
exports.savePhoto = savePhoto;

exports.list = async (user, filters) => {
  let sql = select;
  const params = [user];
  if (filters.id_lahan) {
    sql += queries.andP1;
    params.push(v.id(filters.id_lahan));
  }
  if (filters.id_siklus) {
    sql += queries.andP2;
    params.push(v.id(filters.id_siklus));
  }
  return query(sql + queries.orderBy1, params);
};

async function get(user, id, connection) {
  const rows = await query(
    select + queries.andP3 + (connection ? queries.forUpdate1 : ''),
    [user, v.id(id)],
    connection
  );
  if (!rows.length) fail(404, 'Laporan tidak ditemukan.');
  return rows[0];
}
exports.get = get;

exports.create = async (user, body, file) => {
  const land = v.id(body.id_lahan);
  const cycle = v.id(body.id_siklus);
  const fields = parseFields(body);
  let name = null;

  try {
    name = await savePhoto(file);
    return await transaction(async (connection) => {
      const rows = await query(queries.selectSiklusTanam1, [cycle, land, user, 'Berjalan'], connection);
      if (!rows.length) fail(404, 'Siklus aktif tidak ditemukan.');
      const result = await query(
        queries.insertLaporanKondisi1,
        [cycle, land, fields.tanggal, fields.jenis, fields.parah, fields.catatan, name],
        connection
      );
      return get(user, result.insertId, connection);
    });
  } catch (err) {
    await erase(name);
    throw err;
  }
};

exports.update = async (user, id, body, file) => {
  let name = null;
  let oldName = null;

  try {
    name = await savePhoto(file);
    const result = await transaction(async (connection) => {
      const old = await get(user, id, connection);
      oldName = old.foto_url;
      const fields = parseFields(body, old);
      const shouldRemove = body.hapus_foto === 'true' || body.hapus_foto === true;
      const photo = name || (shouldRemove ? null : oldName);

      await query(
        queries.updateLaporanKondisi1,
        [fields.tanggal, fields.jenis, fields.parah, fields.catatan, photo, v.id(id)],
        connection
      );
      return get(user, id, connection);
    });

    if (oldName && oldName !== result.foto_url) {
      await erase(oldName);
    }
    return result;
  } catch (err) {
    await erase(name);
    throw err;
  }
};

exports.remove = async (user, id) => {
  const old = await transaction(async (connection) => {
    const row = await get(user, id, connection);
    await query(queries.deleteLaporanKondisi1, [v.id(id)], connection);
    return row;
  });
  await erase(old.foto_url);
};

exports.photo = async (user, id) => {
  const row = await get(user, id);
  return photoStorage.read(row.foto_url);
};
