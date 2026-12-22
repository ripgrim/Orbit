import { readdirSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { zstdCompressSync } from "node:zlib"
import assert from "node:assert/strict"
import { encodePayload,decode } from "./vrtx.mjs"

mkdirSync("dist",{recursive:true})
function compress(raw) {
    const cli = process.env.VRTX_CLI
    if (!cli) return Buffer.concat([Buffer.from("VRTX\x0a"),zstdCompressSync(raw)])
    const dir = mkdtempSync(join(tmpdir(),"orbit-"))
    try {
        const input = join(dir,"place.raw")
        const output = join(dir,"place.vrtx")
        writeFileSync(input,raw)
        execFileSync(cli,["compress",input,"10",output],{stdio:"inherit"})
        return readFileSync(output)
    } finally {
        rmSync(dir,{recursive:true,force:true})
    }
}
const rows=[]
function add(type,parent=-1,props={}){
    return rows.push({type,parent,props,attrs:{}})-1
}
function script(type,parent,name,path){
    const license = type==="Script" ? "--[[\n"+readFileSync("LICENSE","utf8")+"\n"+readFileSync("VRTX-Admin.LICENSE","utf8")+"\n]]\n" : ""
    add(type,parent,{Name:[4,name],Source:[4,license+readFileSync(path,"utf8")]})
}
add("RemoteEvent",add("ReplicatedStorage"),{Name:[4,"OrbitEvent"]})
const server=add("ServerScriptService")
script("ModuleScript",server,"OrbitCommands","ServerScriptService/OrbitCommands.luau")
script("Script",server,"Orbit","ServerScriptService/Orbit.server.luau")
script("LocalScript",add("StarterPlayerScripts"),"OrbitClient","StarterPlayerScripts/OrbitClient.client.luau")
const ui = add("Folder",0,{Name:[4,"OrbitUI"]})
for (const scriptFile of readdirSync("ReplicatedStorage/OrbitUI").sort()) {
    if (scriptFile.endsWith(".luau")) script("ModuleScript",ui,scriptFile.slice(0,-5),"ReplicatedStorage/OrbitUI/"+scriptFile)
}

const id=process.argv[2]
if(id!==undefined && (!/^[1-9]\d{0,15}$/.test(id)||!Number.isSafeInteger(+id))) throw Error("Invalid owner ID")
function pack(name) {
    const body=encodePayload(rows)
    const bytes=compress(body)
    assert.deepEqual(decode(bytes),rows)
    writeFileSync("dist/"+name+".vrtx",bytes)
    console.log(name+".vrtx",bytes.length,"bytes")

    const marker=Buffer.from("0000000000000000")
    const offset=body.indexOf(marker)
    assert(offset>0 && offset===body.lastIndexOf(marker))
    // Uncompressed Zstandard blocks keep the installer offline and the owner patch fixed-width.
    // End a block early if its boundary would bisect the owner field.
    const header=Buffer.from([86,82,84,88,10,0x28,0xb5,0x2f,0xfd,0xa0,0,0,0,0])
    header.writeUInt32LE(body.length,10)
    const blocks=[header]
    for(let start=0;start<body.length;){
        let end=Math.min(body.length,start+131072)
        if(start<offset && end>offset && end<offset+marker.length) end=offset
        const block=Buffer.alloc(3)
        block.writeUIntLE((end-start)*8+Number(end===body.length),0,3)
        blocks.push(block,body.subarray(start,end))
        start=end
    }
    const raw=Buffer.concat(blocks)
    assert.deepEqual(decode(raw),rows)
    const patchAt=raw.indexOf(marker)
    assert(patchAt>0 && patchAt===raw.lastIndexOf(marker))
    if(id){
        const local=Buffer.from(raw)
        local.write(id.padStart(16," "),patchAt)
        writeFileSync("dist/"+name+" - "+id+".vrtx",local)
    }
    return {data:raw.toString("base64"),offset:patchAt}
}

const game=pack("Orbit")
rows.find(row=>row.type==="LocalScript").attrs.OrbitPreview=[1,true]
const world=add("Workspace")
for(const [type,size,height] of [["Part",100,-0.5],["SpawnLocation",8,0]]){
    add(type,world,{
        Name:[4,type==="Part"?"Floor":"Spawn"], Anchored:[1,true],
        Size:[6,[size,type==="Part"?1:0.25,size]], CFrame:[9,[0,height,0]],
        Color:[10,[0.21,0.29,0.36].map(Math.fround)]
    })
}
const demo=pack("Orbit-Demo")
const html=readFileSync("Tools/installer.html","utf8").replace("%%PACKAGES%%",JSON.stringify({game,demo}))
writeFileSync("dist/Orbit-Installer.html",html)
console.log("Orbit-Installer.html",Buffer.byteLength(html),"bytes")
