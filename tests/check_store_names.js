// Checks the English-name mapping in web/js/store-supabase.js against a fake Supabase client.
// Usage: node tests/check_store_names.js [web/js]
const fs = require('fs'), vm = require('vm'), path = require('path');
const dir = process.argv[2] || path.join(__dirname, "..", "web", "js");
const DB_TABLES = ['profiles', 'settings', 'faqs', 'products', 'tutorials', 'steps', 'notes', 'favourites', 'completions', 'questions', 'suggestions', 'reports', 'role_requests'];
const MALAY_COLS = /\b(emel|nama|peranan|bahasa|dicipta|dikemas_kini|susunan|wajib_log_masuk|teks|kod|warna|produk_id|tajuk|tajuk_ms|ringkasan_ms|audiens|gambar_path|penanda|jawapan|butiran|jenis|sebab|peranan_semasa|diproses_pada)\b/;
const calls = [], ALL = [];
const rows = {
  profiles: [{ id: 'u1', email: 'a@b.c', name: 'Aina', role: 'admin', language: 'en', created_at: 't' }],
  settings: [{ whatsapp: '6012', require_sign_in: true, texts: { 'home.title': { en: 'Hi' } } }],
  faqs: [{ id: 'f1', question_ms: 'S?', question_en: 'Q?', answer_ms: 'J', answer_en: 'A', sort_order: 1 }],
  products: [{ id: 'p1', code: 'APP', name_ms: 'GEP APP', name_en: 'GEP APP', description_ms: 'd', color: '#FFC20E', sort_order: 1, created_at: 't' }],
  tutorials: [{ id: 't1', product_id: 'p1', title_ms: 'Pasang', title_en: 'Install', summary_ms: 's', status: 'terbit', audience: 'semua', sort_order: 1, created_by: 'u1', published_at: 't' }],
  steps: [{ id: 's1', tutorial_id: 't1', sort_order: 1, text_ms: 'Tekan', text_en: 'Tap', image_path: 'img/contoh/app-1.jpg', image_width: 720, image_height: 1280, markers: [] }],
  notes: [{ tutorial_id: 't1', text: 'nota saya' }],
  favourites: [{ tutorial_id: 't1' }],
  completions: [{ tutorial_id: 't1' }],
  questions: [{ id: 'q1', tutorial_id: 't1', name: 'Kumar', text: 'Soalan', answer: 'Jawapan', answered_at: 't', created_at: 't' }],
  suggestions: [{ id: 'c1', title: 'Cuti', details: 'x', product_id: 'p1', status: 'baru', created_at: 't' }],
  reports: [{ id: 'l1', tutorial_id: 't1', type: 'gambar', details: 'kabur', status: 'baru', created_at: 't' }],
  role_requests: [{ id: 'r1', user_id: 'u2', name: 'Kumar', email: 'k@b.c', from_role: 'staf', role: 'admin', reason: 'bantu', status: 'baru', processed_at: null, created_at: 't' }],
};
function builder(table) {
  const c = { table, ops: [] };
  calls.push(c); ALL.push(c);
  if (!DB_TABLES.includes(table)) c.bad = 'unknown table ' + table;
  const b = {};
  ['select', 'order', 'eq', 'in', 'range', 'limit', 'maybeSingle', 'single', 'insert', 'update', 'upsert', 'delete'].forEach(op => {
    b[op] = (...args) => { c.ops.push([op, args]); return b; };
  });
  b.then = (ok, ko) => {
    let data = (rows[table] || []).map(r => Object.assign({}, r));
    const single = c.ops.some(o => o[0] === 'single' || o[0] === 'maybeSingle');
    const write = c.ops.find(o => ['insert', 'update', 'upsert'].includes(o[0]));
    if (write) data = [Object.assign({}, data[0] || {}, write[1][0])];
    return Promise.resolve({ data: single ? data[0] : data, error: null }).then(ok, ko);
  };
  return b;
}
const sb = { from: builder, auth: { onAuthStateChange() {}, getSession: () => Promise.resolve({ data: { session: { user: { id: 'u1', email: 'a@b.c' } } } }) },
  rpc: () => Promise.resolve({ data: null, error: null }), storage: { from: () => ({}) } };
