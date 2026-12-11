require('dotenv').config();
if (!process.env.JWT_SECRET || Buffer.byteLength(process.env.JWT_SECRET) < 32) {
  console.error('JWT_SECRET wajib diatur dengan minimal 32 byte acak.'); process.exit(1);
}
const db=require('./config/db');
const app=require('./app');
const authService=require('./services/authService');
const notificationScheduler=require('./services/notificationScheduler');
const port=Number(process.env.PORT || 3000);
async function start(){try{await db.query('SELECT 1');await authService.ensureAuthSchema(db);app.listen(port,'0.0.0.0',()=>{console.log(`AgroPlan API berjalan pada port ${port}`);notificationScheduler.startNotificationScheduler();});}catch(e){console.error('Tidak dapat terhubung ke MySQL:',e.message);process.exitCode=1;await db.end();}}
start();
