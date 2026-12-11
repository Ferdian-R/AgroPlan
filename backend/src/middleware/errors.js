class ApiError extends Error {
  constructor(status, message, errorCode = null) {
    super(message);
    this.status = status;
    this.errorCode = errorCode;
  }
}
const fail = (status, message, errorCode = null) => { throw new ApiError(status, message, errorCode); };
const asyncRoute = (handler) => (req, res, next) => Promise.resolve(handler(req, res, next)).catch(next);
function errorHandler(err, req, res, next) {
  if (err.code === 'ER_DUP_ENTRY') return res.status(409).json({ success: false, message: 'Data sudah ada.' });
  if (err.code === 'LIMIT_FILE_SIZE') return res.status(413).json({ success: false, message: 'Ukuran foto melebihi 5 MB.' });
  if (err.name === 'MulterError') return res.status(400).json({ success: false, message: 'Upload tidak valid.' });
  if (err.type === 'entity.parse.failed') return res.status(400).json({ success: false, message: 'JSON tidak valid.' });
  if (err.type === 'entity.too.large') return res.status(413).json({ success: false, message: 'Ukuran permintaan terlalu besar.' });
  if (err instanceof ApiError) {
    return res.status(err.status).json({
      success: false,
      message: err.message,
      ...(err.errorCode ? { code: err.errorCode } : {}),
    });
  }
  console.error('Backend error:', err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan internal server.' });
}
module.exports = { ApiError, fail, asyncRoute, errorHandler };
