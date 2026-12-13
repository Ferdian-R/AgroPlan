process.env.JWT_SECRET='test-only-012345678901234567890123456789';
const {test,after}=require('node:test');const assert=require('node:assert/strict');
const jwt=require('jsonwebtoken');const bcrypt=require('bcryptjs');const store=require('../src/repositories/store');
const app=require('../src/app');const server=app.listen(0,'127.0.0.1');
after(async()=>{await new Promise(r=>server.close(r));await store.db.end();});
async function req(url,options={}){const r=await fetch(`http://127.0.0.1:${server.address().port}${url}`,options);return {status:r.status,body:await r.json()};}
const authorization=(id)=>({Authorization:`Bearer ${jwt.sign({},process.env.JWT_SECRET,{subject:String(id),expiresIn:'1h'})}`});
test('health dan token tidak valid, kedaluwarsa atau hilang',async()=>{assert.equal((await req('/api/health')).status,200);assert.equal((await req('/api/lahan')).status,401);assert.equal((await req('/api/lahan',{headers:{Authorization:'Bearer salah'}})).status,401);const expired=jwt.sign({},process.env.JWT_SECRET,{subject:'1',expiresIn:-1});assert.equal((await req('/api/lahan',{headers:{Authorization:`Bearer ${expired}`}})).status,401);});
test('body kosong ditolak sebagai input salah',async()=>{assert.equal((await req('/api/auth/register',{method:'POST'})).status,400);});
test('pendaftaran menolak kata sandi tanpa huruf besar, kecil, angka, atau simbol',async()=>{
 const headers={'Content-Type':'application/json'};
 for (const password of ['password123!', 'PASSWORD123!', 'Password!!!', 'Password123']) {
  const result=await req('/api/auth/register',{method:'POST',headers,body:JSON.stringify({nama:'Petani',email:'test@example.com',password})});
  assert.equal(result.status,400);
 }
});
test('registrasi menyimpan hash, verifikasi OTP, login memverifikasi sandi dan duplikasi ditolak',async()=>{
 const originalQuery=store.query;const originalTx=store.transaction;const emailService=require('../src/services/emailService');
 let saved;let savedOtp;emailService.setMailTransportForTest({sendMail:async(msg)=>{const m=String(msg.text).match(/\b(\d{6})\b/);savedOtp=m?m[1]:null;}});
 store.transaction=async(action)=>action({});
 store.query=async(sql,p)=>{
  if(sql.startsWith('SELECT id_pengguna,nama,email,nomor_hp,password'))return saved?[{...saved}]:[];
  if(sql.startsWith('INSERT INTO pengguna')){if(saved&&saved.email_verified===1){const e=new Error('duplicate');e.code='ER_DUP_ENTRY';throw e;}saved={id_pengguna:1,nama:p[0],email:p[1],password:p[2],nomor_hp:p[3],auth_provider:p[4],google_sub:p[5],email_verified:p[6]};return {insertId:1};}
  if(sql.startsWith('UPDATE auth_otp SET used_at = NOW() WHERE email'))return {affectedRows:0};
  if(sql.startsWith('INSERT INTO auth_otp')){saved._otpHash=p[2];return {insertId:1};}
  if(sql.startsWith('SELECT id_otp, email, tujuan, kode_hash'))return saved._otpHash?[{id_otp:1,email:p[0],tujuan:p[1],kode_hash:saved._otpHash,expires_at:new Date(Date.now()+600000),attempts:0}]:[];
  if(sql.startsWith('UPDATE auth_otp SET used_at = NOW() WHERE id_otp')){saved._otpHash=null;return {affectedRows:1};}
  if(sql.startsWith('UPDATE pengguna SET email_verified = 1')){saved.email_verified=1;return {affectedRows:1};}
  throw Error('unexpected: '+sql);
 };
 try{
  const body=JSON.stringify({nama:'Petani',email:'p@example.com',password:'Sandiku123!'});const headers={'Content-Type':'application/json'};
  assert.equal((await req('/api/auth/register',{method:'POST',headers,body})).status,201);
  assert.notEqual(saved.password,'Sandiku123!');assert.equal(await bcrypt.compare('Sandiku123!',saved.password),true);assert.equal(saved.email_verified,0);
  assert.equal((await req('/api/auth/login',{method:'POST',headers,body:JSON.stringify({email:'p@example.com',password:'Sandiku123!'})})).status,403);
  assert.equal((await req('/api/auth/verify-email',{method:'POST',headers,body:JSON.stringify({email:'p@example.com',otp:savedOtp})})).status,200);
  assert.equal((await req('/api/auth/register',{method:'POST',headers,body})).status,409);
  assert.equal((await req('/api/auth/login',{method:'POST',headers,body:JSON.stringify({email:'p@example.com',password:'salah'})})).status,401);
  assert.equal((await req('/api/auth/login',{method:'POST',headers,body:JSON.stringify({email:'p@example.com',password:'Sandiku123!'})})).status,200);
 }finally{store.query=originalQuery;store.transaction=originalTx;emailService.setMailTransportForTest(null);}
});
test('pemilik lain tidak dapat membaca lahan dan validasi input',async()=>{
 const original=store.query;store.query=async(sql,p)=>{assert.equal(p[1],2);return [];};
 try{const result=await req('/api/lahan/12',{headers:authorization(2)});assert.equal(result.status,404);}finally{store.query=original;}
 const invalid=await req('/api/lahan',{method:'POST',headers:{...authorization(1),'Content-Type':'application/json'},body:JSON.stringify({nama_lahan:'',lokasi:'A',luas_lahan:-1})});assert.equal(invalid.status,400);
});
test('transaksi rollback saat operasi gagal dan melepas koneksi',async()=>{
 const original=store.db.getConnection;const events=[];
 store.db.getConnection=async()=>({beginTransaction:async()=>events.push('begin'),commit:async()=>events.push('commit'),rollback:async()=>events.push('rollback'),release:()=>events.push('release')});
 try{await assert.rejects(store.transaction(async()=>{throw Error('gagal');}));assert.deepEqual(events,['begin','rollback','release']);}finally{store.db.getConnection=original;}
});
test('upload foto invalid ditolak tanpa menyimpan data',async()=>{
 const form=new FormData();form.set('id_lahan','1');form.set('id_siklus','1');form.set('tanggal_lapor','2026-01-01');form.set('jenis_kondisi','Normal');form.set('tingkat_keparahan','Sedang');form.set('foto',new Blob(['bukan gambar'],{type:'image/jpeg'}),'x.jpg');
 const result=await req('/api/laporan',{method:'POST',headers:authorization(1),body:form});assert.equal(result.status,400);
});
test('kegagalan filesystem tidak dilaporkan sebagai upload berhasil atau membocorkan detail',async()=>{
 const fs=require('fs/promises');const original=fs.mkdir;fs.mkdir=async()=>{throw Error('rahasia lokasi disk');};
 try{
  const form=new FormData();form.set('id_lahan','1');form.set('id_siklus','1');form.set('tanggal_lapor','2026-01-01');form.set('jenis_kondisi','Normal');form.set('tingkat_keparahan','Sedang');
  form.set('foto',new Blob([Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=','base64')],{type:'image/png'}),'x.png');
  const result=await req('/api/laporan',{method:'POST',headers:authorization(1),body:form});assert.equal(result.status,500);assert.doesNotMatch(JSON.stringify(result.body),/rahasia lokasi disk/);
 }finally{fs.mkdir=original;}
});
test('error database tidak membocorkan detail ke klien',async()=>{
 const original=store.query;store.query=async()=>{throw Error('rahasia database');};
 try{const result=await req('/api/lahan',{headers:authorization(1)});assert.equal(result.status,500);assert.doesNotMatch(JSON.stringify(result.body),/rahasia database/);}finally{store.query=original;}
});
test('membatasi percobaan autentikasi berulang',async()=>{
 let last;for(let i=0;i<21;i++){last=await req('/api/auth/login',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});}assert.equal(last.status,429);
});
