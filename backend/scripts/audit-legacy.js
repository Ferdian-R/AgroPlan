require('dotenv').config();
const mysql = require('mysql2/promise');

// Read-only inventory: never displays password values or modifies user data.
async function main() {
  if (!process.env.DB_NAME) throw new Error('DB_NAME harus ditentukan secara eksplisit.');
  const db = await mysql.createConnection({host: process.env.DB_HOST || '127.0.0.1',port:Number(process.env.DB_PORT||3306),user:process.env.DB_USER||'root',password:process.env.DB_PASSWORD||'',database:process.env.DB_NAME});
  try {
    const checks = {
      users_legacy_password: "SELECT COUNT(*) AS n FROM pengguna WHERE password NOT REGEXP '^[$]2[aby][$][0-9]{2}[$]'",
      reports_inconsistent: 'SELECT COUNT(*) AS n FROM laporan_kondisi p LEFT JOIN siklus_tanam s ON s.id_siklus=p.id_siklus AND s.id_lahan=p.id_lahan WHERE s.id_siklus IS NULL',
      schedules_inconsistent: 'SELECT COUNT(*) AS n FROM jadwal_perawatan j LEFT JOIN siklus_tanam s ON s.id_siklus=j.id_siklus AND s.id_lahan=j.id_lahan WHERE s.id_siklus IS NULL',
      harvests_inconsistent: 'SELECT COUNT(*) AS n FROM riwayat_panen p LEFT JOIN siklus_tanam s ON s.id_siklus=p.id_siklus AND s.id_lahan=p.id_lahan WHERE s.id_siklus IS NULL',
      reports_legacy_photo: "SELECT COUNT(*) AS n FROM laporan_kondisi WHERE foto_url IS NOT NULL AND foto_url NOT REGEXP '^[a-f0-9]{32}[.](jpg|png|webp)$'",
      duplicate_templates: 'SELECT COUNT(*) AS n FROM (SELECT id_komoditas,nama_kegiatan FROM template_jadwal GROUP BY id_komoditas,nama_kegiatan HAVING COUNT(*)>1) d',
    };
    for (const [label, sql] of Object.entries(checks)) { const [rows] = await db.query(sql); console.log(`${label}: ${rows[0].n}`); }
  } finally { await db.end(); }
}
main().catch(e=>{console.error('Audit gagal:',e.message);process.exitCode=1;});
