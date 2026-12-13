const db = require('../config/db');
async function query(sql, params = [], connection = db) { const [result] = await (connection || db).query(sql, params); return result; }
async function transaction(action) {
  const c = await db.getConnection();
  try { await c.beginTransaction(); const result = await action(c); await c.commit(); return result; }
  catch (e) { await c.rollback(); throw e; } finally { c.release(); }
}
module.exports = { query, transaction, db };
