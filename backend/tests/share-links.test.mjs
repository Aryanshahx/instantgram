import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import handler, { page, postPage } from '../api/u.js';
const play='https://play.google.com/store/apps/details?id=com.hypertechlabs.instantgram';
for (const html of [page('riya'),postPage('abc123')]) {
 assert(html.includes(play)); assert(html.includes('intent://')); assert(html.includes('window.location.replace'));
}
for (const [url,status] of [['/api/u?post=abc123',200],['/api/u?post=abc123&comment=abc_2',200],['/api/u?post=abc123&comment=%3Cscript%3E',404],['/api/u?post=abc123&comment=a&comment=b',404],['/api/u?post=%3Cscript%3E',404],['/api/u?post=a%2Fb',404],['/api/u?name=riya',200]]) {
 const res={setHeader(){},end(x){this.body=x}}; await handler({method:'GET',url},res); assert.equal(res.statusCode,status);
}
const a=JSON.parse(await readFile(new URL('../public/.well-known/assetlinks.json',import.meta.url),'utf8'));
assert.equal(a[0].target.package_name,'com.hypertechlabs.instantgram');
assert.match(a[0].target.sha256_cert_fingerprints[0],/^(?:[A-F0-9]{2}:){31}[A-F0-9]{2}$/);
console.log('PASS: landing pages, malformed IDs, and Android association');

assert(postPage('abc123','reply_1').includes('?comment=reply_1'));
