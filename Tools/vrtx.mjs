import { zstdDecompressSync } from "node:zlib"
import assert from "node:assert/strict"
const magic=Buffer.from("VRTX\n")
export function decode(blob) {
  assert(blob.subarray(0,5).equals(magic))
  const buf=zstdDecompressSync(blob.subarray(5))
  let pos=0
  function take(n){const r=buf.subarray(pos,pos+n);pos+=n;assert.equal(r.length,n);return r}
  function num(){let n=0; for(let k=1;k<2**54;k*=128){const x=take(1)[0]; n+=(x%128)*k;if(x<128)return n}throw Error("Invalid integer")}
  function signed(){const n=num();return n%2?-(n+1)/2:n/2}
  const str=()=>take(num()).toString()
  const list=fn=>Array.from({length:num()},fn)
  const words=list(str)
  function ref(){const name=words[num()];assert(name!==undefined);return name}
  const f=()=>take(4).readFloatLE()
  function value(t) {
    switch(t) {
      case 0: case 1: return !!t
      case 2:return signed()
      case 3:return take(8).readDoubleLE()
      case 4:return str()
      case 5:return ref()
      case 6:case 7:case 8:case 9:case 10:return Array.from({length:t===7?2:t===8?7:3},f)
      case 11:return [f(),signed()]
      case 12:return [f(),signed(),f(),signed()]
      case 14:return [ref(),ref()]
      default:throw Error("Unsupported value "+t+" at "+pos)
    }
  }
  function props(){return Object.fromEntries(list(()=>{const key=ref();const t=take(1)[0];return [key,[t,value(t)]]}))}
  const rows=list((_,i)=>{const type=ref(),delta=num();assert(delta<=i);return {type,parent:delta?i-delta:-1,props:props(),attrs:props()}})
  assert.equal(pos,buf.length)
  return rows
}
export function encodePayload(rows) {
  const blocks=[],index=new Map()
  function num(n){assert(Number.isSafeInteger(n)&&n>=0);const b=[];while(n>=128){b.push(128+n%128);n=Math.floor(n/128)}b.push(n);blocks.push(Buffer.from(b))}
  const signed=n=>num(n<0?-n*2-1:n*2)
  function str(s){const b=Buffer.from(s);num(b.length);blocks.push(b)}
  function ref(s){if(!index.has(s))index.set(s,index.size);num(index.get(s))}
  function f(n){assert(Number.isFinite(n));const b=Buffer.alloc(4);b.writeFloatLE(n);blocks.push(b)}
  function props(p){
    num(Object.keys(p).length)
    for(const [key,[tag,v]] of Object.entries(p)){
      ref(key);num(tag)
      switch(tag){
        case 0:case 1:break
        case 2:signed(v);break
        case 3:{const b=Buffer.alloc(8);b.writeDoubleLE(v);blocks.push(b);break}
        case 4:str(v);break
        case 5:ref(v);break
        case 6:case 7:case 8:case 9:case 10:v.forEach(f);break
        case 11:case 12:v.forEach((n,i)=>i%2?signed(n):f(n));break
        case 14:v.forEach(ref);break
        default:throw Error("Unsupported tag "+tag)
      }
    }
  }
  num(rows.length)
  rows.forEach(({type,parent,props:p,attrs},i)=>{
    assert(parent>=-1&&parent<i)
    ref(type);num(parent<0?0:i-parent);props(p);props(attrs||{})
  })
  const body=Buffer.concat(blocks)
  blocks.length=0
  num(index.size);for(const name of index.keys())str(name)
  return Buffer.concat([...blocks,body])
}
