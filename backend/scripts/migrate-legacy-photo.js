require('dotenv').config();
const mysql = require('mysql2/promise');
const fs = require('fs/promises');
const path = require('path');
const crypto = require('crypto');

async function main() {
  const id = process.argv[2];
  if (!process.env.DB_NAME || !/^\d+$/.test(id || '') || !Number.isSafeInteger(Number(id)) || Number(id) < 1) throw new Error('Gunakan: npm run photo:migrate -- ID_LAPORAN; DB_NAME harus eksplisit.');
  const dir = path.resolve(__dirname, '../uploads');
  const db = await mysql.createConnection({host:process.env.DB_HOST||'127.0.0.1',port:Number(process.env.DB_PORT||3306),user:process.env.DB_USER||'root',password:process.env.DB_PASSWORD||'',database:process.env.DB_NAME});
  let target;
  try {
    await db.beginTransaction();
    const [rows] = await db.query('SELECT foto_url FROM laporan_kondisi WHERE id_laporan=? FOR UPDATE',[Number(id)]);
    if (!rows.length) throw new Error('Laporan tidak ditemukan.');
    const old = rows[0].foto_url;
    if (typeof old !== 'string' || !/^\/uploads\/foto-[0-9]+-[0-9]+\.(jpg|jpeg|png|webp)$/i.test(old)) throw new Error('Path lama bukan format upload lokal yang dikenali; tidak ada perubahan.');
    const source = path.join(dir, path.basename(old)); const realDir=await fs.realpath(dir); const realSource=await fs.realpath(source);
    if (path.dirname(realSource).toLowerCase() !== realDir.toLowerCase()) throw new Error('Path foto di luar direktori upload.');
    const data=await fs.readFile(realSource); if (data.length > 5*1024*1024) throw new Error('Foto terlalu besar.');
    let ext;if(data.length>=3&&data[0]===255&&data[1]===216&&data[2]===255)ext='jpg';else if(data.length>=8&&data.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])))ext='png';else if(data.length>=12&&data.toString('ascii',0,4)==='RIFF'&&data.toString('ascii',8,12)==='WEBP')ext='webp';else throw new Error('Isi foto bukan JPEG, PNG, atau WebP.');
    const name=crypto.randomBytes(16).toString('hex')+'.'+ext;target=path.join(dir,name);
    await fs.writeFile(target,data,{flag:'wx'});
    await db.query('UPDATE laporan_kondisi SET foto_url=? WHERE id_laporan=?',[name,Number(id)]);
    await db.commit();target=null;
    console.log('Foto dimigrasikan. Foto lama dipertahankan untuk backup.');
  } catch(e) { await db.rollback(); if(target) await fs.unlink(target).catch(()=>{}); throw e; }
  finally { await db.end(); }
}
main().catch(e=>{console.error('Migrasi gagal:',e.message);process.exitCode=1;});
