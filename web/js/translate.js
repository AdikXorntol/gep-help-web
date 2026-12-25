/* GEP Guide: automatic BM -> EN translation for the admin panel.
   Uses the free MyMemory API straight from the browser (no key, no server).
   To use a better engine later (for example Claude through a Supabase Edge Function),
   replace only the function request() below; everything else stays the same.
   Free limit: about 5000 characters per day per network address. */
(function () {
  'use strict';
  var ENDPOINT = 'https://api.mymemory.translated.net/get';
  var MAX_BYTES = 400;     // the API accepts at most 500 bytes per request
  var TIMEOUT_MS = 12000;
  var cache = {};

  function TrError(code) { var e = new Error(code); e.code = code; return e; }

  function bytes(s) {
    try { return new TextEncoder().encode(s).length; } catch (e) { return s.length * 2; }
  }

  // Cut one line into pieces of at most MAX_BYTES, preferring sentence ends, then spaces.
  function pieces(line) {
    var out = [], parts = line.match(/[^.!?;]+[.!?;]*\s*/g) || [line], cur = '';
    parts.forEach(function (p) {
      if (bytes(cur + p) <= MAX_BYTES) { cur += p; return; }
      if (cur) out.push(cur);
      cur = '';
      if (bytes(p) <= MAX_BYTES) { cur = p; return; }
      p.split(/(\s+)/).forEach(function (w) {
        if (bytes(cur + w) > MAX_BYTES && cur) { out.push(cur); cur = ''; }
        cur += w;
      });
    });
    if (cur) out.push(cur);
    return out;
  }

  function request(q) {
    var ctl = typeof AbortController === 'function' ? new AbortController() : null;
    var timer = setTimeout(function () { if (ctl) ctl.abort(); }, TIMEOUT_MS);
    return fetch(ENDPOINT + '?q=' + encodeURIComponent(q) + '&langpair=ms%7Cen', { signal: ctl ? ctl.signal : undefined })
      .then(function (res) {
        clearTimeout(timer);
        if (res.status === 429) throw TrError('quota');
        if (!res.ok) throw TrError('failed');
        return res.json();
      }, function () { clearTimeout(timer); throw TrError('failed'); })
      .then(function (data) {
        var txt = data && data.responseData && data.responseData.translatedText;
        if (data && Number(data.responseStatus) === 429) throw TrError('quota');
        if (typeof txt !== 'string' || !txt.trim() || Number(data.responseStatus) !== 200) throw TrError('failed');
        if (/^MYMEMORY WARNING/i.test(txt)) throw TrError('quota');
        return txt.trim();
      });
  }

  function piece(p) {
    var key = p.trim();
    if (!key) return Promise.resolve(p);
    if (cache[key]) return Promise.resolve(cache[key]);
    return request(key).then(function (en) { cache[key] = en; return en; });
  }

  // One piece after another (kind to the free limit); keeps blank lines.
  function sequence(list, fn) {
    var out = [];
    return list.reduce(function (p, item) {
      return p.then(function () { return fn(item).then(function (r) { out.push(r); }); });
    }, Promise.resolve()).then(function () { return out; });
  }

  function text(s) {
    s = String(s || '');
    if (!s.trim()) return Promise.resolve('');
    return sequence(s.split(/\r?\n/), function (line) {
      if (!line.trim()) return Promise.resolve('');
      return sequence(pieces(line), piece).then(function (r) { return r.join(' ').replace(/\s+/g, ' ').trim(); });
    }).then(function (lines) { return lines.join('\n').trim(); });
  }

  function many(list) { return sequence(list, text); }

  window.GEPTranslate = { text: text, many: many };
})();
