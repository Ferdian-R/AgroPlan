const queries = require('../repositories/laporanQueries');
const crypto=require('crypto'); const photoStorage=require('./photoStorage');
const {query,transaction}=require('../repositories/store'); const v=require('./validation'); const {fail}=require('../middleware/errors');
const select=queries.selectLaporanKondisi1;
const erase=photoStorage.remove;
exports.erase=erase;
exports.savePhoto=save;
exports.safePhotoPath=photoStorage.safePath;
async function save(file){if(!file)return null;const b=file.buffer;let ext;if(b.length>=3&&b[0]===255&&b[1]===216&&b[2]===255)ext='jpg';else if(b.length>=8&&b.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])))ext='png';else if(b.length>=12&&b.toString('ascii',0,4)==='RIFF'&&b.toString('ascii',8,12)==='WEBP')ext='webp';else fail(400,'Isi foto harus JPEG, PNG, atau WebP.');if(file.mimetype!==({jpg:'image/jpeg',png:'image/png',webp:'image/webp'})[ext])fail(400,'Jenis foto tidak sesuai isi.');const name=crypto.randomBytes(16).toString('hex')+'.'+ext;await photoStorage.put(name,b,file.mimetype);return name;}
exports.list=async(user,f)=>{let sql=select;const p=[user];if(f.id_lahan){sql+=queries.andP1;p.push(v.id(f.id_lahan));}if(f.id_siklus){sql+=queries.andP2;p.push(v.id(f.id_siklus));}return query(sql+queries.orderBy1,p);};
async function get(user,id,c){const rows=await query(select+queries.andP3+(c?queries.forUpdate1:''),[user,v.id(id)],c);if(!rows.length)fail(404,'Laporan tidak ditemukan.');return rows[0];}exports.get=get;
function fields(b,old={}){return {tanggal:v.date(b.tanggal_lapor??old.tanggal_lapor,'Tanggal laporan'),jenis:v.text(b.jenis_kondisi??old.jenis_kondisi,'Kondisi',50),parah:v.choice(b.tingkat_keparahan??old.tingkat_keparahan,'Tingkat keparahan',['Rendah','Sedang','Tinggi']),catatan:v.text(b.catatan??old.catatan,'Catatan',10000,true)||''};}
exports.create=async(user,b,file)=>{const land=v.id(b.id_lahan),cycle=v.id(b.id_siklus),f=fields(b);let name=null;try{name=await save(file);return await transaction(async c=>{const rows=await query(queries.selectSiklusTanam1,[cycle,land,user,'Berjalan'],c);if(!rows.length)fail(404,'Siklus aktif tidak ditemukan.');const result=await query(queries.insertLaporanKondisi1,[cycle,land,f.tanggal,f.jenis,f.parah,f.catatan,name],c);return get(user,result.insertId,c);});}catch(e){await erase(name);throw e;}};
exports.update=async(user,id,b,file)=>{let name=null,oldName=null;try{name=await save(file);const result=await transaction(async c=>{const old=await get(user,id,c);oldName=old.foto_url;const f=fields(b,old);const photo=name||(b.hapus_foto==='true'||b.hapus_foto===true?null:oldName);await query(queries.updateLaporanKondisi1,[f.tanggal,f.jenis,f.parah,f.catatan,photo,v.id(id)],c);return get(user,id,c);});if(oldName&&oldName!==result.foto_url)await erase(oldName);return result;}catch(e){await erase(name);throw e;}};
exports.remove=async(user,id)=>{const old=await transaction(async c=>{const row=await get(user,id,c);await query(queries.deleteLaporanKondisi1,[v.id(id)],c);return row;});await erase(old.foto_url);};
exports.photo=async(user,id)=>{const row=await get(user,id);return photoStorage.read(row.foto_url);};
