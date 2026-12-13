const { test } = require('node:test');
const assert = require('node:assert/strict');
const { PutObjectCommand, GetObjectCommand, DeleteObjectCommand } = require('@aws-sdk/client-s3');
const storage = require('../src/services/photoStorage');

test('bucket privat menyimpan, membaca, dan menghapus foto tanpa mengubah konten', async () => {
  const values = {
    PHOTO_STORAGE: 's3', S3_BUCKET: 'test-bucket', S3_ENDPOINT: 'https://storage.example.com',
    S3_REGION: 'auto', S3_ACCESS_KEY_ID: 'test', S3_SECRET_ACCESS_KEY: 'test',
  };
  const previous = Object.fromEntries(Object.keys(values).map(key => [key, process.env[key]]));
  Object.assign(process.env, values);
  const objects = new Map();
  storage.setClientForTest({ send: async command => {
    assert.equal(command.input.Bucket, 'test-bucket');
    if (command instanceof PutObjectCommand) objects.set(command.input.Key, command.input.Body);
    else if (command instanceof GetObjectCommand) {
      const bytes = objects.get(command.input.Key);
      if (!bytes) { const error = new Error('missing'); error.name = 'NoSuchKey'; throw error; }
      return { Body: { transformToByteArray: async () => bytes } };
    } else if (command instanceof DeleteObjectCommand) objects.delete(command.input.Key);
  }});
  try {
    const name = `${'a'.repeat(32)}.png`, bytes = Buffer.from('photo');
    await storage.put(name, bytes, 'image/png');
    assert.deepEqual((await storage.read(name)).data, bytes);
    await storage.remove(name);
    await assert.rejects(storage.read(name), err => err.status === 404 || err.statusCode === 404);
    await assert.rejects(storage.read('../other.png'));
  } finally {
    storage.setClientForTest(null);
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) delete process.env[key]; else process.env[key] = value;
    }
  }
});
