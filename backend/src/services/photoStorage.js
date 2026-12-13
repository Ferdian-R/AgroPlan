const fs = require('fs/promises');
const path = require('path');
const { S3Client, PutObjectCommand, GetObjectCommand, DeleteObjectCommand } = require('@aws-sdk/client-s3');
const { fail } = require('../middleware/errors');

const dir = path.resolve(process.env.AGROPLAN_UPLOAD_DIR || path.resolve(__dirname, '../../uploads'));
const safePath = name => /^[a-f0-9]{32}\.(jpg|png|webp)$/.test(name || '') ? path.join(dir, name) : null;
let client;
let clientOverride;

function bucketConfig() {
  const mode = process.env.PHOTO_STORAGE || 'local';
  if (mode === 'local') return null;
  if (mode !== 's3') throw new Error('PHOTO_STORAGE harus local atau s3.');
  const { S3_BUCKET, S3_ENDPOINT, S3_REGION, S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY } = process.env;
  if (![S3_BUCKET, S3_ENDPOINT, S3_REGION, S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY].every(Boolean)) {
    throw new Error('Konfigurasi penyimpanan foto S3 belum lengkap.');
  }
  if (!client) client = new S3Client({
    region: S3_REGION, endpoint: S3_ENDPOINT,
    credentials: { accessKeyId: S3_ACCESS_KEY_ID, secretAccessKey: S3_SECRET_ACCESS_KEY },
  });
  return { bucket: S3_BUCKET, client: clientOverride || client };
}

async function put(name, bytes, contentType) {
  if (!safePath(name)) throw new Error('Nama foto tidak valid.');
  const config = bucketConfig();
  if (config) {
    await config.client.send(new PutObjectCommand({ Bucket: config.bucket, Key: name, Body: bytes, ContentType: contentType }));
  } else {
    await fs.mkdir(dir, { recursive: true });
    await fs.writeFile(safePath(name), bytes, { flag: 'wx' });
  }
}

async function read(name) {
  const target = safePath(name);
  if (!target) fail(404, 'Foto tidak ditemukan.');
  const config = bucketConfig();
  if (!config) {
    try { await fs.access(target); } catch (err) {
      if (err.code === 'ENOENT') fail(404, 'Foto tidak ditemukan.');
      throw err;
    }
    return target;
  }
  try {
    const object = await config.client.send(new GetObjectCommand({ Bucket: config.bucket, Key: name }));
    return { data: Buffer.from(await object.Body.transformToByteArray()), name };
  } catch (err) {
    if (err.name === 'NoSuchKey' || err.$metadata?.httpStatusCode === 404) fail(404, 'Foto tidak ditemukan.');
    throw err;
  }
}

async function remove(name) {
  if (!safePath(name)) return;
  const config = bucketConfig();
  try {
    if (config) await config.client.send(new DeleteObjectCommand({ Bucket: config.bucket, Key: name }));
    else await fs.unlink(safePath(name));
  } catch (err) {
    if (err.code !== 'ENOENT') console.error('Gagal membersihkan foto:', err.name || err.code);
  }
}

exports.put = put;
exports.read = read;
exports.remove = remove;
exports.safePath = safePath;
exports.setClientForTest = value => { clientOverride = value; };
