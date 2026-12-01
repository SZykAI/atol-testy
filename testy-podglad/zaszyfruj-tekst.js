// Szyfruje krotki tekst (argument) kluczem publicznym; wypisuje base64. Odczyt tylko kluczem prywatnym wlasciciela.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const zamkniety = crypto.publicEncrypt({
  key: fs.readFileSync(path.join(__dirname, '..', 'testy-vm', 'klucz-publiczny.pem')),
  padding: crypto.constants.RSA_PKCS1_OAEP_PADDING, oaepHash: 'sha256'
}, Buffer.from(process.argv[2], 'utf8'));
console.log(zamkniety.toString('base64'));
