/**
 * Returns a Gravatar URL for the given email.
 * Falls back to a generated avatar (identicon) if no Gravatar exists.
 */

// Tiny MD5 implementation (RFC 1321) — no external dependency needed
function md5(str) {
  function safeAdd(x, y) {
    const lsw = (x & 0xffff) + (y & 0xffff);
    const msw = (x >> 16) + (y >> 16) + (lsw >> 16);
    return (msw << 16) | (lsw & 0xffff);
  }
  function bitRotateLeft(num, cnt) { return (num << cnt) | (num >>> (32 - cnt)); }
  function md5cmn(q, a, b, x, s, t) { return safeAdd(bitRotateLeft(safeAdd(safeAdd(a, q), safeAdd(x, t)), s), b); }
  function md5ff(a, b, c, d, x, s, t) { return md5cmn((b & c) | (~b & d), a, b, x, s, t); }
  function md5gg(a, b, c, d, x, s, t) { return md5cmn((b & d) | (c & ~d), a, b, x, s, t); }
  function md5hh(a, b, c, d, x, s, t) { return md5cmn(b ^ c ^ d, a, b, x, s, t); }
  function md5ii(a, b, c, d, x, s, t) { return md5cmn(c ^ (b | ~d), a, b, x, s, t); }

  const utf8 = unescape(encodeURIComponent(str));
  const bytes = [];
  for (let i = 0; i < utf8.length; i++) bytes.push(utf8.charCodeAt(i));

  bytes.push(0x80);
  while (bytes.length % 64 !== 56) bytes.push(0);
  const bitLen = utf8.length * 8;
  bytes.push(bitLen & 0xff, (bitLen >> 8) & 0xff, (bitLen >> 16) & 0xff, (bitLen >> 24) & 0xff, 0, 0, 0, 0);

  const M = [];
  for (let i = 0; i < bytes.length; i += 4) {
    M.push(bytes[i] | (bytes[i+1] << 8) | (bytes[i+2] << 16) | (bytes[i+3] << 24));
  }

  let a = 0x67452301, b = 0xefcdab89, c = 0x98badcfe, d = 0x10325476;

  for (let i = 0; i < M.length; i += 16) {
    const [A, B, C, D] = [a, b, c, d];
    a = md5ff(a,b,c,d,M[i+0],7,-680876936);  b = md5ff(d,a,b,c,M[i+1],12,-389564586);
    c = md5ff(c,d,a,b,M[i+2],17,606105819);  d = md5ff(b,c,d,a,M[i+3],22,-1044525330);
    a = md5ff(a,b,c,d,M[i+4],7,-176418897);  b = md5ff(d,a,b,c,M[i+5],12,1200080426);
    c = md5ff(c,d,a,b,M[i+6],17,-1473231341);d = md5ff(b,c,d,a,M[i+7],22,-45705983);
    a = md5ff(a,b,c,d,M[i+8],7,1770035416); b = md5ff(d,a,b,c,M[i+9],12,-1958414417);
    c = md5ff(c,d,a,b,M[i+10],17,-42063);   d = md5ff(b,c,d,a,M[i+11],22,-1990404162);
    a = md5ff(a,b,c,d,M[i+12],7,1804603682);b = md5ff(d,a,b,c,M[i+13],12,-40341101);
    c = md5ff(c,d,a,b,M[i+14],17,-1502002290);d = md5ff(b,c,d,a,M[i+15],22,1236535329);

    a = md5gg(a,b,c,d,M[i+1],5,-165796510); b = md5gg(d,a,b,c,M[i+6],9,-1069501632);
    c = md5gg(c,d,a,b,M[i+11],14,643717713);d = md5gg(b,c,d,a,M[i+0],20,-373897302);
    a = md5gg(a,b,c,d,M[i+5],5,-701558691); b = md5gg(d,a,b,c,M[i+10],9,38016083);
    c = md5gg(c,d,a,b,M[i+15],14,-660478335);d = md5gg(b,c,d,a,M[i+4],20,-405537848);
    a = md5gg(a,b,c,d,M[i+9],5,568446438);  b = md5gg(d,a,b,c,M[i+14],9,-1019803690);
    c = md5gg(c,d,a,b,M[i+3],14,-187363961);d = md5gg(b,c,d,a,M[i+8],20,1163531501);
    a = md5gg(a,b,c,d,M[i+13],5,-1444681467);b = md5gg(d,a,b,c,M[i+2],9,-51403784);
    c = md5gg(c,d,a,b,M[i+7],14,1735328473);d = md5gg(b,c,d,a,M[i+12],20,-1926607734);

    a = md5hh(a,b,c,d,M[i+5],4,-378558);    b = md5hh(d,a,b,c,M[i+8],11,-2022574463);
    c = md5hh(c,d,a,b,M[i+11],16,1839030562);d = md5hh(b,c,d,a,M[i+14],23,-35309556);
    a = md5hh(a,b,c,d,M[i+1],4,-1530992060);b = md5hh(d,a,b,c,M[i+4],11,1272893353);
    c = md5hh(c,d,a,b,M[i+7],16,-155497632);d = md5hh(b,c,d,a,M[i+10],23,-1094730640);
    a = md5hh(a,b,c,d,M[i+13],4,681279174); b = md5hh(d,a,b,c,M[i+0],11,-358537222);
    c = md5hh(c,d,a,b,M[i+3],16,-722521979);d = md5hh(b,c,d,a,M[i+6],23,76029189);
    a = md5hh(a,b,c,d,M[i+9],4,-640364487); b = md5hh(d,a,b,c,M[i+12],11,-421815835);
    c = md5hh(c,d,a,b,M[i+15],16,530742520);d = md5hh(b,c,d,a,M[i+2],23,-995338651);

    a = md5ii(a,b,c,d,M[i+0],6,-198630844); b = md5ii(d,a,b,c,M[i+7],10,1126891415);
    c = md5ii(c,d,a,b,M[i+14],15,-1416354905);d = md5ii(b,c,d,a,M[i+5],21,-57434055);
    a = md5ii(a,b,c,d,M[i+12],6,1700485571);b = md5ii(d,a,b,c,M[i+3],10,-1894986606);
    c = md5ii(c,d,a,b,M[i+10],15,-1051523);  d = md5ii(b,c,d,a,M[i+1],21,-2054922799);
    a = md5ii(a,b,c,d,M[i+8],6,1873313359); b = md5ii(d,a,b,c,M[i+15],10,-30611744);
    c = md5ii(c,d,a,b,M[i+6],15,-1560198380);d = md5ii(b,c,d,a,M[i+13],21,1309151649);
    a = md5ii(a,b,c,d,M[i+4],6,-145523070); b = md5ii(d,a,b,c,M[i+11],10,-1120210379);
    c = md5ii(c,d,a,b,M[i+2],15,718787259); d = md5ii(b,c,d,a,M[i+9],21,-343485551);

    a = safeAdd(a, A); b = safeAdd(b, B); c = safeAdd(c, C); d = safeAdd(d, D);
  }

  return [a, b, c, d].map((n) =>
    ('0000000' + ((n < 0 ? n + 0x100000000 : n).toString(16))).slice(-8)
      .match(/../g).reverse().join('')
  ).join('');
}

/**
 * Returns a Gravatar URL for the given email.
 * Uses ?d=identicon so a unique pattern is shown if no Gravatar is set.
 */
export const gravatarUrl = (email, size = 200) => {
  if (!email) return null;
  const hash = md5(email.trim().toLowerCase());
  return `https://www.gravatar.com/avatar/${hash}?s=${size}&d=identicon`;
};
