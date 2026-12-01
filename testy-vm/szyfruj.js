// Pakuje folder zrzuty i szyfruje go kluczem publicznym; odczytać może tylko posiadacz klucza prywatnego.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

execFileSync('tar', ['-cf', 'wyniki.tar', '-C', 'zrzuty', '.']);
const klucz = crypto.randomBytes(32), iv = crypto.randomBytes(12);
const szyfr = crypto.createCipheriv('aes-256-gcm', klucz, iv);
const dane = Buffer.concat([szyfr.update(fs.readFileSync('wyniki.tar')), szyfr.final()]);
const zamkniety = crypto.publicEncrypt({
  key: fs.readFileSync(path.join(__dirname, 'klucz-publiczny.pem')),
  padding: crypto.constants.RSA_PKCS1_OAEP_PADDING, oaepHash: 'sha256'
}, klucz);
const dlugosc = Buffer.alloc(4);
dlugosc.writeUInt32BE(zamkniety.length);
fs.writeFileSync('wyniki.enc', Buffer.concat([dlugosc, zamkniety, iv, szyfr.getAuthTag(), dane]));
fs.rmSync('wyniki.tar');
console.log('wyniki zaszyfrowane');
