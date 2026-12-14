// Local screen lock only. Firebase still authenticates the account.
(() => {
  'use strict';
  const utf8 = new TextEncoder();
  const encode = bytes => btoa(String.fromCharCode(...new Uint8Array(bytes)))
    .replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
  const decode = text => Uint8Array.from(atob(text.replaceAll('-', '+').replaceAll('_', '/')), c => c.charCodeAt(0));
  const random = () => crypto.getRandomValues(new Uint8Array(32));
  const rpId = location.hostname;

  function checkClient(response, type, challenge, auth) {
    const client = JSON.parse(new TextDecoder().decode(response.clientDataJSON));
    if (client.type !== type || client.challenge !== encode(challenge) ||
        client.origin !== location.origin || client.crossOrigin ||
        auth.length < 37 || (auth[32] & 5) !== 5) throw Error('Verification required');
  }
  async function checkDomain(auth) {
    const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', utf8.encode(rpId)));
    if (!hash.every((byte, i) => byte === auth[i])) throw Error('Domain mismatch');
  }
  // ES256 assertions contain ASN.1 integers. WebCrypto expects two 32-byte scalars.
  function rawSignature(signature) {
    const bytes = new Uint8Array(signature);
    if (bytes[0] !== 48 || bytes[1] !== bytes.length - 2) throw Error('Bad signature');
    const result = new Uint8Array(64);
    let pos = 2;
    for (const offset of [0, 32]) {
      if (bytes[pos++] !== 2) throw Error('Invalid integer');
      const size = bytes[pos++];
      if (!size || size > 33 || pos + size > bytes.length || bytes[pos] > 127 ||
          (size > 1 && bytes[pos] === 0 && bytes[pos + 1] < 128)) throw Error('Invalid size');
      const end = pos + size;
      const scalar = bytes.slice(pos + (size === 33 ? 1 : 0), end);
      result.set(scalar, offset + 32 - scalar.length);
      pos = end;
    }
    if (pos !== bytes.length) throw Error('Unexpected data');
    return result;
  }
  window.doctorUnlock = {
    async supported() {
      return !!(window.isSecureContext && window.PublicKeyCredential &&
        window.AuthenticatorAttestationResponse?.prototype.getPublicKey &&
        navigator.credentials && await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable());
    },
    async register(uid, name) {
      const challenge = random();
      const handle = random();
      const key = await navigator.credentials.create({publicKey:{
        rp:{id:rpId, name:'DoctorĐồng'},
        user:{id:handle, name, displayName:name},
        challenge, pubKeyCredParams:[{type:'public-key', alg:-7}],
        authenticatorSelection:{authenticatorAttachment:'platform', userVerification:'required',residentKey:'discouraged'},
        timeout:60000, attestation:'none'
      }});
      const res = key.response;
      const auth = new Uint8Array(res.getAuthenticatorData());
      checkClient(res, 'webauthn.create', challenge, auth);
      await checkDomain(auth);
      const spki = res.getPublicKey();
      if (!spki || res.getPublicKeyAlgorithm() !== -7) throw Error('Unsupported key');
      await crypto.subtle.importKey('spki', spki, {name:'ECDSA',namedCurve:'P-256'}, false, ['verify']);
      return JSON.stringify({uid, id:encode(key.rawId), handle:encode(handle), spki:encode(spki)});
    },
    async verify(uid, record) {
      const saved = JSON.parse(record);
      if (uid !== saved.uid) return false;
      const challenge = random();
      const key = await navigator.credentials.get({publicKey:{
        challenge, rpId, userVerification:'required',timeout:60000,
        allowCredentials:[{type:'public-key',id:decode(saved.id),transports:['internal']}]
      }});
      const res = key.response;
      if (encode(key.rawId) !== saved.id || (res.userHandle && encode(res.userHandle) !== saved.handle)) return false;
      const auth = new Uint8Array(res.authenticatorData);
      checkClient(res, 'webauthn.get', challenge, auth);
      await checkDomain(auth);
      const verifyKey = await crypto.subtle.importKey('spki', decode(saved.spki),
        {name:'ECDSA',namedCurve:'P-256'}, false, ['verify']);
      const hash = await crypto.subtle.digest('SHA-256', res.clientDataJSON);
      const payload = new Uint8Array(auth.length + hash.byteLength);
      payload.set(auth);
      payload.set(new Uint8Array(hash),auth.length);
      return crypto.subtle.verify({name:'ECDSA',hash:'SHA-256'},verifyKey,rawSignature(res.signature),payload);
    }
  };
})();
