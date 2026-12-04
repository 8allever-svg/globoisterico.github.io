(function () {
  'use strict';
  var $ = function (s) { return document.querySelector(s); };

  var FONTS = ['Playfair Display', 'Cormorant Garamond', 'EB Garamond', 'Lora', 'Libre Baskerville', 'Cinzel',
    'Montserrat', 'Josefin Sans', 'Special Elite', 'Georgia', 'Times New Roman'];
  var FORMATS = [
    { name: 'A4 verticale', w: 595, h: 842 },
    { name: 'A4 orizzontale', w: 842, h: 595 },
    { name: 'Quadrato 24 cm', w: 680, h: 680 }
  ];
  var DEFAULTS = { title: 'Album di famiglia', subtitle: 'Catalogo delle fotografie', titleFont: 'Playfair Display',
    bodyFont: 'Lora', perPage: 2, format: 0, auto: true };

  var lib = { albums: [], settings: Object.assign({}, DEFAULTS) };
  var cur = 0, selPhoto = -1, db, urls = {};

  // ---------- Archivio (IndexedDB) ----------
  function openDB() {
    return new Promise(function (res, rej) {
      var r = indexedDB.open('albumcatalog', 1);
      r.onupgradeneeded = function () { r.result.createObjectStore('kv'); r.result.createObjectStore('photos'); };
      r.onsuccess = function () { res(r.result); };
      r.onerror = function () { rej(r.error); };
    });
  }
  function tx(store, mode, fn) {
    return new Promise(function (res, rej) {
      var t = db.transaction(store, mode), rq = fn(t.objectStore(store));
      t.oncomplete = function () { res(rq && rq.result); };
      t.onerror = function () { rej(t.error); };
    });
  }
  function saveLib() { return tx('kv', 'readwrite', function (s) { return s.put(lib, 'library'); }); }
  function uid() { return Date.now().toString(36) + Math.random().toString(36).slice(2, 8); }
  function toast(msg) {
    var t = $('#toast'); t.textContent = msg; t.hidden = false;
    clearTimeout(toast.t); toast.t = setTimeout(function () { t.hidden = true; }, 4500);
  }

  // ---------- Interfaccia principale ----------
  function album() { return lib.albums[cur] || null; }

  function render() {
    var ul = $('#albums'); ul.innerHTML = '';
    lib.albums.forEach(function (a, i) {
      var li = document.createElement('li');
      li.textContent = (i + 1) + '. ' + a.name + '  (' + a.photos.length + ')';
      if (i === cur) li.className = 'active';
      li.onclick = function () { cur = i; selPhoto = -1; render(); };
      ul.appendChild(li);
    });
    var a = album();
    $('#album-title').textContent = a ? a.name + ' — ' + a.photos.length + ' foto' : 'Crea un album per iniziare';
    var grid = $('#grid'); grid.innerHTML = '';
    if (!a) return;
    a.photos.forEach(function (p, i) {
      var d = document.createElement('div');
      d.className = 'thumb' + (i === selPhoto ? ' sel' : '');
      var img = document.createElement('img'), lab = document.createElement('span');
      lab.textContent = String(i + 1);
      d.appendChild(img); d.appendChild(lab);
      d.onclick = function () { selPhoto = i; render(); };
      grid.appendChild(d);
      thumbURL(p.id).then(function (u) { img.src = u; });
    });
  }

  function thumbURL(id) {
    if (urls[id]) return Promise.resolve(urls[id]);
    return tx('photos', 'readonly', function (s) { return s.get(id); }).then(function (blob) {
      if (!blob) return '';
      urls[id] = URL.createObjectURL(blob);
      return urls[id];
    });
  }

  function swap(arr, i, j) { var t = arr[i]; arr[i] = arr[j]; arr[j] = t; }

  function bindUI() {
    $('#album-new').onclick = function () {
      var n = (prompt('Nome del nuovo album') || '').trim();
      if (!n) return;
      lib.albums.push({ id: uid(), name: n, photos: [] }); cur = lib.albums.length - 1; selPhoto = -1;
      saveLib(); render();
    };
    $('#album-rename').onclick = function () {
      var a = album(); if (!a) return;
      var n = (prompt('Nuovo nome dell\'album', a.name) || '').trim();
      if (n) { a.name = n; saveLib(); render(); }
    };
    $('#album-delete').onclick = function () {
      var a = album();
      if (!a || !confirm('Eliminare l\'album "' + a.name + '" e le sue foto?')) return;
      a.photos.forEach(function (p) { tx('photos', 'readwrite', function (s) { return s.delete(p.id); }); delete urls[p.id]; });
      lib.albums.splice(cur, 1); cur = Math.max(0, cur - 1); selPhoto = -1; saveLib(); render();
    };
    function moveAlbum(d) {
      var j = cur + d;
      if (!album() || j < 0 || j >= lib.albums.length) return;
      swap(lib.albums, cur, j); cur = j; saveLib(); render();
    }
    $('#album-up').onclick = function () { moveAlbum(-1); };
    $('#album-down').onclick = function () { moveAlbum(1); };

    $('#photo-add').onclick = function () {
      if (!album()) { toast('Seleziona o crea prima un album.'); return; }
      $('#file').click();
    };
    $('#file').onchange = function (e) {
      var files = Array.prototype.slice.call(e.target.files).sort(function (a, b) { return a.name < b.name ? -1 : 1; });
      e.target.value = '';
      addPhotos(files);
    };
    $('#photo-remove').onclick = function () {
      var a = album(); if (!a || selPhoto < 0) return;
      var p = a.photos.splice(selPhoto, 1)[0];
      tx('photos', 'readwrite', function (s) { return s.delete(p.id); }); delete urls[p.id];
      selPhoto = -1; saveLib(); render();
    };
    function movePhoto(d) {
      var a = album(), j = selPhoto + d;
      if (!a || selPhoto < 0 || j < 0 || j >= a.photos.length) return;
      swap(a.photos, selPhoto, j); selPhoto = j; saveLib(); render();
    }
    $('#photo-prev').onclick = function () { movePhoto(-1); };
    $('#photo-next').onclick = function () { movePhoto(1); };

    var fonts = FONTS.map(function (f) { return '<option>' + f + '</option>'; }).join('');
    $('#s-titleFont').innerHTML = fonts; $('#s-bodyFont').innerHTML = fonts;
    $('#s-format').innerHTML = FORMATS.map(function (f, i) { return '<option value="' + i + '">' + f.name + '</option>'; }).join('');
    var s = lib.settings;
    $('#s-title').value = s.title; $('#s-subtitle').value = s.subtitle;
    $('#s-titleFont').value = s.titleFont; $('#s-bodyFont').value = s.bodyFont;
    $('#s-format').value = s.format; $('#s-perPage').value = s.perPage;
    $('#s-auto').checked = !!s.auto;
    $('#s-auto').onchange = function () { lib.settings.auto = $('#s-auto').checked; saveLib(); };
    ['title', 'subtitle', 'titleFont', 'bodyFont', 'format', 'perPage'].forEach(function (k) {
      $('#s-' + k).onchange = $('#s-' + k).oninput = function () {
        var v = $('#s-' + k).value;
        lib.settings[k] = (k === 'format' || k === 'perPage') ? parseInt(v, 10) : v;
        saveLib();
      };
    });
    $('#export').onclick = exportPDF;
  }

  // ---------- Immagini ----------
  function makeCanvas(w, h) { var c = document.createElement('canvas'); c.width = w; c.height = h; return c; }

  function fitCanvas(bmp, maxDim) {
    var s = Math.min(1, maxDim / Math.max(bmp.width, bmp.height));
    var c = makeCanvas(Math.round(bmp.width * s), Math.round(bmp.height * s));
    c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height);
    return c;
  }

  function rotateCanvas(src, turns) {
    var t = ((turns % 4) + 4) % 4;
    if (!t) return src;
    var odd = t % 2 === 1, c = makeCanvas(odd ? src.height : src.width, odd ? src.width : src.height), x = c.getContext('2d');
    x.translate(c.width / 2, c.height / 2); x.rotate(t * Math.PI / 2);
    x.drawImage(src, -src.width / 2, -src.height / 2);
    return c;
  }

  function warpCanvas(src, data, corners, maxDim) {
    var sz = Core.outputSize(corners, maxDim);
    var px = Core.warp(data.data, data.width, data.height, corners, sz.w, sz.h);
    if (!px) return null;
    var c = makeCanvas(sz.w, sz.h);
    c.getContext('2d').putImageData(new ImageData(px, sz.w, sz.h), 0, 0);
    return c;
  }

  // Restituisce { corners, score } in coordinate dell'immagine intera, oppure null.
  function detectCorners(canvas) {
    var s = Math.min(1, 400 / Math.max(canvas.width, canvas.height));
    var small = makeCanvas(Math.max(1, Math.round(canvas.width * s)), Math.max(1, Math.round(canvas.height * s)));
    small.getContext('2d').drawImage(canvas, 0, 0, small.width, small.height);
    var d = small.getContext('2d').getImageData(0, 0, small.width, small.height);
    var r = Core.detectBest(d.data, d.width, d.height);
    if (!r) return null;
    return { score: r.score, corners: r.corners.map(function (p) { return { x: p.x / s, y: p.y / s }; }) };
  }

  function defaultCorners(c) {
    var w = c.width, h = c.height;
    return [{ x: w * .08, y: h * .08 }, { x: w * .92, y: h * .08 }, { x: w * .92, y: h * .92 }, { x: w * .08, y: h * .92 }];
  }

  // ---------- Editor ----------
  var ed = { src: null, data: null, corners: [], turns: 0, resolve: null, sc: 1, ox: 0, oy: 0, drag: -1 };

  function sizeCanvas(c) {
    var r = c.parentNode.getBoundingClientRect(), dpr = window.devicePixelRatio || 1;
    c.width = Math.max(10, Math.round(r.width * dpr)); c.height = Math.max(10, Math.round(r.height * dpr));
  }

  function layoutEditor() {
    var c = $('#ed-src'); sizeCanvas(c);
    ed.sc = Math.min((c.width - 30) / ed.src.width, (c.height - 30) / ed.src.height);
    ed.ox = (c.width - ed.src.width * ed.sc) / 2; ed.oy = (c.height - ed.src.height * ed.sc) / 2;
  }

  function drawEditor() {
    var c = $('#ed-src'), x = c.getContext('2d');
    x.clearRect(0, 0, c.width, c.height);
    x.drawImage(ed.src, ed.ox, ed.oy, ed.src.width * ed.sc, ed.src.height * ed.sc);
    var pts = ed.corners.map(function (p) { return { x: ed.ox + p.x * ed.sc, y: ed.oy + p.y * ed.sc }; });
    x.lineWidth = 2; x.strokeStyle = '#ffd400';
    x.beginPath(); pts.forEach(function (p, i) { if (i) x.lineTo(p.x, p.y); else x.moveTo(p.x, p.y); }); x.closePath(); x.stroke();
    pts.forEach(function (p) {
      x.beginPath(); x.arc(p.x, p.y, 11, 0, Math.PI * 2);
      x.fillStyle = 'rgba(255,220,0,.6)'; x.fill(); x.strokeStyle = '#000'; x.lineWidth = 1; x.stroke();
    });
  }

  function finalImage(maxDim) {
    var w = warpCanvas(ed.src, ed.data, ed.corners, maxDim);
    return w ? rotateCanvas(w, ed.turns) : null;
  }

  function updatePreview() {
    var c = $('#ed-prev'); sizeCanvas(c);
    var x = c.getContext('2d'); x.clearRect(0, 0, c.width, c.height);
    var img = finalImage(700);
    if (!img) return;
    var s = Math.min((c.width - 20) / img.width, (c.height - 20) / img.height);
    x.drawImage(img, (c.width - img.width * s) / 2, (c.height - img.height * s) / 2, img.width * s, img.height * s);
  }

  function evPoint(e) {
    var c = $('#ed-src'), r = c.getBoundingClientRect(), k = c.width / r.width;
    return { x: (e.clientX - r.left) * k, y: (e.clientY - r.top) * k };
  }
  function toImage(p) {
    return { x: Math.min(Math.max((p.x - ed.ox) / ed.sc, 0), ed.src.width), y: Math.min(Math.max((p.y - ed.oy) / ed.sc, 0), ed.src.height) };
  }

  function bindEditor() {
    var c = $('#ed-src');
    c.onpointerdown = function (e) {
      var p = evPoint(e), best = 0, bd = 1e12;
      ed.corners.forEach(function (q, i) {
        var d = Math.hypot(ed.ox + q.x * ed.sc - p.x, ed.oy + q.y * ed.sc - p.y);
        if (d < bd) { bd = d; best = i; }
      });
      ed.drag = best; ed.corners[best] = toImage(p); c.setPointerCapture(e.pointerId); drawEditor();
    };
    c.onpointermove = function (e) {
      if (ed.drag < 0) return;
      ed.corners[ed.drag] = toImage(evPoint(e)); drawEditor();
    };
    c.onpointerup = function () { if (ed.drag >= 0) { ed.drag = -1; updatePreview(); } };
    $('#ed-detect').onclick = function () {
      var f = detectCorners(ed.src);
      ed.corners = f ? f.corners : defaultCorners(ed.src);
      if (!f) toast('Angoli non rilevati: posizionali a mano.');
      drawEditor(); updatePreview();
    };
    $('#ed-rotl').onclick = function () { ed.turns--; updatePreview(); };
    $('#ed-rotr').onclick = function () { ed.turns++; updatePreview(); };
    $('#ed-faces').onclick = function () { autoOrient(false); };
    $('#ed-skip').onclick = function () { closeEditor(null); };
    $('#ed-save').onclick = function () {
      var img = finalImage(2200);
      if (!img) { toast('Angoli non validi.'); return; }
      closeEditor(img);
    };
    window.addEventListener('resize', function () {
      if (!$('#editor').hidden) { layoutEditor(); drawEditor(); updatePreview(); }
    });
  }

  function closeEditor(result) {
    $('#editor').hidden = true;
    var r = ed.resolve; ed.resolve = null;
    if (r) r(result);
  }

  function openEditor(srcCanvas, title) {
    return new Promise(function (resolve) {
      ed.src = srcCanvas; ed.data = srcCanvas.getContext('2d').getImageData(0, 0, srcCanvas.width, srcCanvas.height);
      ed.resolve = resolve; ed.turns = 0;
      var found = detectCorners(srcCanvas);
      ed.corners = found ? found.corners : defaultCorners(srcCanvas);
      $('#ed-title').textContent = title;
      $('#ed-note').textContent = found ? 'Angoli rilevati: controllali.' : 'Angoli non rilevati: posizionali a mano.';
      $('#ed-faces').hidden = !('FaceDetector' in window);
      $('#editor').hidden = false;
      layoutEditor(); drawEditor(); updatePreview();
      if ('FaceDetector' in window) autoOrient(true);
    });
  }

  // Prova le 4 rotazioni e restituisce quella con più volti riconosciuti (0 se nessuno).
  function bestTurns(base) {
    if (!('FaceDetector' in window)) return Promise.resolve(0);
    var det = new FaceDetector({ fastMode: true, maxDetectedFaces: 10 }), counts = [], chain = Promise.resolve();
    [0, 1, 2, 3].forEach(function (t) {
      chain = chain.then(function () {
        return det.detect(rotateCanvas(base, t)).then(function (f) { counts[t] = f.length; }, function () { counts[t] = 0; });
      });
    });
    return chain.then(function () {
      var best = 0;
      for (var t = 1; t < 4; t++) if (counts[t] > counts[best]) best = t;
      return counts[best] > 0 ? best : 0;
    });
  }

  function autoOrient(silent) {
    if (!('FaceDetector' in window)) { if (!silent) toast('Il rilevamento volti non è disponibile in questo browser: usa ↺ ↻.'); return Promise.resolve(); }
    var base = finalImage(700);
    if (!base) return Promise.resolve();
    return bestTurns(base).then(function (t) {
      if (t) { ed.turns += t; updatePreview(); }
      else if (!silent) toast('Nessun volto trovato: usa ↺ ↻.');
    });
  }

  // Modalità automatica: se gli angoli sono affidabili ritaglia e orienta senza aprire l'editor.
  function autoProcess(canvas) {
    var found = detectCorners(canvas);
    if (!found || found.score < 0.9) return Promise.resolve(null);
    var data = canvas.getContext('2d').getImageData(0, 0, canvas.width, canvas.height);
    var warped = warpCanvas(canvas, data, found.corners, 2200);
    if (!warped) return Promise.resolve(null);
    var small = warpCanvas(canvas, data, found.corners, 700);
    return bestTurns(small).then(function (t) { return rotateCanvas(warped, t); });
  }

  function saveResult(a, out) {
    return new Promise(function (r) { out.toBlob(r, 'image/jpeg', 0.9); }).then(function (blob) {
      var id = uid();
      return tx('photos', 'readwrite', function (s) { return s.put(blob, id); }).then(function () {
        a.photos.push({ id: id }); return saveLib();
      }).then(render);
    });
  }

  function addPhotos(files) {
    var a = album(), n = files.length, i = 0, auto = !!lib.settings.auto, manual = 0;
    function next() {
      if (i >= n) {
        if (auto && manual) toast(manual + ' foto da controllare a mano: gli angoli non erano abbastanza sicuri.');
        return Promise.resolve();
      }
      var f = files[i++], idx = i;
      return createImageBitmap(f, { imageOrientation: 'from-image' }).catch(function () { return createImageBitmap(f); })
        .then(function (bmp) {
          var c = fitCanvas(bmp, 2400);
          if (!auto) return openEditor(c, 'Foto ' + idx + ' di ' + n + ' — ' + f.name);
          $('#album-title').textContent = 'Elaboro foto ' + idx + ' di ' + n + '…';
          return new Promise(function (r) { setTimeout(r, 20); }).then(function () { return autoProcess(c); }).then(function (res) {
            if (res) return res;
            manual++;
            return openEditor(c, 'Da controllare — ' + f.name);
          });
        }, function () { toast(f.name + ': formato non supportato (usa JPEG o PNG, non HEIC).'); return null; })
        .then(function (out) { return out ? saveResult(a, out) : null; })
        .then(next);
    }
    return next();
  }

  // ---------- PDF ----------
  var SCALE = 2.5;
  var DARK = '#1a1717', PAPER = '#f7f2e8', ACCENT = '#c79e52', INK = '#2b2622';

  function newPage(w, h) {
    var c = makeCanvas(Math.round(w * SCALE), Math.round(h * SCALE)), x = c.getContext('2d');
    x.scale(SCALE, SCALE); x.textBaseline = 'top';
    return { c: c, x: x, w: w, h: h };
  }
  function fam(f) { return '"' + f + '", Georgia, serif'; }

  function wrap(x, text, maxW) {
    var words = String(text).split(/\s+/), lines = [], line = '';
    words.forEach(function (w) {
      var t = line ? line + ' ' + w : w;
      if (line && x.measureText(t).width > maxW) { lines.push(line); line = w; } else line = t;
    });
    if (line) lines.push(line);
    return lines;
  }

  // Disegna testo a capo; restituisce l'altezza usata.
  function text(p, str, family, size, color, x0, y, maxW, align) {
    p.x.font = size + 'px ' + fam(family); p.x.fillStyle = color; p.x.textAlign = align;
    var lines = wrap(p.x, str, maxW), lh = size * 1.25;
    var ax = align === 'center' ? x0 + maxW / 2 : align === 'right' ? x0 + maxW : x0;
    lines.forEach(function (l, i) { p.x.fillText(l, ax, y + i * lh); });
    return lines.length * lh;
  }
  function textHeight(p, str, family, size, maxW) {
    p.x.font = size + 'px ' + fam(family);
    return wrap(p.x, str, maxW).length * size * 1.25;
  }
  function hline(p, y, x1, x2) {
    p.x.strokeStyle = ACCENT; p.x.lineWidth = 1; p.x.beginPath(); p.x.moveTo(x1, y); p.x.lineTo(x2, y); p.x.stroke();
  }
  function fill(p, color) { p.x.fillStyle = color; p.x.fillRect(0, 0, p.w, p.h); }

  function gridFor(per, portrait) {
    if (per === 1) return { cols: 1, rows: 1 };
    if (per === 2) return portrait ? { cols: 1, rows: 2 } : { cols: 2, rows: 1 };
    if (per === 4) return { cols: 2, rows: 2 };
    return portrait ? { cols: 2, rows: 3 } : { cols: 3, rows: 2 };
  }

  function coverPage(f, s) {
    var p = newPage(f.w, f.h); fill(p, DARK);
    var maxW = f.w - 100, th = textHeight(p, s.title, s.titleFont, 46, maxW);
    text(p, s.title, s.titleFont, 46, ACCENT, 50, f.h * 0.40 - th, maxW, 'center');
    hline(p, f.h * 0.42, f.w * 0.3, f.w * 0.7);
    text(p, s.subtitle, s.bodyFont, 18, '#d9d9d9', 50, f.h * 0.45, maxW, 'center');
    var count = lib.albums.reduce(function (n, a) { return n + a.photos.length; }, 0);
    text(p, lib.albums.length + ' album · ' + count + ' fotografie', s.bodyFont, 11, '#999', 50, f.h - 70, maxW, 'center');
    return p;
  }

  function footer(p, s, pageNo, albumName) {
    text(p, String(pageNo), s.bodyFont, 9, '#666', 0, p.h - 40, p.w, 'center');
    if (albumName) text(p, albumName.toUpperCase(), s.bodyFont, 9, ACCENT, 50, 30, p.w - 100, 'center');
  }

  function indexPage(f, s, n, rows, starts, pageNo) {
    var p = newPage(f.w, f.h); fill(p, PAPER);
    text(p, 'Indice', s.titleFont, 32, INK, 60, 60, f.w - 120, 'left');
    hline(p, 108, 60, f.w - 60);
    var y = 130, first = n * rows, last = Math.min(first + rows, lib.albums.length);
    for (var i = first; i < last; i++) {
      text(p, (i + 1) + '. ' + lib.albums[i].name, s.bodyFont, 15, INK, 60, y, f.w - 180, 'left');
      text(p, String(starts[i]), s.bodyFont, 15, INK, f.w - 140, y, 80, 'right');
      y += 30;
    }
    footer(p, s, pageNo, null);
    return p;
  }

  function separatorPage(f, s, a, number) {
    var p = newPage(f.w, f.h); fill(p, DARK);
    var maxW = f.w - 100;
    text(p, 'ALBUM ' + (number < 10 ? '0' : '') + number, s.bodyFont, 13, ACCENT, 50, f.h * 0.34, maxW, 'center');
    hline(p, f.h * 0.38, f.w * 0.35, f.w * 0.65);
    var h = text(p, a.name, s.titleFont, 40, '#f2f2f2', 50, f.h * 0.42, maxW, 'center');
    text(p, a.photos.length + ' fotografie', s.bodyFont, 12, '#999', 50, f.h * 0.42 + h + 14, maxW, 'center');
    return p;
  }

  function photoPage(f, s, a, photos, bitmaps, pageNo) {
    var p = newPage(f.w, f.h); fill(p, PAPER);
    var g = gridFor(s.perPage, f.h >= f.w), area = { x: 48, y: 70, w: f.w - 96, h: f.h - 70 - 64 }, gap = 18;
    var cw = (area.w - gap * (g.cols - 1)) / g.cols, ch = (area.h - gap * (g.rows - 1)) / g.rows;
    bitmaps.forEach(function (bmp, i) {
      var col = i % g.cols, row = Math.floor(i / g.cols);
      var cx = area.x + col * (cw + gap) + 8, cy = area.y + row * (ch + gap) + 8, aw = cw - 16, ah = ch - 16;
      var k = Math.min(aw / bmp.width, ah / bmp.height), w = bmp.width * k, h = bmp.height * k;
      var x = cx + (aw - w) / 2, y = cy + (ah - h) / 2;
      p.x.save(); p.x.shadowColor = 'rgba(0,0,0,.35)'; p.x.shadowBlur = 5; p.x.shadowOffsetY = 2;
      p.x.fillStyle = '#fff'; p.x.fillRect(x - 6, y - 6, w + 12, h + 12); p.x.restore();
      p.x.drawImage(bmp, x, y, w, h);
    });
    footer(p, s, pageNo, a.name);
    return p;
  }

  function pageToPDF(p) {
    return new Promise(function (res) { p.c.toBlob(res, 'image/jpeg', 0.88); }).then(function (b) { return b.arrayBuffer(); })
      .then(function (buf) { return { wPt: p.w, hPt: p.h, imgW: p.c.width, imgH: p.c.height, jpeg: new Uint8Array(buf) }; });
  }

  function exportPDF() {
    if (!lib.albums.length) { toast('Non ci sono album da esportare.'); return; }
    var s = lib.settings, f = FORMATS[s.format] || FORMATS[0], btn = $('#export'), prog = $('#progress');
    btn.disabled = true; prog.hidden = false; prog.textContent = 'Preparo i font…';
    var sample = 'AaBbÈè0123';
    Promise.all([s.titleFont, s.bodyFont].map(function (n) { return document.fonts.load('20px "' + n + '"', sample).catch(function () { }); }))
      .then(function () {
        var rows = Math.max(1, Math.floor((f.h - 220) / 30)), indexPages = Math.max(1, Math.ceil(lib.albums.length / rows));
        var per = Math.max(1, s.perPage), starts = [], next = 2 + indexPages;
        lib.albums.forEach(function (a) { starts.push(next); next += 1 + Math.ceil(a.photos.length / per); });
        var total = next - 1, done = 0, out = [];
        function add(p) {
          return pageToPDF(p).then(function (r) { out.push(r); done++; prog.textContent = 'Pagina ' + done + ' di ' + total + '…'; });
        }
        var chain = add(coverPage(f, s)), pageNo = 1;
        for (var ip = 0; ip < indexPages; ip++) (function (ip) {
          chain = chain.then(function () { return add(indexPage(f, s, ip, rows, starts, ip + 2)); });
        })(ip);
        pageNo = 1 + indexPages;
        lib.albums.forEach(function (a, ai) {
          pageNo++; (function (pn) { chain = chain.then(function () { return add(separatorPage(f, s, a, ai + 1)); }); })(pageNo);
          for (var j = 0; j < a.photos.length; j += per) {
            pageNo++;
            (function (pn, group) {
              chain = chain.then(function () {
                return Promise.all(group.map(function (ph) {
                  return tx('photos', 'readonly', function (st) { return st.get(ph.id); }).then(function (b) { return createImageBitmap(b); });
                })).then(function (bmps) {
                  var page = photoPage(f, s, a, group, bmps, pn);
                  bmps.forEach(function (b) { if (b.close) b.close(); });
                  return add(page);
                });
              });
            })(pageNo, a.photos.slice(j, j + per));
          }
        });
        return chain.then(function () { return out; });
      })
      .then(function (pages) {
        var blob = new Blob([Core.buildPDF(pages)], { type: 'application/pdf' });
        var a = document.createElement('a');
        a.href = URL.createObjectURL(blob); a.download = 'Catalogo.pdf';
        document.body.appendChild(a); a.click(); a.remove();
        prog.textContent = 'PDF creato (' + pages.length + ' pagine).';
      })
      .catch(function (err) { console.error(err); toast('Esportazione non riuscita: ' + (err && err.message || err)); prog.hidden = true; })
      .then(function () { btn.disabled = false; });
  }

  // ---------- Avvio ----------
  openDB().then(function (d) {
    db = d;
    return tx('kv', 'readonly', function (s) { return s.get('library'); });
  }).then(function (saved) {
    if (saved) {
      lib = saved; lib.settings = Object.assign({}, DEFAULTS, saved.settings);
    }
    bindUI(); bindEditor(); render();
    if ('serviceWorker' in navigator && location.protocol.indexOf('http') === 0) navigator.serviceWorker.register('sw.js').catch(function () { });
  }).catch(function (e) { document.body.textContent = 'Impossibile aprire l\'archivio del browser: ' + e; });
})();
