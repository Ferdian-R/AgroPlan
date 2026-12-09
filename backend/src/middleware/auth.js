const jwt = require('jsonwebtoken');
const { ApiError } = require('./errors');
module.exports = function authenticate(req, res, next) {
  const match = /^Bearer\s+(\S+)$/i.exec(req.get('authorization') || '');
  if (!match) return next(new ApiError(401, 'Token diperlukan.'));
  try {
    const payload = jwt.verify(match[1], process.env.JWT_SECRET, { algorithms: ['HS256'] });
    const id = Number(payload.sub);
    if (!Number.isSafeInteger(id) || id < 1) throw new Error('invalid');
    req.userId = id; next();
  } catch (_) { next(new ApiError(401, 'Token tidak valid atau kedaluwarsa.')); }
};
