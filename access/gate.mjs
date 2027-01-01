import { createHmac,randomBytes,createHash } from 'node:crypto'
const digest = token => createHash('sha256').update(token).digest('hex')
export const keyed = (key,value) => createHmac('sha256',key).update(value).digest('hex')
function reply(status,body={}) {
  return Response.json(body,{status,headers:{'Cache-Control':'no-store'}})
}
export function schema(sql) {
  sql('CREATE TABLE IF NOT EXISTS sessions (hash TEXT PRIMARY KEY, invite TEXT, expiry INTEGER)')
  sql('CREATE TABLE IF NOT EXISTS limits (id TEXT PRIMARY KEY, n INTEGER, expiry INTEGER)')
}
// SQL operations run synchronously inside the same object after reading the request.
export async function handle(request,ip,config,sql,now=Date.now()) {
  if (!config || !config.key || config.key.length < 40) return reply(503)
  const path = new URL(request.url).pathname
  if (request.method !== 'POST' || !['/activate','/validate','/logout'].includes(path)) return reply(404)
  if (!ip || !request.body || Number(request.headers.get('content-length'))>512) return reply(400)
  const reader=request.body.getReader()
  const bytes=new Uint8Array(512)
  let offset=0,body
  for (;;) {
    const {done,value}=await reader.read()
    if(done) break
    if(offset+value.byteLength>bytes.length){ await reader.cancel(); return reply(400) }
    bytes.set(value,offset); offset+=value.byteLength
  }
  try {body=JSON.parse(new TextDecoder().decode(bytes.subarray(0,offset)))} catch {return reply(400)}
  const activate = path === '/activate'
  const bucket = activate ? 'activate':'session'
  const expires = now + (activate ? 600000:60000)
  sql('DELETE FROM limits WHERE expiry <= ?',now)
  sql('DELETE FROM sessions WHERE expiry <= ?',now)
  for (const [id,cap] of [[bucket,activate?300:2000],[bucket+keyed(config.key,ip),activate?8:80]]) {
    sql('INSERT INTO limits VALUES (?,1,?) ON CONFLICT(id) DO UPDATE SET n=n+1',id,expires)
    if (sql('SELECT n FROM limits WHERE id=?',id)[0].n > cap) return reply(429)
  }
  if (activate) {
    if (typeof body?.code !== 'string' || !body.code || body.code.length>128) return reply(401)
    const match = config.invites[keyed(config.key,body.code)]
    if (!match || !(match.until > now)) return reply(401)
    const token = randomBytes(32).toString('hex')
    const expiry = Math.min(match.until,now+30*86400000)
    sql('INSERT INTO sessions VALUES (?,?,?)',digest(token),match.id,expiry)
    return reply(200,{token,expiry})
  }
  if (!/^[a-f0-9]{64}$/.test(body?.token ?? '')) return reply(401)
  const hash = digest(body.token)
  const session = sql('SELECT invite,expiry FROM sessions WHERE hash=?',hash)[0]
  const invite = Object.values(config.invites).find(x=>x.id===session?.invite && x.until>now)
  if (path === '/logout' || !invite || !session) {
    sql('DELETE FROM sessions WHERE hash=?',hash)
    return reply(path === '/logout' ? 200:401)
  }
  return reply(200,{expiry:Math.min(session.expiry,invite.until)})
}
