/* GEP Guide: data layer backed by Supabase (Auth, Postgres, Storage).
   Security is enforced by Row Level Security in supabase/schema.sql; this file only calls the API. */
(function () {
  'use strict';
  var U = window.GEPU;
  var BUCKET = 'langkah';
  var PAGE = 1000;

  /* Database names are English (supabase/schema.sql, December 2026); the rest of the website still uses
     the original Malay field names. Everything going to or coming from Supabase is renamed here. */
  var TABLE = {
    profiles: 'profiles', tetapan: 'settings', soalan_lazim: 'faqs', produk: 'products', tutorial: 'tutorials',
    langkah: 'steps', nota: 'notes', kegemaran: 'favourites', ditonton: 'completions', soalan: 'questions',
    cadangan: 'suggestions', laporan: 'reports', permohonan_peranan: 'role_requests'
  };
  var COL = {
    emel: 'email', nama: 'name', peranan: 'role', bahasa: 'language', dicipta: 'created_at', dikemas_kini: 'updated_at',
    susunan: 'sort_order', wajib_log_masuk: 'require_sign_in',
    soalan_ms: 'question_ms', soalan_en: 'question_en', jawapan_ms: 'answer_ms', jawapan_en: 'answer_en',
    kod: 'code', nama_ms: 'name_ms', nama_en: 'name_en', keterangan_ms: 'description_ms', keterangan_en: 'description_en',
    warna: 'color', produk_id: 'product_id', tajuk_ms: 'title_ms', tajuk_en: 'title_en', ringkasan_ms: 'summary_ms',
    ringkasan_en: 'summary_en', audiens: 'audience', dicipta_oleh: 'created_by', diterbit_pada: 'published_at',
    teks_ms: 'text_ms', teks_en: 'text_en', gambar_path: 'image_path', gambar_lebar: 'image_width',
    gambar_tinggi: 'image_height', penanda: 'markers', jawapan: 'answer', dijawab_pada: 'answered_at',
    tajuk: 'title', butiran: 'details', jenis: 'type', peranan_semasa: 'from_role', sebab: 'reason',
    diproses_pada: 'processed_at'
  };
  var BACK = { text: 'teks', texts: 'teks' };
  Object.keys(COL).forEach(function (k) { BACK[COL[k]] = k; });
  function T(table) { return TABLE[table] || table; }
  function dbCol(table, c) { return c === 'teks' ? (table === 'tetapan' ? 'texts' : 'text') : (COL[c] || c); }
  function sel(table, cols) { return cols.split(',').map(function (c) { return dbCol(table, c.trim()); }).join(','); }
  function toDb(table, obj) {
    var o = {};
    Object.keys(obj).forEach(function (k) { o[dbCol(table, k)] = obj[k]; });
    return o;
  }
  function fromDbRow(row) {
    if (!row || typeof row !== 'object') return row;
    var o = {};
    Object.keys(row).forEach(function (k) { o[BACK[k] || k] = row[k]; });
    return o;
  }
  function fromDb(data) { return Array.isArray(data) ? data.map(fromDbRow) : fromDbRow(data); }

  function StoreError(code, cause) {
    var e = new Error(code);
    e.code = code;
    e.cause = cause;
    return e;
  }

  // Maps Supabase/PostgREST/Auth errors to a small set of codes the UI translates.
  function classify(err) {
    if (!err) return StoreError('unknown');
    // Our own codes pass through; Supabase codes such as 'invalid_credentials' are mapped below.
    if (err.code && /^(network|permission|invalid|notfound|unknown|last-admin|admin-account|config|db-update|auth-[a-z]+|image-[a-z]+)$/.test(err.code) && !err.details && !err.hint) return err;
    if (U.isNetworkError(err)) return StoreError('network', err);
    var msg = String(err.message || '');
    var code = String(err.code || '');
    var status = Number(err.status || 0);
    if (/invalid login credentials/i.test(msg) || code === 'invalid_credentials') return StoreError('auth-wrong', err);
    if (code === 'weak_password') return StoreError('auth-weak', err);
    if (code === 'email_address_invalid') return StoreError('auth-email', err);
    if (code === 'signup_disabled') return StoreError('auth-closed', err);
    if (/^over_.*rate_limit$/.test(code)) return StoreError('auth-rate', err);
    if (/already registered|already exists|user_already_exists/i.test(msg) || code === 'user_already_exists') return StoreError('auth-exists', err);
    if (/email not confirmed/i.test(msg) || code === 'email_not_confirmed') return StoreError('auth-unconfirmed', err);
    if (/password/i.test(msg) && /(at least|weak|short|characters)/i.test(msg)) return StoreError('auth-weak', err);
    if (/rate limit|too many|security purposes/i.test(msg) || status === 429) return StoreError('auth-rate', err);
    if (/invalid.*email|email.*invalid|unable to validate email/i.test(msg)) return StoreError('auth-email', err);
    if (/signups? not allowed|signup.*disabled/i.test(msg)) return StoreError('auth-closed', err);
    // The website is newer than the database (schema.sql not run again yet).
    if (code === 'PGRST202' || code === 'PGRST204' || code === 'PGRST205' || code === '42P01' || /could not find the '[^']+' column|could not find the table|column "?[a-z_]+"? (of relation "?[a-z_]+"? )?does not exist|relation "?[a-z_.]+"? does not exist/i.test(msg)) return StoreError('db-update', err);
    if (/satu-satunya admin/i.test(msg)) return StoreError('last-admin', err);
    if (/Tukar peranan admin ini/i.test(msg)) return StoreError('admin-account', err);
    if (code === '42501' || code === 'PGRST116' || /row-level security|permission denied|not authorized|unauthorized/i.test(msg) || status === 401 || status === 403) return StoreError('permission', err);
    if (code === '23514' || code === '23502' || code === '22P02' || code === '23505' || /violates check|invalid input/i.test(msg)) return StoreError('invalid', err);
    if (/mime type|payload too large|exceeded the maximum allowed size/i.test(msg) || status === 413 || status === 415) return StoreError('image-size', err);
    if (/admin/i.test(msg) && /sekurang-kurangnya|at least/i.test(msg)) return StoreError('last-admin', err);
    return StoreError('unknown', err);
  }
  function must(res) {
    if (res.error) throw classify(res.error);
    return res.data;
  }

  function isStoragePath(p) {
    return !!p && !/^(https?:|blob:|data:|img\/)/.test(p);
  }

  function create(cfg) {
    if (!window.supabase || typeof window.supabase.createClient !== 'function') {
      throw StoreError('network', new Error('supabase-js not loaded'));
    }
    var sb = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseAnonKey, {
      auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
    });
    var S = { mode: 'supabase', me: null };
    var listeners = [];
    var lastUserId = null;
    // Links from Supabase e-mails arrive as #access_token=...&type=recovery|signup
    var urlType = (/[#&?]type=(recovery|signup|invite|magiclink|email_change|email)/.exec(location.hash + '&' + location.search) || [])[1] || '';
    var recoveryShown = false;
    function showRecovery() { if (!recoveryShown) { recoveryShown = true; emit('recovery'); } }

    function emit(evt) { listeners.forEach(function (fn) { try { fn(evt); } catch (e) { console.error(e); } }); }
    function cacheKey(name) { return 'gep_cache_' + name + '_' + (S.me ? S.me.id : 'tetamu'); }

    function loadProfile(user) {
      if (!user) { S.me = null; return Promise.resolve(null); }
      return sb.from('profiles').select(sel('profiles', 'id,emel,nama,peranan,bahasa')).eq('id', user.id).maybeSingle().then(function (res) {
        var p = fromDb(res.data) || {};
        if (res.error && !U.isNetworkError(res.error)) console.warn('profile', res.error.message);
        var cached = U.local.get('gep_profile_' + user.id, null);
        if (res.error && cached) p = cached;
        S.me = {
          id: user.id,
          emel: p.emel || user.email || '',
          nama: p.nama || '',
          peranan: p.peranan || 'staf',
          bahasa: p.bahasa === 'en' ? 'en' : (p.bahasa === 'ms' ? 'ms' : '')
        };
        if (!res.error) U.local.set('gep_profile_' + user.id, S.me);
        return S.me;
      });
    }

    function onSession(evt, session) {
      var uid = session && session.user ? session.user.id : null;
      if (evt === 'PASSWORD_RECOVERY') {
        lastUserId = uid;
        loadProfile(session && session.user).then(showRecovery);
        return;
      }
      if (uid === lastUserId && evt !== 'USER_UPDATED') return;
      lastUserId = uid;
      loadProfile(session && session.user).then(function () { emit(uid ? 'signed-in' : 'signed-out'); });
    }

    // Pick up a role change (e.g. an approved request) without signing out and in again.
    S.refreshMe = function () {
      if (!S.me) return Promise.resolve(null);
      return loadProfile({ id: S.me.id, email: S.me.emel });
    };

    S.init = function () {
      var ready = false;
      // Supabase advises not to call other Supabase methods inside this callback directly.
      sb.auth.onAuthStateChange(function (evt, session) {
        setTimeout(function () {
          if (!ready && evt !== 'PASSWORD_RECOVERY') return;
          onSession(evt, session);
        }, 0);
      });
      return sb.auth.getSession().then(function (res) {
        var session = res.data && res.data.session;
        lastUserId = session && session.user ? session.user.id : null;
        return loadProfile(session && session.user);
      }).then(function () {
        ready = true;
        if (S.me && urlType === 'recovery') setTimeout(showRecovery, 0);
        else if (S.me && urlType) setTimeout(function () { emit('confirmed'); }, 0);
      });
    };
    S.onAuth = function (fn) { listeners.push(fn); };

    /* ---------------- auth ---------------- */
    function siteUrl() { return location.origin + location.pathname; }
    S.signIn = function (email, password) {
      return sb.auth.signInWithPassword({ email: email, password: password }).then(must).then(function (data) {
        lastUserId = data.user.id;
        return loadProfile(data.user);
      }).then(function () { emit('signed-in'); });
    };
    S.signUp = function (email, password, nama, bahasa) {
      return sb.auth.signUp({
        email: email, password: password,
        options: { data: { nama: nama || '', bahasa: bahasa }, emailRedirectTo: siteUrl() }
      }).then(must).then(function (data) {
        if (!data.session) {
          // Supabase hides existing accounts behind an empty identities list.
          if (data.user && Array.isArray(data.user.identities) && data.user.identities.length === 0) throw StoreError('auth-exists');
          return { needConfirm: true };
        }
        lastUserId = data.user.id;
        return loadProfile(data.user).then(function () { emit('signed-in'); return { needConfirm: false }; });
      });
    };
    S.signOut = function () {
      return sb.auth.signOut({ scope: 'local' }).then(function (res) {
        if (res && res.error && !U.isNetworkError(res.error)) throw classify(res.error);
        lastUserId = null; S.me = null; emit('signed-out');
      });
    };
    S.resetPassword = function (email) {
      return sb.auth.resetPasswordForEmail(email, { redirectTo: siteUrl() }).then(must);
    };
    S.updatePassword = function (password) {
      return sb.auth.updateUser({ password: password }).then(must);
    };
    S.updateProfile = function (fields) {
      if (!S.me) return Promise.reject(StoreError('permission'));
      var f = {};
      if (fields.nama != null) f.nama = String(fields.nama).slice(0, 80);
      if (fields.bahasa === 'ms' || fields.bahasa === 'en') f.bahasa = fields.bahasa;
      return sb.from('profiles').update(toDb('profiles', f)).eq('id', S.me.id).select(sel('profiles', 'id,emel,nama,peranan,bahasa')).single().then(must).then(fromDb).then(function (p) {
        S.me.nama = p.nama; S.me.bahasa = p.bahasa;
        U.local.set('gep_profile_' + S.me.id, S.me);
        return S.me;
      });
    };

    /* ---------------- catalogue ---------------- */
    function selectAll(table, cols) {
      var rows = [];
      function page(from) {
        return sb.from(T(table)).select(cols ? sel(table, cols) : '*').order(dbCol(table, 'susunan'), { ascending: true }).order(dbCol(table, 'dicipta'), { ascending: true }).order('id', { ascending: true })
          .range(from, from + PAGE - 1).then(must).then(fromDb).then(function (data) {
            rows = rows.concat(data || []);
            return (data || []).length === PAGE ? page(from + PAGE) : rows;
          });
      }
      return page(0);
    }
    S.loadCatalog = function () {
      return Promise.all([selectAll('produk'), selectAll('tutorial'), selectAll('langkah')]).then(function (r) {
        var cat = { produk: r[0], tutorial: r[1], langkah: r[2], at: Date.now() };
        if (r[1].length) hasDownloadCols = 'download_url_ms' in r[1][0];
        U.local.set(cacheKey('cat'), cat);
        cat.offline = false;
        return cat;
      }, function (err) {
        if (err.code === 'network') {
          var c = U.local.get(cacheKey('cat'), null) || U.local.get('gep_cache_cat_tetamu', null);
          if (c) { c.offline = true; return c; }
        }
        throw err;
      });
    };
    // Older databases (schema.sql not re-run yet) have no "teks" column: fall back to the basic columns.
    function selectSettings() {
      return sb.from(T('tetapan')).select(sel('tetapan', 'whatsapp,wajib_log_masuk,teks')).eq('id', 1).maybeSingle().then(must).then(fromDb).catch(function (err) {
        if (err.code === 'network') throw err;
        return sb.from(T('tetapan')).select(sel('tetapan', 'whatsapp,wajib_log_masuk')).eq('id', 1).maybeSingle().then(must).then(fromDb);
      });
    }
    S.loadSettings = function () {
      return selectSettings().then(function (s) {
        s = s || { whatsapp: '', wajib_log_masuk: false };
        if (!s.teks || typeof s.teks !== 'object') s.teks = {};
        U.local.set('gep_cache_settings', s);
        return s;
      }, function (err) {
        if (err.code === 'network') return U.local.get('gep_cache_settings', { whatsapp: '', wajib_log_masuk: false });
        throw err;
      });
    };
    S.saveSettings = function (s) {
      var row = {};
      if (s.whatsapp !== undefined) row.whatsapp = s.whatsapp;
      if (s.wajib_log_masuk !== undefined) row.wajib_log_masuk = !!s.wajib_log_masuk;
      if (s.teks !== undefined) row.teks = s.teks;
      return sb.from(T('tetapan')).update(toDb('tetapan', row)).eq('id', 1).select('*').single().then(must).then(fromDb).then(function (r) {
        if (!r.teks || typeof r.teks !== 'object') r.teks = {};
        U.local.set('gep_cache_settings', r);
        return r;
      });
    };

    /* ---------------- common questions (FAQ) ---------------- */
    var FAQ_COLS = ['soalan_ms', 'soalan_en', 'jawapan_ms', 'jawapan_en', 'susunan'];
    // null = no FAQ table yet (schema.sql not re-run): the site then shows its built-in questions.
    S.listFaq = function () {
      return sb.from(T('soalan_lazim')).select('*').order(dbCol('soalan_lazim', 'susunan')).then(must).then(fromDb).then(function (rows) {
        rows = rows || [];
        U.local.set('gep_cache_faq', rows);
        return rows;
      }, function (err) {
        if (err.code === 'network') return U.local.get('gep_cache_faq', null);
        return null;
      });
    };
    S.saveFaq = function (q) { return save('soalan_lazim', FAQ_COLS, q); };
    S.deleteFaq = function (id) { return del('soalan_lazim', id); };

    var PRODUK_COLS = ['kod', 'nama_ms', 'nama_en', 'keterangan_ms', 'keterangan_en', 'warna', 'susunan'];
    var TUTORIAL_COLS = ['produk_id', 'tajuk_ms', 'tajuk_en', 'ringkasan_ms', 'ringkasan_en', 'video_url_ms', 'video_url_en', 'download_url_ms', 'download_url_en', 'status', 'audiens', 'susunan'];
    // Databases where schema.sql has not been run again yet have no download_url columns.
    // Tutorials can still be saved there; only a download link needs the newer database.
    var hasDownloadCols = null;
    var LANGKAH_COLS = ['tutorial_id', 'susunan', 'teks_ms', 'teks_en', 'gambar_path', 'gambar_lebar', 'gambar_tinggi', 'penanda'];
    function pickCols(obj, cols) {
      var o = {};
      cols.forEach(function (c) { if (obj[c] !== undefined) o[c] = obj[c]; });
      return o;
    }
    function save(table, cols, row) {
      var f = toDb(table, pickCols(row, cols));
      var q = row.id ? sb.from(T(table)).update(f).eq('id', row.id) : sb.from(T(table)).insert(f);
      return q.select('*').single().then(must).then(fromDb);
    }
    function del(table, id) {
      return sb.from(T(table)).delete().eq('id', id).select('id').then(must).then(function (rows) {
        if (!rows || !rows.length) throw StoreError('permission');
        return true;
      });
    }

    S.saveProduk = function (p) { return save('produk', PRODUK_COLS, p); };
    S.saveTutorial = function (t) {
      if (hasDownloadCols === false) {
        if (t.download_url_ms || t.download_url_en) return Promise.reject(StoreError('db-update'));
        t = Object.assign({}, t);
        delete t.download_url_ms; delete t.download_url_en;
      }
      return save('tutorial', TUTORIAL_COLS, t);
    };
    S.saveLangkah = function (l) { return save('langkah', LANGKAH_COLS, l); };

    function imagesOfTutorials(ids) {
      if (!ids.length) return Promise.resolve([]);
      return sb.from(T('langkah')).select(sel('langkah', 'gambar_path')).in('tutorial_id', ids).then(must).then(fromDb).then(function (rows) {
        return (rows || []).map(function (r) { return r.gambar_path; });
      });
    }
    S.deleteProduk = function (id) {
      return sb.from(T('tutorial')).select('id').eq(dbCol('tutorial', 'produk_id'), id).then(must).then(function (rows) {
        return imagesOfTutorials((rows || []).map(function (r) { return r.id; }));
      }).then(function (paths) {
        return del('produk', id).then(function () { return S.removeImages(paths); });
      });
    };
    S.deleteTutorial = function (id) {
      return imagesOfTutorials([id]).then(function (paths) {
        return del('tutorial', id).then(function () { return S.removeImages(paths); });
      });
    };
    S.deleteLangkah = function (l) {
      return del('langkah', l.id).then(function () { return S.removeImages([l.gambar_path]); });
    };
    S.reorder = function (table, ids) {
      if (['produk', 'tutorial', 'langkah', 'soalan_lazim'].indexOf(table) < 0) return Promise.reject(StoreError('invalid'));
      return Promise.all(ids.map(function (id, i) {
        return sb.from(T(table)).update(toDb(table, { susunan: i + 1 })).eq('id', id).select('id').then(must);
      }));
    };

    /* ---------------- images ---------------- */
    S.uploadImage = function (tutorialId, img) {
      var path = tutorialId + '/' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8) + '.' + (img.ext || 'jpg');
      return sb.storage.from(BUCKET).upload(path, img.blob, { contentType: img.type || 'image/jpeg', cacheControl: '31536000', upsert: false })
        .then(must).then(function () { return path; });
    };
    S.removeImages = function (paths) {
      var list = (paths || []).filter(isStoragePath);
      if (!list.length) return Promise.resolve([]);
      return sb.storage.from(BUCKET).remove(list).then(function (res) {
        if (res.error) console.warn('remove images', res.error.message);
        return list;
      });
    };
    S.imageUrl = function (path) {
      if (!path) return '';
      if (!isStoragePath(path)) return path;
      return sb.storage.from(BUCKET).getPublicUrl(path).data.publicUrl;
    };
    // Files in the bucket that no step uses any more.
    S.listOrphans = function () {
      var files = [];
      return sb.storage.from(BUCKET).list('', { limit: 1000 }).then(must).then(function (top) {
        var folders = (top || []).filter(function (f) { return !f.id; });
        (top || []).forEach(function (f) { if (f.id) files.push(f.name); });
        return Promise.all(folders.map(function (f) {
          return sb.storage.from(BUCKET).list(f.name, { limit: 1000 }).then(must).then(function (items) {
            (items || []).forEach(function (it) { if (it.id) files.push(f.name + '/' + it.name); });
          });
        }));
      }).then(function () {
        return selectAll('langkah', 'id,gambar_path,susunan,dicipta');
      }).then(function (rows) {
        var used = {};
        rows.forEach(function (r) { used[r.gambar_path] = 1; });
        return files.filter(function (f) { return !used[f]; });
      });
    };

    /* ---------------- personal data ---------------- */
    var guestKey = 'gep_watched_guest';
    S.loadMine = function () {
      if (!S.me) {
        return Promise.resolve({ nota: {}, kegemaran: [], ditonton: U.local.get(guestKey, []) });
      }
      var uid = S.me.id;
      return Promise.all([
        sb.from(T('nota')).select(sel('nota', 'tutorial_id,teks')).eq('user_id', uid).then(must).then(fromDb),
        sb.from(T('kegemaran')).select('tutorial_id').eq('user_id', uid).order(dbCol('kegemaran', 'dicipta'), { ascending: false }).then(must),
        sb.from(T('ditonton')).select('tutorial_id').eq('user_id', uid).then(must)
      ]).then(function (r) {
        var mine = { nota: {}, kegemaran: [], ditonton: [] };
        r[0].forEach(function (n) { mine.nota[n.tutorial_id] = n.teks; });
        mine.kegemaran = r[1].map(function (k) { return k.tutorial_id; });
        mine.ditonton = r[2].map(function (k) { return k.tutorial_id; });
        U.local.set(cacheKey('mine'), mine);
        return mine;
      }, function (err) {
        if (err.code === 'network') return U.local.get(cacheKey('mine'), { nota: {}, kegemaran: [], ditonton: [] });
        throw err;
      });
    };
    S.saveNota = function (tid, teks) {
      if (!S.me) return Promise.reject(StoreError('permission'));
      teks = String(teks || '').trim().slice(0, 2000);
      if (!teks) return sb.from(T('nota')).delete().eq('user_id', S.me.id).eq('tutorial_id', tid).then(must);
      return sb.from(T('nota')).upsert(toDb('nota', { user_id: S.me.id, tutorial_id: tid, teks: teks }), { onConflict: 'user_id,tutorial_id' }).then(must);
    };
    S.setKegemaran = function (tid, on) {
      if (!S.me) return Promise.reject(StoreError('permission'));
      if (on) return sb.from(T('kegemaran')).upsert({ user_id: S.me.id, tutorial_id: tid }, { onConflict: 'user_id,tutorial_id', ignoreDuplicates: true }).then(must);
      return sb.from(T('kegemaran')).delete().eq('user_id', S.me.id).eq('tutorial_id', tid).then(must);
    };
    S.markDitonton = function (tid) {
      if (!S.me) {
        var w = U.local.get(guestKey, []);
        if (w.indexOf(tid) < 0) { w.push(tid); U.local.set(guestKey, w); }
        return Promise.resolve();
      }
      return sb.from(T('ditonton')).upsert({ user_id: S.me.id, tutorial_id: tid }, { onConflict: 'user_id,tutorial_id', ignoreDuplicates: true }).then(must);
    };

    S.listSoalan = function (tid) {
      return sb.from(T('soalan')).select('*').eq('tutorial_id', tid).order(dbCol('soalan', 'dicipta'), { ascending: true }).then(must).then(fromDb);
    };
    S.addSoalan = function (tid, teks) {
      return sb.from(T('soalan')).insert(toDb('soalan', { tutorial_id: tid, teks: String(teks).trim().slice(0, 1000) })).select('*').single().then(must).then(fromDb);
    };
    S.updateSoalan = function (id, teks) {
      return sb.from(T('soalan')).update(toDb('soalan', { teks: String(teks).trim().slice(0, 1000) })).eq('id', id).select('*').single().then(must).then(fromDb);
    };
    S.answerSoalan = function (id, jawapan) {
      return sb.from(T('soalan')).update(toDb('soalan', { jawapan: String(jawapan || '').trim().slice(0, 2000) })).eq('id', id).select('*').single().then(must).then(fromDb);
    };
    S.deleteRow = function (table, id) {
      if (['soalan', 'cadangan', 'laporan'].indexOf(table) < 0) return Promise.reject(StoreError('invalid'));
      return del(table, id);
    };
    S.addCadangan = function (c) {
      return sb.from(T('cadangan')).insert(toDb('cadangan', { produk_id: c.produk_id || null, tajuk: String(c.tajuk).trim().slice(0, 120), butiran: String(c.butiran || '').trim().slice(0, 1000) }))
        .select('*').single().then(must).then(fromDb);
    };
    S.listCadanganSaya = function () {
      if (!S.me) return Promise.resolve([]);
      return sb.from(T('cadangan')).select('*').eq('user_id', S.me.id).order(dbCol('cadangan', 'dicipta'), { ascending: false }).then(must).then(fromDb);
    };
    S.addLaporan = function (l) {
      return sb.from(T('laporan')).insert(toDb('laporan', { tutorial_id: l.tutorial_id, jenis: l.jenis, butiran: String(l.butiran || '').trim().slice(0, 1000) }))
        .select('*').single().then(must).then(fromDb);
    };
    S.setStatus = function (table, id, status) {
      if (['cadangan', 'laporan'].indexOf(table) < 0) return Promise.reject(StoreError('invalid'));
      return sb.from(T(table)).update({ status: status }).eq('id', id).select('*').single().then(must).then(fromDb);
    };

    /* ---------------- role requests ---------------- */
    var REQ_COLS = sel('permohonan_peranan', 'id,user_id,nama,emel,peranan_semasa,peranan,sebab,status,diproses_pada,dicipta');
    var REQ_T = T('permohonan_peranan');
    var REQ_ORDER = dbCol('permohonan_peranan', 'dicipta');
    S.listMyRoleRequests = function () {
      if (!S.me) return Promise.resolve([]);
      return sb.from(REQ_T).select(REQ_COLS).eq('user_id', S.me.id).order(REQ_ORDER, { ascending: false }).limit(5).then(must).then(fromDb);
    };
    S.requestRole = function (peranan, sebab) {
      return sb.from(REQ_T).insert(toDb('permohonan_peranan', { peranan: peranan, sebab: String(sebab || '').trim().slice(0, 500) }))
        .select(REQ_COLS).single().then(must).then(fromDb);
    };
    S.cancelRoleRequest = function (id) {
      return sb.from(REQ_T).delete().eq('id', id).select('id').then(must).then(function (rows) {
        if (!rows || !rows.length) throw StoreError('notfound');
        return true;
      });
    };
    S.listRoleRequests = function () {
      return sb.from(REQ_T).select(REQ_COLS).order(REQ_ORDER, { ascending: false }).limit(200).then(must).then(fromDb);
    };
    S.decideRoleRequest = function (id, status) {
      if (status !== 'diluluskan' && status !== 'ditolak') return Promise.reject(StoreError('invalid'));
      return sb.from(REQ_T).update({ status: status }).eq('id', id).select(REQ_COLS).single().then(must).then(fromDb);
    };

    /* ---------------- admin ---------------- */
    S.listInbox = function () {
      return Promise.all([
        sb.from(T('soalan')).select('*').order('created_at', { ascending: false }).limit(300).then(must),
        sb.from(T('cadangan')).select('*').order('created_at', { ascending: false }).limit(300).then(must),
        sb.from(T('laporan')).select('*').order('created_at', { ascending: false }).limit(300).then(must)
      ]).then(function (r) { return { soalan: fromDb(r[0]), cadangan: fromDb(r[1]), laporan: fromDb(r[2]) }; });
    };
    S.listUsers = function () {
      return sb.from('profiles').select(sel('profiles', 'id,emel,nama,peranan,bahasa,dicipta')).order(dbCol('profiles', 'dicipta'), { ascending: true }).then(must).then(fromDb);
    };
    S.setRole = function (id, peranan) {
      return sb.from('profiles').update(toDb('profiles', { peranan: peranan })).eq('id', id).select(sel('profiles', 'id,peranan')).single().then(must).then(fromDb);
    };
    // Deletes an account (your own when id is empty). Your own: you are signed out on this device too.
    S.deleteAccount = function (id) {
      var self = !id || (S.me && id === S.me.id);
      return sb.rpc('padam_akaun', self ? {} : { sasaran: id }).then(must).then(function () {
        if (!self) return true;
        return sb.auth.signOut({ scope: 'local' }).catch(function () { /* session is gone anyway */ }).then(function () {
          ['gep_cache_mine', 'gep_cache_me'].forEach(function (k) { try { localStorage.removeItem(k); } catch (e) { /* storage off */ } });
          lastUserId = null; S.me = null; emit('signed-out');
          return true;
        });
      });
    };

    S.classify = classify;
    return S;
  }

  window.GEPSupabaseStore = { create: create, classify: classify };
})();
