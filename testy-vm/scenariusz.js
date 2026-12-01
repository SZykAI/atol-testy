// Pełne pierwsze uruchomienie na czystym wirtualnym Windowsie: konfigurator krok po kroku, pobranie SZkrO,
// samouczek i kilka pytań do asystenta. Zrzut ekranu z każdego kroku, wyniki w logu.
const { spawn, execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const WYNIK = path.resolve('zrzuty');
const APKA = path.join(process.env.LOCALAPPDATA, 'Programs', 'wyspa', 'Atol.exe');
const PORT = 9400;
const czekaj = (ms) => new Promise((ok) => setTimeout(ok, ms));
const limit = (obietnica, ms, co) => Promise.race([obietnica, czekaj(ms).then(() => { throw new Error('brak odpowiedzi: ' + co); })]);
const poczatek = Date.now();
const log = (...a) => console.log('[' + Math.round((Date.now() - poczatek) / 1000) + ' s]', ...a);
const ps = (plik, ...a) => execFileSync('powershell', ['-NoProfile', '-File', path.join(__dirname, plik), ...a]).toString().trim();

let numerZrzutu = 0;
const zrzut = (nazwa) => { const p = path.join(WYNIK, String(++numerZrzutu).padStart(2, '0') + '-' + nazwa + '.png'); ps('zrzut.ps1', p); log('zrzut', path.basename(p)); };

async function strona(adres, sekundy = 60) {
  for (let i = 0; i < sekundy * 2; i++) {
    try {
      const s = (await (await fetch('http://127.0.0.1:' + PORT + '/json')).json()).find((x) => x.url.includes(adres));
      if (s) {
        const ws = new WebSocket(s.webSocketDebuggerUrl);
        await limit(new Promise((ok, nie) => { ws.onopen = ok; ws.onerror = () => nie(new Error('ws')); }), 5000, adres);
        let id = 0; const czeka = new Map();
        ws.onmessage = (m) => { const d = JSON.parse(m.data); if (czeka.has(d.id)) czeka.get(d.id)(d); };
        const wyslij = (method, params) => limit(new Promise((ok) => { czeka.set(++id, ok); ws.send(JSON.stringify({ id, method, params })); }), 15000, method);
        return {
          wylicz: async (expression) => {
            const o = (await wyslij('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true })).result;
            if (o.exceptionDetails) throw new Error(o.exceptionDetails.exception?.description || 'blad na stronie');
            return o.result.value;
          },
          obraz: async (nazwa) => fs.writeFileSync(path.join(WYNIK, nazwa + '.png'), Buffer.from((await wyslij('Page.captureScreenshot', {})).result.data, 'base64'))
        };
      }
    } catch (e) { /* jeszcze nie wstała */ }
    await czekaj(500);
  }
  throw new Error('brak strony ' + adres);
}

const dalej = async (start) => { await start.wylicz(`document.querySelector('.krok.aktywny [data-dalej]').click()`); await czekaj(1800); };

async function scenariusz() {
  const start = await strona('start.html');
  const wyspa = await strona('wyspa.html');
  await czekaj(6000);
  zrzut('powitanie');
  await dalej(start); zrzut('styl');
  await dalej(start); zrzut('moduly');
  await start.wylicz(`document.querySelector('input[data-modul="timer"]').click()`);
  await czekaj(1000); zrzut('moduly-z-minutnikiem');
  await dalej(start); zrzut('szkro-przed-pobraniem');

  await start.wylicz(`document.getElementById('szkro-pobierz').click()`);
  const odPobierania = Date.now();
  let poprzedni = '', zrobioneWTrakcie = false, stan;
  for (;;) {
    await czekaj(5000);
    stan = await start.wylicz(`window.start.stan()`);
    const p = stan.pobieranie, procent = p.razem ? Math.floor(100 * p.pobrane / p.razem) : 0;
    const opis = p.etap + ' ' + (p.co || '') + ' ' + Math.floor(procent / 10) * 10 + '%';
    if (opis !== poprzedni) log('pobieranie:', p.etap, p.co, procent + '%', p.blad || '');
    poprzedni = opis;
    if (!zrobioneWTrakcie && p.etap === 'pobieranie' && procent >= 10) { zrzut('szkro-pobieranie'); zrobioneWTrakcie = true; }
    if (stan.moduly.szkro) break;
    if (p.etap === 'blad' || Date.now() - odPobierania > 9 * 60000) { zrzut('szkro-problem'); throw new Error('pobieranie nieudane: ' + (p.blad || p.etap)); }
  }
  log('SZkrO pobrane i wlaczone po', Math.round((Date.now() - odPobierania) / 1000), 's');
  await czekaj(1500); zrzut('szkro-gotowe');
  await dalej(start); zrzut('koniec-konfiguratora');

  await start.wylicz(`setTimeout(() => document.getElementById('koniec').click(), 50)`);
  const okno = await strona('ustawienia.html');
  await czekaj(5000);
  for (let n = 1; n <= 8; n++) {
    const krok = await okno.wylicz(`(() => { const b = [...document.querySelectorAll('button')].find((x) => /^(Dalej|Gotowe)$/.test(x.textContent.trim()) && x.getClientRects().length); if (!b) return null; return { napis: b.textContent.trim() }; })()`);
    if (!krok) break;
    zrzut('samouczek-' + n);
    await okno.wylicz(`[...document.querySelectorAll('button')].find((x) => /^(Dalej|Gotowe)$/.test(x.textContent.trim()) && x.getClientRects().length).click()`);
    await czekaj(1800);
    if (krok.napis === 'Gotowe') break;
  }
  await okno.wylicz(`[...document.querySelectorAll('button')].find((b) => b.textContent.includes('Moduły'))?.click()`);
  await czekaj(1200);
  await okno.wylicz(`document.querySelectorAll('*').forEach((e) => { if (e.scrollHeight > e.clientHeight + 20) e.scrollTop = e.scrollHeight; })`);
  await czekaj(1000); zrzut('ustawienia-moduly-z-szkro');
  await okno.wylicz(`setTimeout(() => window.close(), 50)`);
  await czekaj(2000); zrzut('pulpit-z-wyspa');

  // asystent na wyspie: skrót Ctrl+Shift+Spacja, wpisanie pytania, Enter
  ps('skrot.ps1');
  await czekaj(4000); zrzut('szkro-panel');
  await wyspa.obraz('wyspa-strona-panel');
  const pytania = ['Która godzina?', 'Ile to 17 razy 23?', 'Kim jesteś?', 'Ustaw minutnik na 5 minut'];
  for (let i = 0; i < pytania.length; i++) {
    const od = Date.now();
    await wyspa.wylicz(`(() => { const p = document.getElementById('sk-pole'); p.focus(); p.value = ${JSON.stringify(pytania[i])}; p.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true })); })()`);
    let tekst = '', stoi = 0;
    while (Date.now() - od < 150000) {
      await czekaj(2000);
      const teraz = await wyspa.wylicz(`document.getElementById('sk-lista').innerText + ' || ' + document.getElementById('sk-stan').textContent + ' || pole:' + document.getElementById('sk-pole').value`);
      stoi = teraz === tekst ? stoi + 1 : 0;
      tekst = teraz;
      const stanTekst = teraz.split(' || ')[1];
      if (stoi >= 3 && !/…|\.\.\.|Uruchamiam|Myślę|Wczytuję/i.test(stanTekst)) break;
    }
    log('PYTANIE:', pytania[i], '| po ok.', Math.round((Date.now() - od) / 1000), 's | okno rozmowy:', tekst.replace(/\n+/g, ' / ').slice(-400));
    if (!(await wyspa.wylicz(`!!document.querySelector('#strona-szkro') && !document.getElementById('strona-szkro').hidden`))) { ps('skrot.ps1'); await czekaj(2500); }
    zrzut('szkro-odpowiedz-' + (i + 1));
    await wyspa.obraz('wyspa-strona-odpowiedz-' + (i + 1));
  }
  log('procesy:', ps('procesy.ps1'));
}

(async () => {
  fs.mkdirSync(WYNIK, { recursive: true });
  ps('minimalizuj.ps1');
  spawn(APKA, ['--remote-debugging-port=' + PORT], { stdio: 'ignore' }).on('exit', (k) => log('aplikacja zakonczyla sie, kod', k));
  let kod = 0;
  try { await scenariusz(); } catch (e) { log('BLAD:', e.message); kod = 1; try { zrzut('blad'); } catch (x) { /* trudno */ } }
  try { execFileSync('taskkill', ['/IM', 'Atol.exe', '/T', '/F'], { stdio: 'ignore' }); } catch (e) { /* już zamknięta */ }
  process.exit(kod);
})();
