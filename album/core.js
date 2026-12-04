(function (root) {
  'use strict';

  function solveLinear(A, b) {
    var n = b.length, i, r, c;
    for (i = 0; i < n; i++) {
      var p = i;
      for (r = i + 1; r < n; r++) if (Math.abs(A[r][i]) > Math.abs(A[p][i])) p = r;
      var t = A[i]; A[i] = A[p]; A[p] = t;
      var tb = b[i]; b[i] = b[p]; b[p] = tb;
      var d = A[i][i];
      if (Math.abs(d) < 1e-12) return null;
      for (r = i + 1; r < n; r++) {
        var f = A[r][i] / d;
        for (c = i; c < n; c++) A[r][c] -= f * A[i][c];
        b[r] -= f * b[i];
      }
    }
    var x = new Array(n);
    for (i = n - 1; i >= 0; i--) {
      var s = b[i];
      for (c = i + 1; c < n; c++) s -= A[i][c] * x[c];
      x[i] = s / A[i][i];
    }
    return x;
  }

  // Omografia che porta i punti from[i] (u,v) nei punti to[i] (x,y).
  function homography(from, to) {
    var A = [], b = [];
    for (var i = 0; i < 4; i++) {
      var u = from[i].x, v = from[i].y, x = to[i].x, y = to[i].y;
      A.push([u, v, 1, 0, 0, 0, -u * x, -v * x]); b.push(x);
      A.push([0, 0, 0, u, v, 1, -u * y, -v * y]); b.push(y);
    }
    return solveLinear(A, b);
  }

  function dist(a, b) { return Math.hypot(a.x - b.x, a.y - b.y); }

  // corners: alto-sx, alto-dx, basso-dx, basso-sx (pixel, origine in alto a sinistra)
  function outputSize(c, maxDim) {
    var w = (dist(c[0], c[1]) + dist(c[3], c[2])) / 2;
    var h = (dist(c[0], c[3]) + dist(c[1], c[2])) / 2;
    var s = Math.min(1, maxDim / Math.max(w, h, 1));
    return { w: Math.max(1, Math.round(w * s)), h: Math.max(1, Math.round(h * s)) };
  }

  // Restituisce i pixel RGBA raddrizzati (campionamento bilineare) oppure null.
  function warp(src, sw, sh, corners, ow, oh) {
    var h = homography([{ x: 0, y: 0 }, { x: ow, y: 0 }, { x: ow, y: oh }, { x: 0, y: oh }], corners);
    if (!h) return null;
    var out = new Uint8ClampedArray(ow * oh * 4);
    for (var j = 0; j < oh; j++) {
      for (var i = 0; i < ow; i++) {
        var u = i + 0.5, v = j + 0.5;
        var den = h[6] * u + h[7] * v + 1;
        var x = (h[0] * u + h[1] * v + h[2]) / den - 0.5;
        var y = (h[3] * u + h[4] * v + h[5]) / den - 0.5;
        var o = (j * ow + i) * 4;
        if (!(x > -1 && y > -1 && x < sw && y < sh)) { out[o] = out[o + 1] = out[o + 2] = 255; out[o + 3] = 255; continue; }
        var x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0;
        var xa = Math.min(Math.max(x0, 0), sw - 1), xb = Math.min(Math.max(x0 + 1, 0), sw - 1);
        var ya = Math.min(Math.max(y0, 0), sh - 1), yb = Math.min(Math.max(y0 + 1, 0), sh - 1);
        var p00 = (ya * sw + xa) * 4, p10 = (ya * sw + xb) * 4, p01 = (yb * sw + xa) * 4, p11 = (yb * sw + xb) * 4;
        for (var k = 0; k < 3; k++) {
          out[o + k] = (src[p00 + k] * (1 - fx) + src[p10 + k] * fx) * (1 - fy) +
            (src[p01 + k] * (1 - fx) + src[p11 + k] * fx) * fy;
        }
        out[o + 3] = 255;
      }
    }
    return out;
  }

  function otsu(vals, n) {
    var hist = new Array(256).fill(0), i, sum = 0;
    for (i = 0; i < n; i++) hist[vals[i]]++;
    for (i = 0; i < 256; i++) sum += i * hist[i];
    var wb = 0, sb = 0, best = -1, thr = 128;
    for (i = 0; i < 256; i++) {
      wb += hist[i]; if (!wb) continue;
      var wf = n - wb; if (!wf) break;
      sb += i * hist[i];
      var mb = sb / wb, mf = (sum - sb) / wf, v = wb * wf * (mb - mf) * (mb - mf);
      if (v > best) { best = v; thr = i; }
    }
    return thr;
  }

  function blur3(src, w, h) {
    var out = new Uint8Array(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var s = 0, c = 0;
        for (var dy = -1; dy <= 1; dy++) for (var dx = -1; dx <= 1; dx++) {
          var xx = x + dx, yy = y + dy;
          if (xx >= 0 && yy >= 0 && xx < w && yy < h) { s += src[yy * w + xx]; c++; }
        }
        out[y * w + x] = s / c;
      }
    }
    return out;
  }

  function median(arr) { var a = arr.slice().sort(function (p, q) { return p - q; }); return a[a.length >> 1]; }

  // Pixel raggiungibili da `seeds` attraverso pixel con mask === value (4 vicini).
  function flood(mask, w, h, seeds, value, seen) {
    var stack = [], pix = [], k;
    for (k = 0; k < seeds.length; k++) if (!seen[seeds[k]] && mask[seeds[k]] === value) { seen[seeds[k]] = 1; stack.push(seeds[k]); }
    while (stack.length) {
      var p = stack.pop(); pix.push(p);
      var px = p % w;
      if (px > 0 && !seen[p - 1] && mask[p - 1] === value) { seen[p - 1] = 1; stack.push(p - 1); }
      if (px < w - 1 && !seen[p + 1] && mask[p + 1] === value) { seen[p + 1] = 1; stack.push(p + 1); }
      if (p >= w && !seen[p - w] && mask[p - w] === value) { seen[p - w] = 1; stack.push(p - w); }
      if (p < w * (h - 1) && !seen[p + w] && mask[p + w] === value) { seen[p + w] = 1; stack.push(p + w); }
    }
    return pix;
  }

  function borderIndices(w, h) {
    var b = [], x, y;
    for (x = 0; x < w; x++) { b.push(x); b.push((h - 1) * w + x); }
    for (y = 1; y < h - 1; y++) { b.push(y * w); b.push(y * w + w - 1); }
    return b;
  }

  // Dato un mask (1 = candidato foto) riempie i buchi, prende la componente più grande
  // e ne ricava il quadrilatero con un punteggio: area della componente / area del quadrilatero.
  function analyse(mask, w, h) {
    var n = w * h, i, border = borderIndices(w, h);
    var reach = new Uint8Array(n);
    flood(mask, w, h, border, 0, reach);
    var fg = new Uint8Array(n);
    for (i = 0; i < n; i++) fg[i] = reach[i] ? 0 : 1;
    var seen = new Uint8Array(n), bestPix = null;
    for (i = 0; i < n; i++) {
      if (seen[i] || !fg[i]) continue;
      var pix = flood(fg, w, h, [i], 1, seen);
      if (!bestPix || pix.length > bestPix.length) bestPix = pix;
    }
    if (!bestPix || bestPix.length < n * 0.08 || bestPix.length > n * 0.97) return null;
    var tl, tr, br, bl, sTL = 1e9, sBR = -1e9, dTR = -1e9, dBL = 1e9;
    for (i = 0; i < bestPix.length; i++) {
      var q = bestPix[i], qx = q % w, qy = (q - qx) / w, s = qx + qy, d = qx - qy;
      if (s < sTL) { sTL = s; tl = { x: qx, y: qy }; }
      if (s > sBR) { sBR = s; br = { x: qx, y: qy }; }
      if (d > dTR) { dTR = d; tr = { x: qx, y: qy }; }
      if (d < dBL) { dBL = d; bl = { x: qx, y: qy }; }
    }
    var c = [tl, tr, br, bl], area = 0;
    for (i = 0; i < 4; i++) { var a = c[i], b = c[(i + 1) % 4]; area += a.x * b.y - b.x * a.y; }
    area = Math.abs(area) / 2;
    if (area < 1) return null;
    return { corners: c, score: Math.min(1, bestPix.length / area) };
  }

  // Cerca la foto con due metodi (luminosità e distanza di colore dallo sfondo) e tiene il
  // risultato più "rettangolare". Restituisce { corners, score } oppure null.
  function detectBest(rgba, w, h) {
    var n = w * h, i, gray = new Uint8Array(n);
    for (i = 0; i < n; i++) gray[i] = Math.round(0.299 * rgba[i * 4] + 0.587 * rgba[i * 4 + 1] + 0.114 * rgba[i * 4 + 2]);
    gray = blur3(gray, w, h);
    var border = borderIndices(w, h), cand = [];

    var thr = otsu(gray, n), maskA = new Uint8Array(n), high = 0;
    for (i = 0; i < n; i++) maskA[i] = gray[i] > thr ? 1 : 0;
    for (i = 0; i < border.length; i++) high += maskA[border[i]];
    if (high / border.length > 0.5) for (i = 0; i < n; i++) maskA[i] = 1 - maskA[i];
    cand.push(maskA);

    var bg = [0, 0, 0], ch, dist = new Uint8Array(n);
    for (ch = 0; ch < 3; ch++) bg[ch] = median(border.map(function (p) { return rgba[p * 4 + ch]; }));
    for (i = 0; i < n; i++) {
      dist[i] = Math.min(255, Math.max(Math.abs(rgba[i * 4] - bg[0]), Math.abs(rgba[i * 4 + 1] - bg[1]), Math.abs(rgba[i * 4 + 2] - bg[2])) * 2);
    }
    dist = blur3(dist, w, h);
    var thrB = Math.max(otsu(dist, n), 20), maskB = new Uint8Array(n);
    for (i = 0; i < n; i++) maskB[i] = dist[i] > thrB ? 1 : 0;
    cand.push(maskB);

    var best = null;
    cand.forEach(function (m) {
      var r = analyse(m, w, h);
      if (r && (!best || r.score > best.score)) best = r;
    });
    return best && best.score >= 0.75 ? best : null;
  }

  // pages: [{wPt, hPt, imgW, imgH, jpeg: Uint8Array}]
  function buildPDF(pages) {
    var enc = new TextEncoder(), chunks = [], offset = 0, offsets = [];
    function push(x) {
      var u = typeof x === 'string' ? enc.encode(x) : x;
      chunks.push(u); offset += u.length;
    }
    function begin(n) { offsets[n] = offset; push(n + ' 0 obj\n'); }
    function f(v) { return String(Math.round(v * 100) / 100); }

    push('%PDF-1.4\n');
    push(new Uint8Array([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]));
    begin(1); push('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    var kids = pages.map(function (_, i) { return (5 + 3 * i) + ' 0 R'; }).join(' ');
    begin(2); push('<< /Type /Pages /Kids [' + kids + '] /Count ' + pages.length + ' >>\nendobj\n');
    pages.forEach(function (p, i) {
      var img = 3 + 3 * i, con = 4 + 3 * i, pg = 5 + 3 * i;
      begin(img);
      push('<< /Type /XObject /Subtype /Image /Width ' + p.imgW + ' /Height ' + p.imgH +
        ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + p.jpeg.length + ' >>\nstream\n');
      push(p.jpeg); push('\nendstream\nendobj\n');
      var content = 'q ' + f(p.wPt) + ' 0 0 ' + f(p.hPt) + ' 0 0 cm /Im0 Do Q';
      begin(con); push('<< /Length ' + content.length + ' >>\nstream\n' + content + '\nendstream\nendobj\n');
      begin(pg);
      push('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + f(p.wPt) + ' ' + f(p.hPt) + '] /Resources << /XObject << /Im0 ' +
        img + ' 0 R >> >> /Contents ' + con + ' 0 R >>\nendobj\n');
    });
    var total = 3 + 3 * pages.length, xref = offset;
    push('xref\n0 ' + total + '\n0000000000 65535 f \n');
    for (var n = 1; n < total; n++) push(String(offsets[n]).padStart(10, '0') + ' 00000 n \n');
    push('trailer\n<< /Size ' + total + ' /Root 1 0 R >>\nstartxref\n' + xref + '\n%%EOF\n');
    var out = new Uint8Array(offset), pos = 0;
    chunks.forEach(function (c) { out.set(c, pos); pos += c.length; });
    return out;
  }

  var api = { homography: homography, outputSize: outputSize, warp: warp, detectBest: detectBest, buildPDF: buildPDF };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.Core = api;
})(typeof self !== 'undefined' ? self : this);
