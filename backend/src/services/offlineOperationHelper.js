const crypto = require('crypto');
const { fail } = require('../middleware/errors');

const UUID_V4_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/** Memvalidasi payload dasar dan operation_id UUID v4 untuk sinkronisasi offline. */
function validateOperationRequest(body) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    fail(400, 'Data operasi tidak valid.');
  }
  const operationId = body.operation_id;
  if (typeof operationId !== 'string' || !UUID_V4_RE.test(operationId)) {
    fail(400, 'ID operasi tidak valid.');
  }
  return operationId;
}

function hashPayload(value) {
  return crypto.createHash('sha256').update(JSON.stringify(value)).digest('hex');
}

function hashFileBuffer(file) {
  return file ? crypto.createHash('sha256').update(file.buffer).digest('hex') : null;
}

/**
 * Menjalankan operasi offline secara idempoten dalam satu transaksi database.
 * Retry dengan operation_id & isi identik mengembalikan hasil awal tanpa duplikasi.
 */
async function executeIdempotentTransaction({
  repository,
  user,
  operationId,
  payloadHash,
  execute,
  onRejectedInTransaction,
}) {
  return repository.transaction(async (connection) => {
    try {
      const query = (sql, params) => repository.query(sql, params, connection);
      await query(
        'INSERT INTO offline_operations (id_pengguna, operation_id, payload_hash) VALUES (?,?,?) ON DUPLICATE KEY UPDATE operation_id=operation_id',
        [user, operationId, payloadHash]
      );
      const [operation] = await query(
        'SELECT payload_hash, result_json FROM offline_operations WHERE id_pengguna=? AND operation_id=? FOR UPDATE',
        [user, operationId]
      );
      if (operation.payload_hash !== payloadHash) {
        fail(409, 'ID operasi sudah digunakan untuk perubahan lain.', 'OPERATION_ID_REUSED');
      }
      if (operation.result_json != null) {
        const cached = typeof operation.result_json === 'string'
          ? JSON.parse(operation.result_json)
          : operation.result_json;
        return { result: cached, reused: true };
      }
      const created = await execute(query);
      await query(
        'UPDATE offline_operations SET result_json=? WHERE id_pengguna=? AND operation_id=?',
        [JSON.stringify(created), user, operationId]
      );
      return { result: created, reused: false };
    } catch (error) {
      if (onRejectedInTransaction) onRejectedInTransaction();
      throw error;
    }
  });
}

/**
 * Menjalankan operasi offline dengan unggahan foto yang aman terhadap retry & rollback.
 */
async function executeIdempotentPhotoTransaction({
  repository,
  photoStore,
  user,
  operationId,
  payloadHash,
  file,
  execute,
}) {
  const photo = await photoStore.savePhoto(file);
  let rejectedBeforeCommit = false;
  let outcome;
  try {
    outcome = await executeIdempotentTransaction({
      repository,
      user,
      operationId,
      payloadHash,
      onRejectedInTransaction: () => {
        rejectedBeforeCommit = true;
      },
      execute: (query) => execute(query, photo),
    });
  } catch (error) {
    if (rejectedBeforeCommit && photo) {
      await photoStore.erase(photo);
    }
    throw error;
  }
  if (outcome.reused && photo) {
    await photoStore.erase(photo);
  }
  return outcome.result;
}

module.exports = {
  validateOperationRequest,
  hashPayload,
  hashFileBuffer,
  executeIdempotentTransaction,
  executeIdempotentPhotoTransaction,
};
