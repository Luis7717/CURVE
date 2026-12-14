// Ricevitore dei report di CURVE sul PC (Luis 2026-12-14: "puoi fare in modo che te li manda in automatico a te?").
// Il gioco (godot/scripts/rete/invio_report.gd) cerca questo PC sulla stessa Wi-Fi e gli manda da solo i report salvati.
//   node tools/ricevi_report.mjs [cartella]      (predefinita: report_ricevuti/ nella cartella del progetto)
// Cerca:  UDP PORTA_CERCA, il gioco manda "CURVE-REPORT?" e qui si risponde "CURVE-REPORT! <porta http>".
// Riceve: HTTP PORTA_HTTP, GET /ciao = "CURVE-REPORT" (per chi prova gli indirizzi uno a uno),
//         PUT /report/<nome file> col file nel corpo. Solo nomi report_<cifre e _>.(txt|avi|partita|png),
//         al massimo MAX_BYTE: niente percorsi né altri file. Un file già arrivato uguale non si riscrive.
import { createServer } from 'node:http';
import { createSocket } from 'node:dgram';
import { mkdirSync, writeFileSync, existsSync, statSync, renameSync } from 'node:fs';
import { join, resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const PORTA_HTTP = 47290;
const PORTA_CERCA = 47291;
const MAX_BYTE = 40 * 1024 * 1024;
const NOME_OK = /^report_[0-9_]+\.(txt|avi|partita|png)$/;

const qui = dirname(fileURLToPath(import.meta.url));
const cartella = resolve(process.argv[2] ?? join(qui, '..', 'report_ricevuti'));
mkdirSync(cartella, { recursive: true });

const ora = () => new Date().toLocaleTimeString('it-IT');

const http = createServer((req, res) => {
  const fine = (codice, testo) => { res.writeHead(codice, { 'Content-Type': 'text/plain; charset=utf-8' }); res.end(testo); };
  if (req.method === 'GET' && req.url === '/ciao') return fine(200, 'CURVE-REPORT');
  const m = /^\/report\/([^/]+)$/.exec(req.url ?? '');
  if (req.method !== 'PUT' || !m) return fine(404, 'non trovato');
  const nome = decodeURIComponent(m[1]);
  if (!NOME_OK.test(nome)) return fine(400, 'nome non valido');
  const pezzi = [];
  let tot = 0;
  let troppo = false;
  req.on('data', (c) => {
    tot += c.length;
    if (tot > MAX_BYTE) { troppo = true; req.destroy(); return; }
    pezzi.push(c);
  });
  req.on('end', () => {
    if (troppo) return;
    const dati = Buffer.concat(pezzi);
    const atteso = Number(req.headers['content-length'] ?? dati.length);
    if (dati.length !== atteso) return fine(400, 'file incompleto');
    const dest = join(cartella, nome);
    if (existsSync(dest) && statSync(dest).size === dati.length) return fine(200, 'già arrivato');
    writeFileSync(dest + '.parte', dati);
    renameSync(dest + '.parte', dest);
    const versione = nome.endsWith('.txt') ? ` · ${dati.toString('utf8').split('\n')[0]}` : '';
    console.log(`${ora()}  arrivato ${nome} (${(dati.length / 1048576).toFixed(1)} MB) da ${req.socket.remoteAddress}${versione}`);
    fine(200, 'ok');
  });
});
http.listen(PORTA_HTTP, '0.0.0.0', () => console.log(`${ora()}  report in ${cartella} · http ${PORTA_HTTP} · ricerca udp ${PORTA_CERCA}`));

const udp = createSocket({ type: 'udp4', reuseAddr: true });
udp.on('message', (msg, da) => {
  if (msg.toString().trim() !== 'CURVE-REPORT?') return;
  udp.send(`CURVE-REPORT! ${PORTA_HTTP}`, da.port, da.address);
});
udp.on('error', (e) => console.log(`${ora()}  ricerca udp spenta: ${e.message} (il gioco prova lo stesso gli indirizzi uno a uno)`));
udp.bind(PORTA_CERCA, '0.0.0.0');
