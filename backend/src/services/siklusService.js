const queries = require('../repositories/siklusQueries');
const { query, transaction } = require('../repositories/store');
const v=require('./validation'); const { fail }=require('../middleware/errors');
const owned=queries.selectSiklusTanam1;
exports.list=async(user,filters)=>{ let sql=queries.selectSiklusTanam2; const p=[user]; if(filters.id_lahan){sql+=queries.andS1;p.push(v.id(filters.id_lahan));} if(filters.status){sql+=queries.andS2;p.push(v.choice(filters.status,'Status',['Berjalan','Selesai']));} return query(sql+queries.orderBy1,p); };
exports.create=async(user,b)=>{
  const land=v.id(b.id_lahan), komoditas=v.text(b.komoditas,'Komoditas',50), rencana=v.date(b.tanggal_rencana_tanam,'Tanggal rencana'), aktual=b.tanggal_tanam_aktual ? v.date(b.tanggal_tanam_aktual,'Tanggal aktual') : null, catatan=v.text(b.catatan,'Catatan',10000,true);
  return transaction(async c=>{
    const lahan=await query(queries.selectLahan1,[land,user],c); if(!lahan.length) fail(404,'Lahan tidak ditemukan.');
    const ref=await query(queries.selectReferensiKomoditas1,[komoditas],c); if(!ref.length) fail(400,'Komoditas tidak didukung.');
    const result=await query(queries.insertSiklusTanam1,[land,ref[0].nama_komoditas,rencana,aktual,catatan],c);
    await query(queries.insertJadwalPerawatan1,[result.insertId,land,aktual||rencana,ref[0].id_komoditas],c);
    return (await query(owned,[result.insertId,user],c))[0];
  });
};
exports.finish=async(user,id)=>{ const r=await query(queries.updateSiklusTanam1,[v.id(id),user]); if(!r.affectedRows) fail(404,'Siklus tidak ditemukan.'); };
exports.changeDate=async(user,id,b)=>{ const t=v.date(b.tanggal_tanam_baru,'Tanggal tanam'); return transaction(async c=>{ const rows=await query(owned+queries.forUpdate1,[v.id(id),user],c);if(!rows.length)fail(404,'Siklus tidak ditemukan.'); if(rows[0].status_siklus!=='Berjalan')fail(409,'Tanggal siklus yang sudah selesai tidak dapat diubah.'); await query(queries.updateSiklusTanam2,[t,t,id],c); await query(queries.updateJadwalPerawatan1,[t,id],c); return (await query(owned,[id,user],c))[0]; }); };
exports.owned=owned;
