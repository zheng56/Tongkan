import {configure} from "./settings.js";
import {capture,duration,compose,tasks,IMAGE_LIMIT} from "./core.js";
import {openLibrary,newNote,htmlNote} from "./storage.js";
import {ask,desktop,dictate,speak} from "./platform.js";
import {$,element,hint,modal,edit,renderCards} from "./ui.js";

const session={note:newNote(),db:null,api:null,stream:null,started:0,paused:false,selecting:false,
  voice:null,request:null,previous:null,voiceId:0,dirty:false};
const video=$("screen");
if (desktop) $("edition").textContent="Windows";
function elapsed() {
  return Math.floor(session.note.seconds+(session.stream?(performance.now()-session.started)/1000:0));
}
const now=()=>duration(elapsed());
function sync() {
  const live=Boolean(session.stream),busy=Boolean(session.request);
  $("clock").textContent=now();
  $("status").textContent=live?"正在同看":session.paused?"已暂停":"等待选窗";
  $("pill").classList.toggle("active",live);
  $("start").disabled=live||session.selecting;
  $("start").textContent=session.selecting?"选择中…":session.paused?"重新选窗":"▷　选择窗口";
  $("pause").disabled=$("mark").disabled=!live;
  $("stop").disabled=!live&&!session.paused;
  video.hidden=!live;
  $("welcome").hidden=live;
  $("voice").classList.toggle("active",Boolean(session.voice));
  $("voice").textContent=session.voice?"结束听写":"♩ 语音输入";
  $("send").textContent=busy?"取消":"发送 ↑";
  for (const id of ["fresh","library","settings","summary","skill","refine"]) $(id).disabled=busy||session.selecting;
  $("settings").classList.toggle("active",Boolean(session.api));
  $("source").textContent=session.note.source||"＋ 添加视频链接";
}
async function save() {
  session.dirty=true;
  if (!session.db) return;
  const note=session.note;
  note.updated=Date.now();
  try {
    await session.db.save({...note,seconds:elapsed()});
    if (note===session.note) {session.dirty=false;$("storage").textContent="已保存到本机 · "+new Date().toLocaleTimeString();}
  } catch { $("storage").textContent="自动保存失败，请导出笔记"; }
}
function stopVoice() {
  session.voiceId++;
  session.voice?.();
  session.voice=null;
  if (desktop || window.speechSynthesis) speak("");
}
function finish(paused) {
  if (paused && session.stream && video.readyState>=2) session.previous={image:capture(video),time:now()};
  if (!paused) session.previous=null;
  session.note.seconds=elapsed();
  const stream=session.stream;
  session.stream=null;
  stream?.getTracks().forEach(track=>track.stop());
  video.srcObject=null;
  stopVoice();
  session.paused=paused;
  sync();
  if (stream) save();
  hint(paused?"已停止采集。重新选窗后可以对比暂停前后的画面。":"已结束采集，重点和问答保留在本机。");
}
async function start() {
  session.selecting=true;
  sync();
  try {
    if (!navigator.mediaDevices?.getDisplayMedia) throw Error("请在 HTTPS 的 Chrome 或 Edge 中打开。");
    const stream=await navigator.mediaDevices.getDisplayMedia({video:true,audio:false,selfBrowserSurface:"exclude"});
    session.started=performance.now();
    session.stream=stream;
    session.paused=false;
    video.srcObject=stream;
    stream.getVideoTracks()[0].onended=()=>{if (session.stream===stream) finish(false);};
    await video.play();
    hint("预览中。点「截取重点」保存一张图，发送时可选择附图。");
  } catch(error) {
    if (session.stream) finish(false);
    hint(error.name==="NotAllowedError"?"没有开启共享，请选择窗口并允许共享。":"无法获取画面，请检查共享权限和浏览器版本。",true);
  } finally {session.selecting=false;sync();}
}
function add(text,image="") {
  session.note.cards.push({time:now(),text,image});
  renderCards(session.note.cards,save);
  save();
}
function chat() {
  const box=$("messages");
  box.replaceChildren();
  if (!session.note.messages.length) box.append(element("p","想搞懂哪一步？勾选下方「发送关键帧」，我就能结合画面解释。也可以直接粘贴字幕或笔记。"));
  for (const m of session.note.messages) box.append(element("p",m.text,m.role));
  if (session.request) box.append(element("p","正在整理…"));
  box.scrollTop=box.scrollHeight;
}
function setApi(api) {
  session.api=api;
  $("images").checked=false;
  $("images").disabled=api?.vision===false;
  $("imageLimit").textContent=api?.vision===false?"· 当前型号仅文字":"· 最多 "+IMAGE_LIMIT+" 张";
  sync();
  hint(api?"已连接 "+api.model+(api.vision===false?" · 该型号标记为仅文字。":" · 已通过文字测试。"):"当前会话的 API 已清除。");
}
function framesFor(task) {
  if (!$("images").checked) return [];
  const cards=session.note.cards.filter(c=>c.image);
  const last=session.stream?[{time:now(),image:capture(video)}]:[];
  if (!task && last.length) return [session.previous,...last].filter(Boolean);
  const count=IMAGE_LIMIT-last.length;
  const samples=cards.length<=count?cards:Array.from({length:count},(_,i)=>cards[Math.round(i*(cards.length-1)/(count-1))]);
  return samples.concat(last);
}
async function send(task) {
  if (session.request) return session.request.abort();
  const question=tasks[task]||$("question").value.trim();
  if (!question) return hint("请先写下问题。",true);
  if (!session.api) return configure(null,setApi);
  const controller=new AbortController();
  try {
    const frames=framesFor(task);
    if (task && !frames.length && !session.note.messages.length && !session.note.cards.some(c=>c.text.trim()))
      return hint("请先添加文字笔记、提问或勾选发送关键帧。",true);
    if ($("images").checked && !frames.length) return hint("没有可附加的截图，请选窗或关闭附图。",true);
    session.request=controller;
    sync();chat();
    const answer=await ask(session.api,compose(session.note,question,frames),controller.signal);
    if (controller.signal.aborted) return;
    session.note.messages.push({role:"user",text:question},{role:"assistant",text:answer});
    if (!task && $("question").value.trim()===question) $("question").value="";
    if (frames.length) session.previous=null;
    save();
    hint("完成 · "+session.api.model+" · 本次附图 "+frames.length+" 张");
    if ($("read").checked) speak(answer);
  } catch(error) {if (!controller.signal.aborted) hint(error.message,true);}
  finally {
    if (controller.signal.aborted) hint("已取消等待，已发出的请求可能计费。");
    session.request=null;
    sync();chat();
  }
}
function voice() {
  if (session.voice) return session.voice();
  if (!desktop && !confirm("浏览器听写可能将声音发送给浏览器的语音服务。继续听写？")) return;
  const id=++session.voiceId;
  try {
    session.voice=dictate((text,error)=>{
      if (id!==session.voiceId) return;
      session.voice=null;
      $("question").value+=text;
      hint(text?"听写已放入提问框，请核对后发送。":error||"没有听清，请重试。",!text);
      sync();
    });
    hint("正在听写，说完请停顿。不会自动发送。");
    sync();
  } catch(error) {hint(error.message,true);}
}
function load(note) {
  if (session.dirty && !confirm("当前笔记尚未保存，仍要切换吗？")) return false;
  finish(false);
  session.note=note;
  session.dirty=false;
  $("title").value=note.title;
  $("question").value="";
  $("images").checked=false;
  renderCards(note.cards,save);
  sync();chat();
  hint("只预览你选择的画面，不录制视频。截图与笔记保存在本机。");
  return true;
}
async function library() {
  if (!session.db) return hint("本机存储不可用，请导出笔记。",true);
  const notes=await session.db.list();
  const box=modal("本机笔记库");
  if (!notes.length) box.append(element("p","还没有笔记。截取重点或添加文字后自动保存。","empty"));
  for (const note of notes.sort((a,b)=>b.updated-a.updated)) {
    const row=element("div","","row");
    const entry=element("button",(note.title||"未命名笔记")+" · "+new Date(note.updated).toLocaleString(),"entry");
    entry.onclick=()=>{
      if (note.id===session.note.id || load(note)) $("modal").close();
    };
    const remove=element("button","删除","danger");
    remove.onclick=async ()=>{
      if (!confirm("永久删除该笔记和其中的截图？")) return;
      if (note.id===session.note.id && !load(newNote())) return;
      await session.db.remove(note.id);
      row.remove();
    };
    row.append(entry,remove);box.append(row);
  }
}
$("start").onclick=start;
$("pause").onclick=()=>finish(true);
$("stop").onclick=()=>finish(false);
$("mark").onclick=()=>{try {add("",capture(video));hint("已截取当前画面。");} catch(error) {hint(error.message,true);}};
$("add").onclick=()=>edit("文字笔记","",text=>{if(text)add(text);});
$("source").onclick=()=>edit("视频链接",session.note.source,url=>{session.note.source=url;sync();save();},true);
$("title").oninput=()=>{session.note.title=$("title").value;save();};
$("settings").onclick=()=>configure(session.api,setApi);
$("voice").onclick=voice;
$("read").onchange=()=>{if (!$("read").checked) speak("");};
$("send").onclick=()=>send();
$("question").onkeydown=event=>{if (event.ctrlKey && event.key==="Enter" && !session.request) send();};
for(const task of Object.keys(tasks)) $(task).onclick=()=>send(task);
$("fresh").onclick=()=>load(newNote());
$("library").onclick=()=>library().catch(()=>hint("打开笔记库失败，请检查本机存储。",true));
$("desk").onclick=()=>window.scrollTo({top:0,behavior:"smooth"});
$("export").onclick=()=>{
  const link=element("a","");
  link.download="Tongkan-"+session.note.id.slice(0,8)+".html";
  link.href=URL.createObjectURL(new Blob([htmlNote(session.note)],{type:"text/html;charset=utf-8"}));
  link.click();
  setTimeout(()=>URL.revokeObjectURL(link.href),30000);
};
window.addEventListener("pagehide",()=>{session.request?.abort();finish(false);});
setInterval(()=>{$("clock").textContent=now();},1000);
sync();chat();renderCards([],save);
try {session.db=await openLibrary();if(session.dirty)save();}
catch {$("storage").textContent="存储不可用，请及时导出"; }
