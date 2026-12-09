const queries = require('../repositories/lahanQueries');
const store = require('../repositories/store');
const query = (...args) => store.query(...args);
const { erase } = require('./laporanService');
const v = require('./validation');
const { fail } = require('../middleware/errors');
exports.list = (user) => query(queries.selectSiklusTanam1, ['Berjalan',user]);
exports.get = async (user,id) => { const rows = await query(queries.selectLahan1, [v.id(id),user]); if (!rows.length) fail(404,'Lahan tidak ditemukan.'); return rows[0]; };
exports.create = async (user,body) => {
  const nama=v.text(body.nama_lahan,'Nama lahan',100), lokasi=v.text(body.lokasi,'Lokasi',200), luas=v.decimal(body.luas_lahan,'Luas lahan',999999.99,2);
  const result=await query(queries.insertLahan1,[user,nama,lokasi,luas,v.text(body.jenis_tanah,'Jenis tanah',50,true)||'Aluvial',v.text(body.komoditas_utama,'Komoditas',50,true)||'Padi',v.text(body.deskripsi,'Deskripsi',10000,true)]);
  return exports.get(user,result.insertId);
};
exports.update = async (user,id,body) => {
  const old=await exports.get(user,id);
  const val=(key,field,max)=>body[key] === undefined ? old[key] : v.text(body[key],field,max);
  await query(queries.updateLahan1, [val('nama_lahan','Nama',100),val('lokasi','Lokasi',200),body.luas_lahan === undefined ? old.luas_lahan : v.decimal(body.luas_lahan,'Luas',999999.99,2),val('jenis_tanah','Jenis tanah',50),val('komoditas_utama','Komoditas',50),body.deskripsi === undefined ? old.deskripsi : v.text(body.deskripsi,'Deskripsi',10000,true),v.id(id),user]);
  return exports.get(user,id);
};
exports.remove = async (user,id) => { const photos=await store.transaction(async c=>{const rows=await query(queries.selectLahan2,[v.id(id),user],c);if(!rows.length)fail(404,'Lahan tidak ditemukan.');const files=await query(queries.selectLaporanKondisi1,[v.id(id)],c);await query(queries.deleteLahan1,[v.id(id),user],c);return files;});for(const file of photos)await erase(file.foto_url); };
