import {endpoint} from "./core.js";
import {ask,desktop,listModels} from "./platform.js";
import {builtIn,COMFLY,parseModels} from "./models.js";
import {modelPicker} from "./model-picker.js";
import {$,modal} from "./ui.js";

const DEFAULT_TIP="请确认密钥属于所选站点。文字测试可能计费，目录不保证账号可用。";
function credentials(form,current) {
  const {base,key,model}=form.elements;
  const url=endpoint(base.value);
  const secret=key.value.trim().replace(/^Bearer\s+/i,"").trim() || (url===current?.url?current.key:"");
  if (!secret || /[^\x21-\x7e]/.test(secret)) throw Error("请检查密钥是否完整，勿带换行或空格。");
  return {url,key:secret,model:model.value.trim()};
}
function bindSite(form,options) {
  const {picker,current,status}=options;
  const {base,key,model,provider}=form.elements;
  const sameSite=current?.url===endpoint(COMFLY);
  provider.value=current && !sameSite?"custom":"comfly";
  base.value=current && !sameSite?current.url:COMFLY;
  model.value=current?.model || "";
  function reset() {
    form.dataset.remote="false";
    const preset=provider.value==="comfly";
    base.readOnly=preset;
    key.placeholder=current && base.value===(sameSite?COMFLY:current.url)?"留空沿用当前密钥":"粘贴本站的 API 密钥";
    picker.reset(preset?builtIn:[],preset?"Comfly 参考目录":"请读取本站模型");
    status.dataset.error="false";
    status.textContent=DEFAULT_TIP;
  }
  base.oninput=()=>{
    key.value="";
    model.value="";
    reset();
  };
  provider.onchange=()=>{
    base.value=provider.value==="comfly"?COMFLY:"";
    base.oninput();
  };
  key.oninput=()=>{
    if (form.dataset.remote==="true") reset();
    status.dataset.error="false";
    status.textContent=DEFAULT_TIP;
  };
  model.addEventListener("input",()=>{status.dataset.error="false";status.textContent=DEFAULT_TIP;});
  reset();
}
async function perform(action,context) {
  const {form,controller,current,apply,picker,status}=context;
  const listing=action==="list";
  if (form.inert) return;
  status.dataset.error="false";
  try {
    const config=credentials(form,current);
    if (!listing && (!config.model || /\s|^sk-/i.test(config.model))) throw Error("请点选模型或检查模型 ID。");
    form.inert=true;
    status.textContent=listing?"正在读取本站模型…":"正在测试 "+config.model+"…";
    if (listing) {
      const payload=await listModels(config,controller.signal);
      if (controller.signal.aborted) return;
      const rows=parseModels(payload,config.url===endpoint(COMFLY));
      form.dataset.remote="true";
      picker.reset(rows,"本站返回");
      if (!picker.selected()) form.elements.model.value="";
      status.textContent="已读取 "+rows.length+" 个候选型号，请选择并测试。";
    } else {
      await ask(config,[{role:"user",content:"Reply only OK"}],controller.signal);
      if (controller.signal.aborted) return;
      apply({...config,vision:picker.selected()?.vision});
      $("modal").close();
    }
  } catch(error) {
    status.dataset.error="true";
    status.textContent=error.message+(listing?" 可改用参考目录或手填模型 ID。":"");
  } finally {
    form.inert=false;
  }
}
export function configure(current,apply) {
  const container=modal("API 数据中心");
  container.append($("config").content.cloneNode(true));
  const form=$("apiForm");
  const controller=new AbortController();
  const context={form,controller,current,apply,picker:modelPicker(form),status:$("apiResult")};
  bindSite(form,context);
  $("keyHint").textContent="支持 Chat Completions。密钥仅当前会话有效，读取模型会带密钥访问本站。"+(desktop?"":" 网页需服务商允许跨域。");
  $("forget").onclick=()=>{apply(null);$("modal").close();};
  $("modal").addEventListener("close",()=>controller.abort(),{once:true});
  $("fetchModels").onclick=()=>perform("list",context);
  form.onsubmit=async event=>{event.preventDefault();await perform("test",context);};
}
