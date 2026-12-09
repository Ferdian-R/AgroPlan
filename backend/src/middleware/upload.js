const multer = require('multer');

// File validation and durable storage are handled by laporanService.
module.exports = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
});
