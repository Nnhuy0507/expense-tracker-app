const test = require('node:test');
const assert = require('node:assert/strict');
const {generateKeyPairSync,createHash,sign} = require('node:crypto');
const {runInNewContext} = require('node:vm');
const {readFileSync} = require('node:fs');
const sha = data => createHash('sha256').update(data).digest();
const {publicKey,privateKey}=generateKeyPairSync('ec',{namedCurve:'prime256v1'});
const location = new URL('https://app.test');
const id = Buffer.from('test-credential');
const context = {crypto:globalThis.crypto, TextEncoder,TextDecoder,atob,btoa,location,window:{},navigator:{credentials:{}}};
runInNewContext(readFileSync('web/device_unlock.js','utf8'),context);
const api=context.window.doctorUnlock;
const client=(type,opts)=>Buffer.from(JSON.stringify({type,origin:location.origin,challenge:Buffer.from(opts.challenge).toString('base64url')}));
const auth=Buffer.concat([sha(location.hostname),Buffer.from([5,0,0,0,1])]);
context.navigator.credentials.create=async({publicKey:opts})=>{
 assert.equal(opts.authenticatorSelection.userVerification,'required');
 assert.equal(opts.authenticatorSelection.authenticatorAttachment,'platform');
 return {rawId:id,response:{clientDataJSON:client('webauthn.create',opts),getAuthenticatorData:()=>auth,getPublicKey:()=>publicKey.export({type:'spki',format:'der'}),getPublicKeyAlgorithm:()=>-7}};
};
const assertion=async({publicKey:opts})=>{
 assert.equal(opts.userVerification,'required');
 const data=client('webauthn.get',opts);
 const signature=sign('sha256',Buffer.concat([auth,sha(data)]),privateKey);
 return {rawId:id,response:{clientDataJSON:data,authenticatorData:auth,signature}};
};
test('A verified device can unlock only its associated local profile',async()=>{
 const saved=await api.register('user','example');
 context.navigator.credentials.get=assertion;
 assert.equal(await api.verify('user',saved),true);
 assert.equal(await api.verify('other',saved),false);
});
test('Cancellation leaves the local session locked',async()=>{
 const saved=await api.register('user','example');
 context.navigator.credentials.get=async()=>{throw new Error('cancelled')};
 await assert.rejects(api.verify('user',saved),/cancelled/);
});
