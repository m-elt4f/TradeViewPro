import {DatabaseSync} from 'node:sqlite'
import {createServer} from 'node:http'
import {randomBytes} from 'node:crypto'
import {schema,handle,keyed} from './gate.mjs'
export function fixture(){
  const db = new DatabaseSync(':memory:')
  const sql = (q,...args)=>db.prepare(q).all(...args)
  schema(sql)
  const config={key:randomBytes(32).toString('hex'),invites:{}}
  const add=(code,until)=>config.invites[keyed(config.key,code)]={id:randomBytes(16).toString('hex'),until}
  return {sql,config,add}
}
if(process.argv.includes('--serve')){
  const {sql,config,add}=fixture()
  add('Simulator Access',Date.now()+3600000)
  add('Expired Fixture',Date.now()-1000)
  createServer(async (req,res)=>{
    try{
      let body=''
      for await (const chunk of req) body+=chunk
      const request=new Request('http://localhost'+req.url,{method:'POST',body,headers:{'content-length':String(Buffer.byteLength(body))}})
      const response=await handle(request,'loopback',config,sql)
      res.writeHead(response.status,{'Content-Type':'application/json'})
      res.end(await response.text())
    }catch{res.writeHead(503);res.end()}
  }).listen(18475,'127.0.0.1')
}
