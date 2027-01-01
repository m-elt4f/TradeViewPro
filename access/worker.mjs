import {DurableObject} from 'cloudflare:workers'
import {handle,schema} from './gate.mjs'
export class Gate extends DurableObject {
  constructor(ctx,env) {
    super(ctx,env)
    this.sql = (q,...args)=>ctx.storage.sql.exec(q,...args).toArray()
    schema(this.sql)
  }
  async fetch(req) {
    const config = this.env.INVITES ? JSON.parse(this.env.INVITES):null
    return handle(req,req.headers.get('CF-Connecting-IP'),config,this.sql)
  }
}
export default {
  async fetch(request,env) {
    if(new URL(request.url).protocol!=='https:') return new Response(null,{status:403})
    try { return await env.GATE.get(env.GATE.idFromName('production')).fetch(request) }
    catch { return new Response(null,{status:503}) }
  }
}
