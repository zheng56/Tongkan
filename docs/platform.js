import {decode,readResponse} from "./core.js";
const bridge = globalThis.location?.origin === "https://tongkan.local" && globalThis.chrome?.webview;
export const desktop = Boolean(bridge);
const WAIT_MS = 90000;
const pending = new Map();
function native(action, args={}) {
  const id = crypto.randomUUID();
  return new Promise((resolve,reject)=>{
    const timer = setTimeout(()=>{pending.delete(id);reject(Error("请求超时，请重试。"));},WAIT_MS);
    pending.set(id,msg=>{
      clearTimeout(timer);
      if (msg.error) reject(Error(msg.error));
      else resolve(msg);
    });
    bridge.postMessage({action,id,...args});
  });
}
if (bridge) bridge.addEventListener("message",event=>{
  const msg = event.data;
  pending.get(msg.id)?.(msg.result);
  pending.delete(msg.id);
});
export async function ask(config,messages,signal) {
  const body=JSON.stringify({model:config.model,stream:false,messages});
  const result=await request(config,body,signal);
  return decode(result.status,result.body);
}
export async function listModels(config,signal) {
  const url=config.url.replace(/\/chat\/completions$/,"/models");
  const result=await request({...config,url},undefined,signal);
  return readResponse(result.status,result.body);
}
async function request(config,body,signal) {
  if (desktop) {
    const cancel = ()=>bridge.postMessage({action:"cancel"});
    signal.addEventListener("abort",cancel,{once:true});
    try {
      return await native(body?"chat":"models",{url:config.url,key:config.key,body});
    } finally {signal.removeEventListener("abort",cancel);}
  }
  let reply;
  try {
    reply = await fetch(config.url,{method:body?"POST":"GET",redirect:"error",credentials:"omit",cache:"no-store",
      signal:AbortSignal.any([signal,AbortSignal.timeout(WAIT_MS)]),
      headers:{"Authorization":"Bearer "+config.key,"Content-Type":"application/json"},body});
  } catch (error) {
    if (error.name==="TimeoutError") throw Error("等待超过 90 秒，请重试。");
    throw Error("网页无法直连，请检查网络和服务商的跨域设置，或使用 Windows 版。");
  }
  return {status:reply.status,body:await reply.text()};
}
export function speak(text) {
  if (desktop) return bridge.postMessage({action:"speak",text});
  speechSynthesis.cancel();
  if (text) {
    const speech = new SpeechSynthesisUtterance(text);
    speech.lang = "zh-CN";
    speechSynthesis.speak(speech);
  }
}
export function dictate(done) {
  speak("");
  if (desktop) {
    (async ()=>{
      try { done((await native("dictate")).text); }
      catch(error) { done("",error.message); }
    })();
    return ()=>bridge.postMessage({action:"stopVoice"});
  }
  const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
  if (!Recognition) throw Error("此浏览器不支持听写，请使用系统语音输入或打字。");
  const rec = new Recognition();
  rec.lang = "zh-CN";
  let text = "",problem = "";
  rec.onresult = e=>{text = e.results[0][0].transcript;};
  rec.onerror = ()=>{problem = "听写失败，请检查麦克风权限或使用系统听写。";};
  rec.onend = ()=>done(text,problem);
  rec.start();
  return ()=>rec.stop();
}
