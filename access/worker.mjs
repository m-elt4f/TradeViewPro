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
    return handle(req,req.headers.get('X-Gate-Peer'),config,this.sql)
  }
}
export default {
  async fetch(request,env) {
    if(new URL(request.url).protocol!=='https:') return new Response(null,{status:403})
    try {
      const inner=new Request(request)
      inner.headers.set('X-Gate-Peer',request.headers.get('CF-Connecting-IP') || 'shared')
      return await env.GATE.get(env.GATE.idFromName('production')).fetch(inner)
    }
    catch { return new Response(null,{status:503}) }
  }
}
