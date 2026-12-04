/* Injetado no FIM de cada HTML canônico. Troca SÓ a pintura da silhueta do inimigo (a forma de retângulos do HTML)
   pela silhueta real do jogo + animação de morte. Efeito da magia, HUD e palco continuam os do HTML canônico. */
(function () {
  var SIL = window.parent.__SILS_READY;          // [{img, w, h}] 3 silhuetas reais, carregadas pelo protótipo antes do iframe
  var DUR = { 1: 0.30, 2: 0.30, 3: 0.40, 4: 0.35, 5: 1.85, 6: 1.70 };   // enemy_death_fx.gd / eye_collapse_fx.gd / ascend_fx.gd
  var CREAM = [243, 230, 200], RUBRO = [192, 48, 42], RUBRO_DEEP = [110, 24, 23], OCRE = [224, 164, 58], BLACK = [0, 0, 0];
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  var BOIL_FPS = 12.0, BLINK_STEP = 0.05;
  var GAME_BOX = [156 * 1.5, 166 * 1.5];         // SPRITE_BOX do playable_hud.gd na tela de 816 px (544 x 1,5)

  window.__death = { style: 4, hit: {}, dead: [] };

  function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }
  function lerpC(a, b, k) { return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k]; }
  function rgba(c, a) { return 'rgba(' + Math.round(c[0]) + ',' + Math.round(c[1]) + ',' + Math.round(c[2]) + ',' + (a == null ? 1 : a) + ')'; }
  function parseCss(s) {
    var m = /^#([0-9a-f]{6})$/i.exec(s);
    if (m) return [parseInt(m[1].slice(0, 2), 16), parseInt(m[1].slice(2, 4), 16), parseInt(m[1].slice(4, 6), 16), 1];
    var r = /rgba?\(([^)]+)\)/.exec(s);
    if (r) { var p = r[1].split(',').map(Number); return [p[0], p[1], p[2], p.length > 3 ? p[3] : 1]; }
    return [0, 0, 0, 1];
  }

  function foeIndex(foe) {
    var i = FOES.indexOf(foe);
    if (i >= 0) return i;
    for (var k = 0; k < FOES.length; k++) if (FOES[k].x === foe.x && FOES[k].y === foe.y) return k;   // cópia do alvo morto (sem nome)
    return -1;
  }
  function silFor(i) { return SIL[((i % SIL.length) + SIL.length) % SIL.length]; }
  window.__gone = function (foe) {
    var D = window.__death, i = foeIndex(foe);
    if (D.dead.indexOf(i) >= 0) return true;
    var h = D.hit[i];
    if (h == null) return false;
    return t - h >= DUR[D.style];
  };

  /* retângulo da arte: a silhueta cabe na caixa do inimigo (como o jogo: preserva a proporção, pés no chão da caixa) */
  function artRect(foe, x, y, s) {
    var bw = foe.w * 1.12, bh = foe.h * 1.14;
    var f = Math.min(bw / s.w, bh / s.h);
    var w = s.w * f, h = s.h * f;
    var gf = Math.min(GAME_BOX[0] / s.w, GAME_BOX[1] / s.h);
    var ds = h / (s.h * gf);                       // escala do efeito em relação ao tamanho que a figura tem no jogo
    return { x: x - w / 2, y: y + foe.h * 0.52 - h, w: w, h: h, ds: ds };
  }

  /* desenho de região da máscara branca, tingida */
  var scratch = document.createElement('canvas'), sctx = scratch.getContext('2d');
  var tintCache = new Map();
  function tinted(s, col) {
    var key = s.w + 'x' + s.h + ':' + Math.round(col[0]) + ',' + Math.round(col[1]) + ',' + Math.round(col[2]);
    var c = tintCache.get(key);
    if (c) return c;
    if (tintCache.size > 80) tintCache.clear();
    c = document.createElement('canvas'); c.width = s.w; c.height = s.h;
    var g = c.getContext('2d');
    g.drawImage(s.img, 0, 0);
    g.globalCompositeOperation = 'source-in';
    g.fillStyle = rgba(col);
    g.fillRect(0, 0, s.w, s.h);
    tintCache.set(key, c);
    return c;
  }
  function drawFull(s, r, col, alpha) {
    ctx.save(); ctx.imageSmoothingEnabled = false;
    if (alpha != null) ctx.globalAlpha = alpha;
    ctx.drawImage(tinted(s, col), r.x, r.y, r.w, r.h);
    ctx.restore();
  }
  function drawRegionCached(s, d, src, col) {
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(tinted(s, col), src[0], src[1], src[2], src[3], d[0], d[1], d[2], d[3]);
  }
  function drawRegionFree(s, d, src, col, alpha) {      // cor diferente por célula (olho / ascensão)
    var w = Math.max(1, Math.ceil(d[2])), h = Math.max(1, Math.ceil(d[3]));
    if (scratch.width !== w || scratch.height !== h) { scratch.width = w; scratch.height = h; }
    sctx.globalCompositeOperation = 'source-over';
    sctx.clearRect(0, 0, w, h);
    sctx.imageSmoothingEnabled = false;
    sctx.drawImage(s.img, src[0], src[1], src[2], src[3], 0, 0, w, h);
    sctx.globalCompositeOperation = 'source-in';
    sctx.fillStyle = rgba(col);
    sctx.fillRect(0, 0, w, h);
    ctx.save(); ctx.globalAlpha = alpha; ctx.imageSmoothingEnabled = false;
    ctx.drawImage(scratch, d[0], d[1], d[2], d[3]);
    ctx.restore();
  }

  /* ---------------- enemy_death_fx.gd ---------------- */
  function blink(s, art, t0, ink) {
    var phase = Math.floor(t0 / BLINK_STEP);
    if (phase === 0 || phase === 2) drawFull(s, art, CREAM);
    else if (phase === 1) drawFull(s, art, ink);
  }
  function squash(s, art, t0, ink) {
    var k = clamp(t0 / DUR[2], 0, 1);
    var h = art.h * (1 - k * k), w = art.w * (1 + 0.5 * k);
    var col = lerpC(CREAM, RUBRO, clamp(k * 2, 0, 1));
    if (k < 0.2) col = lerpC(ink, CREAM, k / 0.2);
    drawFull(s, { x: art.x + art.w / 2 - w / 2, y: art.y + art.h - h, w: w, h: Math.max(h, 1) }, col);
  }
  function pixelate(s, art, t0, ink, total, S) {
    var px = 4 * S;
    var cols = Math.ceil(art.w / px), rows = Math.ceil(art.h / px);
    var lim = clamp(t0 / total, 0, 1) * 1.05;
    var col = lerpC(ink, CREAM, clamp(1 - t0 / 0.08, 0, 1));
    for (var r = 0; r < rows; r++) for (var c = 0; c < cols; c++) {
      var th = (BAYER[(r % 4) * 4 + (c % 4)] + 0.5) / 16 * 0.6 + (1 - r / rows) * 0.4;
      if (lim > th) continue;
      drawRegionCached(s,
        [art.x + c * px, art.y + r * px, px, px],
        [c * px / art.w * s.w, r * px / art.h * s.h, px / art.w * s.w, px / art.h * s.h], col);
    }
  }
  function combo(s, art, t0, ink, S) {
    if (t0 < BLINK_STEP * 3) blink(s, art, t0, ink);
    else pixelate(s, art, t0 - BLINK_STEP * 3, CREAM, 0.20, S);
  }

  /* ---------------- helpers de eye_collapse_fx.gd / ascend_fx.gd ---------------- */
  function easeIn(x) { x = clamp(x, 0, 1); return x * x; }
  function easeOut(x) { x = clamp(x, 0, 1); return 1 - (1 - x) * (1 - x); }
  function shadow(art, alpha, S) {
    if (alpha <= 0) return;
    ctx.save();
    ctx.translate(art.x + art.w / 2, art.y + art.h + 4 * S); ctx.scale(1, 6 / 44);
    ctx.fillStyle = 'rgba(0,0,0,' + alpha + ')';
    ctx.beginPath(); ctx.arc(0, 0, art.w * 0.42, 0, Math.PI * 2); ctx.fill();
    ctx.restore();
  }
  function halo(s, art, col, a, spread) {
    if (a <= 0) return;
    [[spread, 0], [-spread, 0], [0, spread], [0, -spread]].forEach(function (o) {
      drawFullAlphaCol(s, { x: art.x + o[0], y: art.y + o[1], w: art.w, h: art.h }, col, a);
    });
  }
  function drawFullAlphaCol(s, r, col, a) { drawFull(s, r, col, a); }

  /* ---------------- eye_collapse_fx.gd ---------------- */
  function drawEye(center, w, openness, look, glow, S) {
    ctx.save(); ctx.lineWidth = 2 * S;
    if (openness <= 0.02) {
      ctx.strokeStyle = rgba(RUBRO); ctx.beginPath();
      ctx.moveTo(center[0] - w * 0.5, center[1]); ctx.lineTo(center[0] + w * 0.5, center[1]); ctx.stroke();
      ctx.restore(); return;
    }
    var h = w * 0.28 * openness, n = 14, upper = [], lower = [];
    for (var i = 0; i <= n; i++) {
      var u = -1 + 2 * i / n, y = h * (1 - u * u);
      upper.push([center[0] + u * w * 0.5, center[1] - y]);
      lower.push([center[0] + u * w * 0.5, center[1] + y * 0.8]);
    }
    if (glow > 0) for (var g = 0; g < 3; g++) {
      ctx.fillStyle = rgba(RUBRO, glow * 0.12); ctx.beginPath(); ctx.arc(center[0], center[1], w * (0.55 + 0.14 * g), 0, Math.PI * 2); ctx.fill();
    }
    ctx.fillStyle = rgba(CREAM); ctx.beginPath();
    upper.forEach(function (p, k) { k ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1]); });
    for (var j = lower.length - 1; j >= 0; j--) ctx.lineTo(lower[j][0], lower[j][1]);
    ctx.closePath(); ctx.fill();
    var ir = Math.min(h * 0.95, w * 0.17), lc = [center[0] + look[0], center[1] + look[1]];
    ctx.fillStyle = rgba(RUBRO); ctx.beginPath(); ctx.arc(lc[0], lc[1], ir, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = rgba(RUBRO_DEEP); ctx.beginPath(); ctx.arc(lc[0], lc[1], ir * 0.62, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = '#000'; ctx.fillRect(lc[0] - 1.5 * S, lc[1] - ir * 0.85, 3 * S, ir * 1.7);
    ctx.strokeStyle = rgba(RUBRO);
    [upper, lower].forEach(function (line) { ctx.beginPath(); line.forEach(function (p, k) { k ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1]); }); ctx.stroke(); });
    ctx.lineWidth = 1.5 * S;
    for (var q = 0; q < 7; q++) {
      var uu = -0.75 + 1.5 * q / 6, base = [center[0] + uu * w * 0.5, center[1] - h * (1 - uu * uu)];
      ctx.beginPath(); ctx.moveTo(base[0], base[1]); ctx.lineTo(base[0] + uu * 4 * S, base[1] + (-5 - 3 * openness) * S); ctx.stroke();
    }
    ctx.restore();
  }
  function eyeCollapse(s, art, t0, ink, seed, S) {
    var total = DUR[5], bt = Math.floor(t0 * BOIL_FPS) / BOIL_FPS;
    var openT = clamp((t0 - 0.12) / 0.33, 0, 1), closeT = clamp((t0 - 1.45) / 0.32, 0, 1);
    var openness = easeOut(openT) * (1 - easeIn(closeT));
    var pull = t0 - 0.85;
    var eyeC = [art.x + art.w / 2, art.y + art.h * 0.36], eyeW = art.w * 0.62;
    var fade = 1 - clamp((t0 - 1.5) / (total - 1.5), 0, 1);
    shadow(art, 1, S);
    if (t0 > 1.1) {
      var stain = clamp((t0 - 1.1) / 0.4, 0, 1) * fade;
      ctx.save(); ctx.translate(art.x + art.w / 2, art.y + art.h + 3 * S); ctx.scale(1, 0.14);
      ctx.fillStyle = rgba(RUBRO_DEEP, stain * 0.9); ctx.beginPath(); ctx.arc(0, 0, art.w * 0.4, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = 'rgba(0,0,0,' + stain + ')'; ctx.beginPath(); ctx.arc(0, 0, art.w * 0.3, 0, Math.PI * 2); ctx.fill();
      ctx.restore();
    }
    var cols = 9, rows = 13, cw = art.w / cols, ch = art.h / rows;
    var tremorAmp = clamp((t0 - 0.45) / 0.4, 0, 1) * (1 - clamp(pull / 0.3, 0, 1));
    if (pull < 0) halo(s, art, RUBRO, 0.45 * clamp(t0 / 0.3, 0, 1) * (0.7 + 0.3 * Math.sin(bt * 26)), 3 * S);
    for (var r = 0; r < rows; r++) for (var c = 0; c < cols; c++) {
      var src = [c / cols * s.w, r / rows * s.h, s.w / cols, s.h / rows];
      var home = [art.x + c * cw, art.y + r * ch], center = [home[0] + cw * 0.5, home[1] + ch * 0.5];
      var dist = Math.hypot(center[0] - eyeC[0], center[1] - eyeC[1]) / Math.max(1, Math.hypot(art.w, art.h) * 0.5);
      var life = clamp((pull - dist * 0.4) / 0.38, 0, 1);
      if (life >= 1) continue;
      var tr = [Math.sin(bt * 70 + c * 2.3 + r) * tremorAmp * 1.6 * S, Math.cos(bt * 60 + r * 1.7) * tremorAmp * 0.8 * S];
      var k = easeIn(life);
      var pos = [center[0] + (eyeC[0] - center[0]) * k, center[1] + (eyeC[1] - center[1]) * k];
      var ox = eyeC[0] - center[0], oy = eyeC[1] - center[1], len = Math.hypot(ox, oy) || 1;
      var sg = ((c + r) % 2 === 0) ? 1 : -1, sw = Math.sin(life * Math.PI) * 20 * S * sg;
      var swirl = [oy / len * sw, -ox / len * sw];     // Vector2.orthogonal() do Godot = (y, -x)
      var size = [cw * (1 - 0.85 * life) + 0.6 * S, ch * (1 - 0.85 * life) + 0.6 * S];
      var col = ink;
      if (t0 < 0.12) col = lerpC(ink, CREAM, 1 - t0 / 0.12);
      if (life > 0) col = lerpC(lerpC(ink, RUBRO, clamp(life * 2, 0, 1)), CREAM, clamp((life - 0.55) * 2, 0, 1));
      var a = 1 - easeIn(clamp((life - 0.6) / 0.4, 0, 1));
      drawRegionFree(s, [pos[0] + swirl[0] + tr[0] - size[0] * 0.5, pos[1] + swirl[1] + tr[1] - size[1] * 0.5, size[0], size[1]], src, col, a);
    }
    var look = [Math.sin(bt * 5) * 2 * S, Math.cos(bt * 4) * 1 * S];
    drawEye(eyeC, eyeW * (1 + 0.25 * clamp(pull / 0.5, 0, 1)), openness, look, clamp(openT, 0, 1) * (1 - closeT), S);
  }

  /* ---------------- ascend_fx.gd ---------------- */
  function hash64(a, b, seed) {
    var M = function (x) { return BigInt.asIntN(64, x); };
    var h = M(BigInt(a) * 73856093n) ^ M(BigInt(b) * 19349663n) ^ M(BigInt(seed) * 83492791n);
    h = M((h ^ (h >> 13n)) * 1274126177n);
    var ab = h < 0n ? -h : h;
    return Number(ab % 10007n) / 10007;
  }
  function ascend(s, art, t0, ink, seed, S) {
    var bt = Math.floor(t0 * BOIL_FPS) / BOIL_FPS, strips = 30, w = art.w / strips;
    shadow(art, 1 - clamp((t0 - 0.5) / 0.6, 0, 1), S);
    var ring = clamp((t0 - 0.10) / 1.1, 0, 1);
    if (ring > 0 && ring < 1) {
      ctx.save(); ctx.translate(art.x + art.w / 2, art.y + art.h + 4 * S); ctx.scale(1, 0.16);
      ctx.lineWidth = 3 * S; ctx.strokeStyle = rgba(CREAM, 0.85 * (1 - ring)); ctx.beginPath(); ctx.arc(0, 0, art.w * (0.25 + 0.55 * easeOut(ring)), 0, Math.PI * 2); ctx.stroke();
      ctx.lineWidth = 2 * S; ctx.strokeStyle = rgba(OCRE, 0.6 * (1 - ring)); ctx.beginPath(); ctx.arc(0, 0, art.w * (0.2 + 0.45 * easeOut(ring)), 0, Math.PI * 2); ctx.stroke();
      ctx.restore();
    }
    var glow = easeOut(t0 / 0.40);
    if (t0 < 0.90) halo(s, art, CREAM, 0.45 * glow * (1 - clamp((t0 - 0.5) / 0.4, 0, 1)), 3 * S);
    for (var i = 0; i < strips; i++) {
      var delay = 0.35 + hash64(i, 1, seed) * 0.35;
      var src = [i / strips * s.w, 0, s.w / strips, s.h];
      var life = clamp((t0 - delay) / 1.0, 0, 1);
      if (life >= 1) continue;
      var col = lerpC(ink, CREAM, glow), a = 1;
      if (life > 0) { col = lerpC(CREAM, OCRE, clamp((life - 0.25) * 1.6, 0, 1)); a = 1 - easeIn(clamp((life - 0.35) / 0.65, 0, 1)); }
      var rise = easeIn(life) * (30 + 50 * hash64(i, 2, seed)) * S;
      var stretch = 1 + life * (0.25 + 0.55 * hash64(i, 3, seed));
      var h = art.h * stretch, sway = Math.sin(bt * 14 + i * 0.9) * 2 * life * S;
      drawRegionFree(s, [art.x + i * w + sway, art.y + art.h - h - rise, w + 0.6 * S, h], src, col, a);
    }
    var st = t0 - 0.35;
    if (st > 0) for (var k = 0; k < 16; k++) {
      var life2 = clamp((st - hash64(k, 4, seed) * 0.4) / 0.9, 0, 1);
      if (life2 <= 0 || life2 >= 1) continue;
      var x = art.x + art.w * (0.15 + 0.7 * hash64(k, 5, seed));
      var y = art.y + art.h - art.h * (0.1 + 0.8 * hash64(k, 6, seed)) - 70 * S * easeOut(life2);
      var sz = (3 + 2 * hash64(k, 7, seed)) * S;
      ctx.fillStyle = rgba(OCRE, 1 - life2); ctx.fillRect(x, y, sz, sz);
    }
  }

  function drawDeath(s, art, age, style, seed) {
    var S = 1.5 * art.ds;
    ctx.save();
    switch (style) {
      case 1: blink(s, art, age, BLACK); break;
      case 2: squash(s, art, age, BLACK); break;
      case 3: pixelate(s, art, age, BLACK, DUR[3], S); break;
      case 4: combo(s, art, age, BLACK, S); break;
      case 5: eyeCollapse(s, art, age, BLACK, seed, S); break;
      case 6: ascend(s, art, age, BLACK, seed, S); break;
    }
    ctx.restore();
  }

  /* chamado no lugar do desenho da silhueta do HTML canônico */
  window.__SIL_DRAW = function (foe, x, y, fill, warp) {
    var D = window.__death, i = foeIndex(foe), s = silFor(i), art = artRect(foe, x, y, s);
    var h = D.hit[i];
    if (D.dead.indexOf(i) >= 0) return;
    if (h != null && t >= h) {                     // a morte COMEÇA no quadro do dano; o alvo vivo nunca mais é redesenhado
      var age = t - h;
      if (age < DUR[D.style]) drawDeath(s, art, age, D.style, i + 1);
      return;
    }
    var col = parseCss(fill);
    if (warp > 0.3) {                              // warp febril do HTML canônico, agora sobre a silhueta real (só enquanto vivo)
      for (var sy = -foe.h * 0.62; sy < foe.h * 0.54; sy += 3.5) {
        var wx = Math.sin(sy * 0.18 + t * 20) * warp + Math.cos(sy * 0.09 - t * 12) * warp * 0.5;
        var y0 = Math.max(y + sy, art.y), y1 = Math.min(y + sy + 4, art.y + art.h);
        if (y1 <= y0) continue;
        var sy0 = (y0 - art.y) / art.h * s.h, sh = (y1 - y0) / art.h * s.h;
        ctx.save(); ctx.imageSmoothingEnabled = false; if (col[3] < 1) ctx.globalAlpha = col[3];
        ctx.drawImage(tinted(s, col), 0, sy0, s.w, sh, art.x + wx, y0, art.w, y1 - y0);
        ctx.restore();
      }
    } else drawFull(s, art, col, col[3] < 1 ? col[3] : null);
  };

  /* alvo morto: some por inteiro (nome, etiquetas de status e sombra); só o número de dano continua, como no jogo */
  var origDrawFoe = window.drawFoe, KEY = window.__SRCKEY;
  window.drawFoe = function (foe) {
    var a = Array.prototype.slice.call(arguments);
    if (window.__gone(foe)) {
      a[0] = Object.assign({}, foe, { name: '' });
      if (KEY === 'd124v3' || KEY === 'd124v4' || KEY === 'mazik5') { a[3] = null; a[5] = null; }
      else if (KEY === 'd118r5') { a[3] = null; }
      else if (KEY === 'd118r3') { a[2] = null; a[5] = null; }
      else if (KEY === 'd142') { a[1] = Object.assign({}, a[1], { statusTags: [], roleText: null }); }
    }
    return origDrawFoe.apply(this, a);
  };

  window.__ctl = {
    t: function () { return t; },
    canvas: function () { return document.getElementById('stage'); }
  };
})();
