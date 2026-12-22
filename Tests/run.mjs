import fs from "node:fs"
import vm from "node:vm"
import assert from "node:assert/strict"
import {LuauState} from "luau-web"
import {decode} from "../Tools/vrtx.mjs"
const html=fs.readFileSync("dist/Orbit-Installer.html","utf8")
let file
const elements={}
function element(){
    return {value:"",addEventListener(k,fn){this[k]=fn},append(){},click(){file=this}}
}
const context=vm.createContext({
    document:{getElementById:id=>elements[id]??=element(),createElement:element},
    URL:{createObjectURL:b=>b},Blob,atob,TextEncoder,setTimeout:()=>{}
})
vm.runInContext(html.split("<script>")[1].split("</script>")[0],context)
const rows=decode(fs.readFileSync("dist/Orbit.vrtx"))
assert.match(rows[4].props.Source[1], /local OWNER = 0{16}\n/)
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
for(const raw of ["0","-1","2.5","abc","1e6","1;print(1)","9007199254740992","https://evilplayvortex.io/users/55/profile","https://playvortex.io/users/55/profile/4"]){
    elements.owner.value=raw
    elements.owner.input()
    elements.form.submit({preventDefault(){}})
    elements.demo.click()
    assert.equal(elements.demo.disabled,true,raw)
    assert.equal(elements.download.disabled,true,raw)
    assert.equal(file,undefined)
}
const fixtures=[]
for(const [name,template] of [["Orbit",rows],["Orbit-Demo",demoRows]]){
    for(const [raw,id] of [[" https://www.playvortex.io/users/424242/profile?share=1 ","424242"],["42","42"],["playvortex.io/users/721/profile/","721"],["9007199254740991","9007199254740991"]]){
        elements.owner.value=raw
        elements.owner.input()
        assert.equal(elements.download.disabled,false)
        assert.equal(elements.demo.disabled,false)
        file=undefined
        if(template===rows) elements.form.submit({preventDefault(){}})
        else elements.demo.click()
        assert.equal(file.download,name+" - "+id+".vrtx")
        const generated=Buffer.from(await file.href.arrayBuffer())
        assert(generated.length>131072)
        const changed=decode(generated)
        const expected=structuredClone(template)
        expected[4].props.Source[1]=expected[4].props.Source[1].replace("0000000000000000",id.padStart(16," "))
        assert.deepEqual(changed,expected)
        if(id==="424242") fixtures.push(changed)
    }
}
console.log("Installer validation, package round-trip and owner personalization passed")
const state=await LuauState.createAsync({print:console.log,warn:console.warn})
try{
    for(const template of [rows,demoRows]){
        await assert.rejects(async()=>state.loadstring(template[4].props.Source[1],"Unconfigured",true)(),/set OWNER/)
    }
    for(const fixture of fixtures){
        const demoMode=fixture.find(row=>row.type==="LocalScript").attrs.OrbitPreview?.[1]??false
        const modules={}
        for(const row of fixture.filter(r=>r.props.Source)){
            const name=row.props.Name[1]
            modules[name]=row.props.Source[1]
            state.loadstring(modules[name],name,true)
        }
        const harness=fs.readFileSync("Tests/suite.luau.test","utf8")
        const sources=Object.entries(modules).filter(([name])=>!["Orbit","OrbitClient"].includes(name)).map(([name,source])=>`loaders.${name}=function(script,require)\n${source}\nend`).join("\n")
        const code=harness.replace("-- runtime",()=>fs.readFileSync("Tests/ui.luau.test","utf8")).replace("-- modules",()=>sources).replace(/-- include (\w+)/g,(_,name)=>modules[name])
        await state.loadstring("local demo="+demoMode+"\n"+code,demoMode?"Demo":"Orbit",true)()
    }
}finally{state.destroy()}
