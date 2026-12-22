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
    const license = type==="Script" ? "\n--[[\n"+readFileSync("LICENSE","utf8")+"\n"+readFileSync("VRTX-Admin.LICENSE","utf8")+"\n]]\n" : ""
    add(type,parent,{Name:[4,name],Source:[4,readFileSync(path,"utf8")+license]})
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

function pack(name) {
    const body=encodePayload(rows)
    const bytes=compress(body)
    assert.deepEqual(decode(bytes),rows)
    writeFileSync("dist/"+name+".vrtx",bytes)
    console.log(name+".vrtx",bytes.length,"bytes")
}

pack("Orbit")
rows.find(row=>row.type==="LocalScript").attrs.OrbitPreview=[1,true]
const world=add("Workspace")
for(const [type,size,height] of [["Part",100,-0.5],["SpawnLocation",8,0]]){
    add(type,world,{
        Name:[4,type==="Part"?"Floor":"Spawn"], Anchored:[1,true],
        Size:[6,[size,type==="Part"?1:0.25,size]], CFrame:[9,[0,height,0]],
        Color:[10,[0.21,0.29,0.36].map(Math.fround)]
    })
}
pack("Orbit-Demo")
