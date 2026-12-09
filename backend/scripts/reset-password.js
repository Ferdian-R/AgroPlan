require('dotenv').config();
const bcrypt = require('bcryptjs');
const mysql = require('mysql2/promise');
const { stdin, stdout } = process;

// Manual, explicit account recovery after the administrator verifies identity.
function promptPassword(label) {
  return new Promise((resolve, reject) => {
    stdout.write(label); let value = '';
    stdin.setRawMode(true); stdin.resume(); stdin.setEncoding('utf8');
    const onData = chunk => {
      for (const ch of chunk) {
        if (ch === '\u0003') { cleanup(); reject(new Error('Dibatalkan.')); return; }
        if (ch === '\r' || ch === '\n') { cleanup(); stdout.write('\n'); resolve(value); return; }
        if (ch === '\u007f' || ch === '\b') value = value.slice(0, -1);
        else if (ch >= ' ') value += ch;
      }
    };
    function cleanup() { stdin.removeListener('data', onData); stdin.setRawMode(false); stdin.pause(); }
    stdin.on('data', onData);
  });
}
async function main() {
  if (!stdin.isTTY || !process.env.DB_NAME) throw new Error('Terminal interaktif dan DB_NAME eksplisit diperlukan.');
  const id = process.argv[2];
  if (!/^\d+$/.test(id || '') || Number(id) < 1 || !Number.isSafeInteger(Number(id))) throw new Error('Gunakan: npm run password:reset -- ID_PENGGUNA');
  const password = await promptPassword(`Sandi baru untuk pengguna ${id}: `);
  const confirmation = await promptPassword('Ulangi sandi: ');
  if (password !== confirmation || !password.trim() || password.length < 8 || Buffer.byteLength(password, 'utf8') > 72) throw new Error('Sandi tidak sama atau tidak memenuhi syarat.');
  const hash = await bcrypt.hash(password, 12);
  const db = await mysql.createConnection({host:process.env.DB_HOST||'127.0.0.1',port:Number(process.env.DB_PORT||3306),user:process.env.DB_USER||'root',password:process.env.DB_PASSWORD||'',database:process.env.DB_NAME});
  try { const [result] = await db.query('UPDATE pengguna SET password=? WHERE id_pengguna=?', [hash, Number(id)]); if (!result.affectedRows) throw new Error('Pengguna tidak ditemukan.'); console.log('Sandi diperbarui.'); }
  finally { await db.end(); }
}
main().catch(e => { console.error('Reset gagal:', e.message); process.exitCode=1; });
