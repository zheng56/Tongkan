const fs=require("node:fs"),vm=require("node:vm"),child=require("node:child_process"),assert=require("node:assert/strict");
const home=process.argv[2];
const env={...process.env,TEST_HOME:home};
const host=child.spawn(home+"/host",["chrome-extension://dgdllhecbfaohhficbkmpehnfjlmkjcp/"],{env});
const channel=()=>({addListener(f){this.f=f;}});
const page={name:"tongkan-player",sender:{tab:{id:4},frameId:0},onMessage:channel(),onDisconnect:channel(),disconnect(){}};
const native={onMessage:channel(),onDisconnect:channel(),disconnect(){host.stdin.end()},postMessage(m){
const body=Buffer.from(JSON.stringify(m)),head=Buffer.alloc(4);head.writeUInt32LE(body.length);host.stdin.write(Buffer.concat([head,body]));}};
const runtime={onConnect:channel(),connectNative:()=>native,connect:()=>{runtime.onConnect.f(page);return {onDisconnect:channel(),postMessage:m=>page.onMessage.f(m),disconnect(){}};}};
const action={onClicked:channel(),setBadgeText:async()=>{}};
const chrome={runtime,action};
vm.runInNewContext(fs.readFileSync("chrome_bridge/worker.js","utf8"),{chrome,console});
const video={currentTime:82.7,duration:190,readyState:4,getBoundingClientRect:()=>({bottom:360,right:640,top:0,left:0})};
let tick;
const document={title:"视频测试",querySelectorAll:()=>[video],querySelector:()=>null};
let reads=0;
host.stdout.on("data",r=>{
 assert.equal(JSON.parse(r.subarray(4).toString()).hasTime,true);
 const out=child.execFileSync(home+"/connected",[home],{env,encoding:"utf8"}).trim();
 assert.equal(out,"https://www.bilibili.com/video/BVdemo/?p=4&t="+(reads?11:82));
 console.log(out);
 if(reads++){host.stdin.end();return;}
 video.currentTime=11.9;tick();
});
vm.runInNewContext(fs.readFileSync("chrome_bridge/player.js","utf8"),{chrome,location:{href:"https://www.bilibili.com/video/BVdemo/?p=4&t=17"},document,URL,window:{addEventListener(){}},innerWidth:640,innerHeight:360,setInterval(f){tick=f;}});
host.on("exit",n=>{assert.equal(n,0);assert.equal(reads,2);console.log("roundtrip OK");});
