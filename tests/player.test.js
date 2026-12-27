const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require("node:fs");
const vm = require("node:vm");
const script = fs.readFileSync("chrome_bridge/player.js","utf8");

function observeLink(href) {
  const received = [];
  const location = {href};
  const video = {currentTime:45.6,duration:567,readyState:4,getBoundingClientRect:()=>({left:0,top:0,bottom:500,right:750})};
  let sample, stopped = false;
  const channel = {postMessage:m=>received.push(m),onDisconnect:{addListener(){}},disconnect(){stopped=true;}};
  const document = {title:"测试",hidden:false,querySelectorAll:()=>[video],querySelector:()=>null};
  vm.runInNewContext(script,{
    document,URL,location,innerWidth:900,innerHeight:700,
    chrome:{runtime:{connect:()=>channel}},window:{addEventListener(){},removeEventListener(){}},
    setInterval(cb){sample=cb;},clearInterval(){}
  });
  return {received,video,document,location,sample,stopped:()=>stopped};
}
test("B站分P、播放进度、拖动与切换视频",()=>{
  const page=observeLink("https://www.bilibili.com/video/BVabc/?p=3&t=8&spm_id_from=999");
  assert.equal(page.received[0].source.link,"https://www.bilibili.com/video/BVabc/?p=3");
  assert.equal(page.received[0].time,45.6);
  page.video.paused=true;page.sample();assert.equal(page.received.at(-1).time,45.6);
  page.video.seeking=true;page.sample();assert.equal(page.received.at(-1).time,null);
  page.video.seeking=false;page.video.currentTime=123;page.sample();assert.equal(page.received.at(-1).time,123);
  page.location.href="https://www.bilibili.com/video/BVabc/?p=4";page.sample();
  assert.equal(page.stopped(),true);
});
test("YouTube、隐藏标签与广告",()=>{
  const page=observeLink("https://www.youtube.com/watch?v=abc&t=50s&si=999#junk");
  assert.equal(page.received[0].source.link,"https://www.youtube.com/watch?v=abc");
  page.document.hidden=true;page.sample();assert.equal(page.received.length,1);
  page.document.hidden=false;page.document.querySelector=s=>s===".ad-showing"?{}:null;
  page.sample();assert.equal(page.received.at(-1).time,null);
});
