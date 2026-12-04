/* Injetado no INÍCIO de cada HTML canônico: relógio manual (passo a passo) e Math.random com semente.
   Os efeitos canônicos NÃO são alterados: só quem chama requestAnimationFrame passa a ser o protótipo. */
(function () {
  var queue = null;
  var clock = performance.now() + 5000;
  window.requestAnimationFrame = function (cb) { queue = cb; return 1; };
  window.__step = function (ms) {
    clock += ms;
    var cb = queue; queue = null;
    if (cb) cb(clock);
  };
  var s = 1;
  Math.random = function () {
    s |= 0; s = s + 0x6D2B79F5 | 0;
    var t = Math.imul(s ^ s >>> 15, 1 | s);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
  window.__seed = function (v) { s = v | 0; };
})();
