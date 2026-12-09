const { fail } = require('../middleware/errors');
function text(value, field, max, optional = false) {
  if (optional && (value === undefined || value === null || value === '')) return null;
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max) fail(400, `${field} tidak valid.`);
  return value.trim();
}
function id(value, field = 'ID') {
  if (!/^\d+$/.test(String(value)) || !Number.isSafeInteger(Number(value)) || Number(value) < 1) fail(400, `${field} tidak valid.`);
  return Number(value);
}
function number(value, field) {
  if (typeof value !== 'number' && (typeof value !== 'string' || !/^\d+(\.\d+)?$/.test(value))) fail(400, `${field} tidak valid.`);
  const n = Number(value); if (!Number.isFinite(n) || n <= 0) fail(400, `${field} harus positif.`); return n;
}
function decimal(value, field, maximum, scale) {
  const n = number(value, field);
  if (n > maximum || Math.abs(n * 10 ** scale - Math.round(n * 10 ** scale)) > 1e-7) {
    fail(400, `${field} melebihi batas atau ketelitian yang didukung.`);
  }
  return n;
}
function date(value, field) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value) || value < '1000-01-01') fail(400, `${field} harus YYYY-MM-DD dalam rentang MySQL.`);
  const d = new Date(`${value}T00:00:00Z`);
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== value) fail(400, `${field} tidak valid.`);
  return value;
}
function choice(value, field, choices) { if (!choices.includes(value)) fail(400, `${field} tidak valid.`); return value; }
module.exports = { text, id, number, decimal, date, choice };
