import fs from "node:fs"
import assert from "node:assert/strict"
import {LuauState} from "luau-web"
import {decode} from "../Tools/vrtx.mjs"
const rows=decode(fs.readFileSync("dist/Orbit.vrtx"))
assert.match(rows[4].props.Source[1], /^local OWNER = 0 /)
const library=fs.readdirSync("ReplicatedStorage/OrbitUI").filter(n=>n.endsWith(".luau")).sort()
assert.equal(rows.length,8+library.length)
assert.equal(rows[7].props.Name[1],"OrbitUI")
assert.equal(rows[7].parent,0)
assert.equal(rows[7].type,"Folder")
for (const [i,file] of library.entries()){
    const row=rows[i+8]
    assert.equal(row.type,"ModuleScript")
    assert.equal(row.parent,7)
    assert.equal(row.props.Name[1],file.slice(0,-5))
    assert.equal(row.props.Source[1],fs.readFileSync("ReplicatedStorage/OrbitUI/"+file,"utf8"))
}
assert(rows[4].props.Source[1].includes("Copyright (c) 2026 OrangeCash090"))
const demoRows=decode(fs.readFileSync("dist/Orbit-Demo.vrtx"))
assert.deepEqual(demoRows.slice(rows.length).map(r=>[r.type,r.parent]),[
    ["Workspace",-1],["Part",rows.length],["SpawnLocation",rows.length]
])
const demo=structuredClone(demoRows.slice(0,rows.length))
const client=demo.find(row=>row.type==="LocalScript")
assert.deepEqual(client.attrs.OrbitPreview,[1,true])
delete client.attrs.OrbitPreview
assert.deepEqual(demo,rows)
assert.deepEqual(rows.slice(0,7).filter(r=>r.parent>=0).map(r=>[rows[r.parent].type,r.type,r.props.Name[1]]),[
    ["ReplicatedStorage","RemoteEvent","OrbitEvent"],["ServerScriptService","ModuleScript","OrbitCommands"],
    ["ServerScriptService","Script","Orbit"],["StarterPlayerScripts","LocalScript","OrbitClient"]
])
const state=await LuauState.createAsync({print:console.log,warn:console.warn})
try{
    for(const fixture of [rows,demoRows]){
        const server=fixture[4].props.Source[1]
        const setOwner=id=>server.replace(/^local OWNER = 0 /,"local OWNER = "+id+" ")
        for(const id of ["0","-1","2.5","9007199254740992",'"42"']){
            await assert.rejects(async()=>state.loadstring(setOwner(id),"InvalidOwner",true)(),/Set OWNER/)
        }
        const demoMode=fixture.find(row=>row.type==="LocalScript").attrs.OrbitPreview?.[1]??false
        const modules={}
        for(const row of fixture.filter(r=>r.props.Source)){
            const name=row.props.Name[1]
            modules[name]=name==="Orbit"?setOwner("424242"):row.props.Source[1]
            state.loadstring(modules[name],name,true)
        }
        const harness=fs.readFileSync("Tests/suite.luau.test","utf8")
        const sources=Object.entries(modules).filter(([name])=>!["Orbit","OrbitClient"].includes(name)).map(([name,source])=>`loaders.${name}=function(script,require)\n${source}\nend`).join("\n")
        const code=harness.replace("-- runtime",()=>fs.readFileSync("Tests/ui.luau.test","utf8")).replace("-- modules",()=>sources).replace(/-- include (\w+)/g,(_,name)=>modules[name])
        await state.loadstring("local demo="+demoMode+"\n"+code,demoMode?"Demo":"Orbit",true)()
    }
}finally{state.destroy()}
