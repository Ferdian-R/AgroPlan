const store = require('../repositories/store');
const queries = require('../repositories/perawatanQueries');
const v = require('./validation');
const { fail } = require('../middleware/errors');
const {
  validateOperationRequest,
  hashPayload,
  executeIdempotentTransaction,
} = require('./offlineOperationHelper');

function createOfflineJadwalService(repository = store) {
  return async (user, body) => {
    const operationId = validateOperationRequest(body);
    const id = v.id(body.id_jadwal);
    if (!body.sebelum || !body.perubahan) {
      fail(400, 'Data sebelum dan perubahan harus tersedia.');
    }

    const parseState = (data, includeDate) => {
      const status = v.choice(data.status_pelaksanaan, 'Status', ['Belum', 'Selesai', 'Ditunda']);
      return {
        status_pelaksanaan: status,
        tanggal_ditunda: status === 'Ditunda' ? v.date(data.tanggal_ditunda, 'Tanggal tunda') : null,
        ...(includeDate
          ? { tanggal_pelaksanaan: v.date(data.tanggal_pelaksanaan, 'Tanggal pelaksanaan') }
          : {}),
      };
    };

    const sebelum = parseState(body.sebelum, true);
    const perubahan = parseState(body.perubahan, false);
    const payloadHash = hashPayload({ type: 'jadwal-status', id, sebelum, perubahan });

    const { result } = await executeIdempotentTransaction({
      repository,
      user,
      operationId,
      payloadHash,
      execute: async (query) => {
        const [old] = await query(
          `${queries.selectJadwalPerawatan1}${queries.andId} FOR UPDATE`,
          [user, id]
        );
        if (
          !old ||
          old.status_pelaksanaan !== sebelum.status_pelaksanaan ||
          (old.tanggal_ditunda || null) !== sebelum.tanggal_ditunda ||
          old.tanggal_pelaksanaan !== sebelum.tanggal_pelaksanaan
        ) {
          fail(409, 'Jadwal telah berubah atau tidak tersedia. Perubahan belum diterapkan.', 'OFFLINE_CONFLICT');
        }
        await query(queries.updateJadwalPerawatan1, [
          perubahan.status_pelaksanaan,
          perubahan.tanggal_ditunda,
          id,
          user,
        ]);
        const [updated] = await query(queries.selectJadwalPerawatan1 + queries.andId, [user, id]);
        return updated;
      },
    });
    return result;
  };
}

module.exports = { createOfflineJadwalService, changeStatus: createOfflineJadwalService() };
