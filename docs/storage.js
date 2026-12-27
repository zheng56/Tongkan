const STORE = "sessions";
export async function openLibrary() {
  const request = indexedDB.open("tongkan-windows-web",1);
  request.onupgradeneeded = () => request.result.createObjectStore(STORE,{keyPath:"id"});
  const db = await new Promise((resolve,reject)=>{
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
  function run(mode, execute) {
    return new Promise((resolve,reject)=>{
      const tx = db.transaction(STORE,mode);
      const job = execute(tx.objectStore(STORE));
      tx.oncomplete = () => resolve(job.result);
      tx.onabort = () => reject(tx.error);
    });
  }
  return {
    save:note=>run("readwrite",store=>store.put(note)),
    list:()=>run("readonly",store=>store.getAll()),
    remove:id=>run("readwrite",store=>store.delete(id))
  };
}
export function newNote() {
  return {id:crypto.randomUUID(),title:"",source:"",seconds:0,cards:[],messages:[],updated:Date.now()};
}
function escapeHtml(text) {
  return text.replaceAll("&","&amp;").replaceAll("<","&lt;").replaceAll(">","&gt;").replaceAll('"',"&quot;");
}
export function htmlNote(note) {
  const title = escapeHtml(note.title || "同看笔记");
  const link = /^https?:\/\//i.test(note.source) ? escapeHtml(note.source) : "";
  const cards = note.cards.map(c=>{
    const image = /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(c.image) ? '<img alt="重点画面" src="'+c.image+'">' : "";
    return "<h3>学习 "+escapeHtml(c.time)+"</h3>"+image+"<p>"+escapeHtml(c.text)+"</p>";
  });
  const chat = note.messages.map(m=>"<h3>"+(m.role==="user"?"提问":"同看")+"</h3><p>"+escapeHtml(m.text)+"</p>");
  return '<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="referrer" content="no-referrer"><title>'+title+
    '</title><style>body{max-width:820px;margin:5% auto;padding:1rem;color:#252847;font:17px/1.8 sans-serif;overflow-wrap:anywhere}img{max-width:100%}p{white-space:pre-wrap}h3,a{color:#5545da}</style><h1>'+
    title+'</h1>'+(link?'<a href="'+link+'">打开视频</a>':'')+cards.join("")+chat.join("")+"</html>";
}