const store = {};
const ctx = { window: { supabase: { createClient: () => sb }, GEPU: { isNetworkError: () => false, local: { get: (k, d) => d, set() {} } } },
  location: { hash: '', search: '', origin: 'x', pathname: '/' }, console, setTimeout, Promise, localStorage: { removeItem() {} } };
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(dir, 'store-supabase.js'), 'utf8'), ctx);
const S = ctx.window.GEPSupabaseStore.create({ supabaseUrl: 'x', supabaseAnonKey: 'y' });
let fail = 0;
const check = (name, ok, info) => { console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : '  ' + JSON.stringify(info))); if (!ok) fail++; };

(async () => {
  await S.init();
  check('profile read: email/name/role/language -> emel/nama/peranan/bahasa', S.me.emel === 'a@b.c' && S.me.nama === 'Aina' && S.me.peranan === 'admin' && S.me.bahasa === 'en', S.me);
  const cat = await S.loadCatalog();
  check('catalog: products', cat.produk[0].kod === 'APP' && cat.produk[0].nama_ms === 'GEP APP' && cat.produk[0].warna === '#FFC20E' && cat.produk[0].susunan === 1, cat.produk[0]);
  check('catalog: tutorials', cat.tutorial[0].produk_id === 'p1' && cat.tutorial[0].tajuk_en === 'Install' && cat.tutorial[0].audiens === 'semua' && cat.tutorial[0].dicipta_oleh === 'u1', cat.tutorial[0]);
  check('catalog: steps', cat.langkah[0].teks_ms === 'Tekan' && cat.langkah[0].gambar_path && cat.langkah[0].gambar_lebar === 720 && Array.isArray(cat.langkah[0].penanda), cat.langkah[0]);
  const st = await S.loadSettings();
  check('settings: require_sign_in/texts -> wajib_log_masuk/teks', st.wajib_log_masuk === true && st.teks['home.title'].en === 'Hi', st);
  const faq = await S.listFaq();
  check('faqs', faq[0].soalan_ms === 'S?' && faq[0].jawapan_en === 'A' && faq[0].susunan === 1, faq[0]);
  const mine = await S.loadMine();
  check('notes/favourites/completions', mine.nota.t1 === 'nota saya' && mine.kegemaran[0] === 't1' && mine.ditonton[0] === 't1', mine);
  const qs = await S.listSoalan('t1');
  check('questions', qs[0].teks === 'Soalan' && qs[0].jawapan === 'Jawapan' && qs[0].nama === 'Kumar' && qs[0].dijawab_pada === 't', qs[0]);
  const inbox = await S.listInbox();
  check('inbox', inbox.cadangan[0].tajuk === 'Cuti' && inbox.cadangan[0].butiran === 'x' && inbox.laporan[0].jenis === 'gambar' && inbox.soalan[0].teks === 'Soalan', inbox);
  const reqs = await S.listRoleRequests();
  check('role requests', reqs[0].peranan_semasa === 'staf' && reqs[0].peranan === 'admin' && reqs[0].sebab === 'bantu' && reqs[0].emel === 'k@b.c', reqs[0]);
  const users = await S.listUsers();
  check('users', users[0].emel === 'a@b.c' && users[0].dicipta === 't', users[0]);
  // Writes
  calls.length = 0;
  const saved = await S.saveTutorial({ id: 't1', produk_id: 'p1', tajuk_ms: 'Baru', tajuk_en: 'New', audiens: 'staf', susunan: 3, status: 'draf' });
  const upd = calls[0].ops.find(o => o[0] === 'update')[1][0];
  check('saveTutorial sends English columns', calls[0].table === 'tutorials' && upd.product_id === 'p1' && upd.title_ms === 'Baru' && upd.audience === 'staf' && upd.sort_order === 3 && !Object.keys(upd).some(k => MALAY_COLS.test(k)), upd);
  check('saveTutorial returns Malay fields', saved.tajuk_ms === 'Baru' && saved.audiens === 'staf', saved);
  // Video download links (Google Drive): sent when the database has the columns.
  const DL = 'https://drive.google.com/file/d/abcdefghij12/view';
  rows.tutorials[0].download_url_ms = ''; rows.tutorials[0].download_url_en = '';
  await S.loadCatalog();
  calls.length = 0;
  await S.saveTutorial({ id: 't1', tajuk_ms: 'Baru', download_url_ms: DL, download_url_en: '' });
  const upd2 = calls[0].ops.find(o => o[0] === 'update')[1][0];
  check('saveTutorial sends download_url_ms/en', upd2.download_url_ms === DL && upd2.download_url_en === '', upd2);
  // Older database (schema.sql not run again): empty links are left out, a link asks for the update.
  delete rows.tutorials[0].download_url_ms; delete rows.tutorials[0].download_url_en;
  await S.loadCatalog();
  calls.length = 0;
  await S.saveTutorial({ id: 't1', tajuk_ms: 'Baru', download_url_ms: '', download_url_en: '' });
  const upd3 = calls[0].ops.find(o => o[0] === 'update')[1][0];
  check('older database: empty download links are not sent', !('download_url_ms' in upd3) && !('download_url_en' in upd3) && upd3.title_ms === 'Baru', upd3);
  calls.length = 0;
  let dlErr = null;
  await S.saveTutorial({ id: 't1', tajuk_ms: 'Baru', download_url_ms: DL }).catch(e => { dlErr = e.code; });
  check('older database: a download link asks for a database update', dlErr === 'db-update' && calls.length === 0, dlErr);
  calls.length = 0;
  await S.saveLangkah({ tutorial_id: 't1', susunan: 2, teks_ms: 'x', gambar_path: 'a/b.jpg', gambar_lebar: 1, gambar_tinggi: 2, penanda: [] });
  const ins = calls[0].ops.find(o => o[0] === 'insert')[1][0];
  check('saveLangkah inserts English columns', calls[0].table === 'steps' && ins.text_ms === 'x' && ins.image_path === 'a/b.jpg' && ins.image_width === 1 && Array.isArray(ins.markers), ins);
  calls.length = 0;
  await S.saveSettings({ whatsapp: '1', wajib_log_masuk: false, teks: {} });
  const su = calls[0].ops.find(o => o[0] === 'update')[1][0];
  check('saveSettings sends require_sign_in/texts', calls[0].table === 'settings' && su.require_sign_in === false && 'texts' in su && !('teks' in su), su);
  calls.length = 0;
  await S.saveNota('t1', 'hai');
  const nu = calls[0].ops.find(o => o[0] === 'upsert')[1][0];
  check('saveNota sends text', calls[0].table === 'notes' && nu.text === 'hai', nu);
  calls.length = 0;
  await S.addCadangan({ produk_id: 'p1', tajuk: 'T', butiran: 'B' });
  await S.addLaporan({ tutorial_id: 't1', jenis: 'video', butiran: 'B' });
  await S.requestRole('admin', 'sebab');
  await S.answerSoalan('q1', 'ok');
  await S.reorder('langkah', ['s1']);
  await S.setRole('u2', 'admin');
  await S.updateProfile({ nama: 'Aina B', bahasa: 'ms' });
  const writes = calls.map(c => [c.table, (c.ops.find(o => ['insert', 'update', 'upsert'].includes(o[0])) || [0, [{}]])[1][0]]);
  check('other writes use English tables', writes.map(w => w[0]).join() === 'suggestions,reports,role_requests,questions,steps,profiles,profiles', writes.map(w => w[0]));
  check('other writes use English columns', writes.every(w => !Object.keys(w[1]).some(k => MALAY_COLS.test(k))), writes);
  // Every select / order / eq column name across all calls
  const allCalls = ALL;
  const bad = [];
  for (const c of allCalls) for (const [op, args] of c.ops) {
    if (['select', 'order', 'eq', 'in'].includes(op) && typeof args[0] === 'string' && MALAY_COLS.test(args[0])) bad.push(c.table + '.' + op + '(' + args[0] + ')');
  }
  check('no Malay column names in select/order/eq', !bad.length, bad);
  check("no unknown tables", !ALL.some(c => c.bad), ALL.filter(c => c.bad).map(c => c.bad));
  console.log(fail ? fail + ' FAILED' : 'ALL PASS');
  process.exit(fail ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
