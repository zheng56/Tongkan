import {endpoint} from "./core.js";
import {ask,desktop} from "./platform.js";
export const $ = id=>document.getElementById(id);
export function element(tag,text,cls="") {
  const item = document.createElement(tag);
  item.textContent = text;
  item.className = cls;
  return item;
}
export function hint(text,error=false) {
  $("hint").textContent = text;
  $("hint").classList.toggle("error",error);
}
export function modal(title) {
  $("modalTitle").textContent = title;
  $("content").replaceChildren();
  $("modal").showModal();
  return $("content");
}
$("close").onclick = ()=>$("modal").close();
$("modal").addEventListener("close",()=>$("content").replaceChildren());
export function edit(label,value,save,url=false) {
  const form = element("form","");
  const input = element(url?"input":"textarea","");
  input.value = value;
  input.maxLength = 12000;
  if (url) { input.type="url"; input.placeholder="https://…"; input.pattern="https?://.+"; }
  else input.rows=6;
  input.setAttribute("aria-label",label);
  form.append(input,element("button","保存","primary"));
  form.onsubmit = event=>{
    event.preventDefault();
    save(input.value.trim());
    $("modal").close();
  };
  modal(label).append(form);
  input.focus();
}
export function configure(current,apply) {
  const container = modal("API 设置");
  container.append($("config").content.cloneNode(true));
  const form = container.querySelector("form");
  const fields = form.elements;
  const status = $("apiResult");
  fields.base.value = current?.url || "";
  fields.model.value = current?.model || "";
  $("keyHint").textContent = "密钥仅当前会话有效，关闭后需重新填写。"+(desktop?"":"服务商需支持浏览器跨域请求。");
  $("forget").onclick = ()=>{apply(null);$("modal").close();};
  const controller = new AbortController();
  $("modal").addEventListener("close",()=>controller.abort(),{once:true});
  form.onsubmit = async event=>{
    event.preventDefault();
    try {
      const config = {url:endpoint(fields.base.value),model:fields.model.value.trim(),key:fields.key.value.trim()};
      if (!config.model || !config.key || /\s/.test(config.key)) throw Error("请检查模型 ID 与密钥。");
      Array.from(fields).forEach(item=>item.disabled=true);
      status.textContent="正在发送测试…";
      await ask(config,[{role:"user",content:"Reply only OK"}],controller.signal);
      if (!controller.signal.aborted) { apply(config); $("modal").close(); }
    } catch(error) {
      status.textContent=error.message;
      Array.from(fields).forEach(item=>item.disabled=false);
    }
  };
}
export function renderCards(cards,save) {
  $("count").textContent=cards.length;
  const list=$("cards");
  list.replaceChildren();
  if (!cards.length) list.append(element("p","截取重点后，在这里补充操作步骤和灵感。","empty"));
  for (const item of [...cards].reverse()) {
    const row=element("div","");
    row.append(element("small",item.time));
    if (item.image) {
      const img=element("img","");
      img.src=item.image;
      img.alt="查看 "+item.time+" 截图";
      img.onclick=()=>modal("学习 "+item.time).append(img.cloneNode());
      row.append(img);
    }
    const text=element("textarea","");
    text.placeholder="记录这一步…";
    text.value=item.text;
    text.onchange=()=>{item.text=text.value;save();};
    const remove=element("button","×");
    remove.title="删除这一条";
    remove.onclick=()=>{
      if (!confirm("删除这条重点记录？")) return;
      cards.splice(cards.indexOf(item),1);
      save();
      renderCards(cards,save);
    };
    row.append(text,remove);
    list.append(row);
  }
}
