import {categories,filterModels} from "./models.js";
import {element} from "./ui.js";

export function modelPicker(form) {
  const find=id=>form.querySelector("#"+id);
  const search=find("searchModel"),vision=find("vision"),input=form.elements.model;
  const brands=find("brands"),results=find("results");
  const state={models:[],brand:"",source:""};
  function render() {
    const rows=filterModels(state.models,{brand:state.brand,search:search.value,vision:vision.checked});
    for (const item of brands.children)
      item.setAttribute("aria-pressed",String(!search.value.trim() && item.textContent===state.brand));
    find("catalogSource").textContent=state.source+" · "+rows.length+" 个";
    results.replaceChildren();
    results.scrollTop=0;
    if (!rows.length) results.append(element("p","没有匹配结果，可取消筛选或手填 ID。","empty"));
    for (const model of rows) {
      const item=element("button","","modelResult");
      item.type="button";
      item.dataset.id=model.id;
      const label=model.vision==null?"识图待确认":model.vision?"可附图":"仅文字";
      item.append(element("strong",model.id),element("span",model.brand+" · "+label));
      item.setAttribute("aria-pressed",String(model.id===input.value));
      item.onclick=()=>{
        input.value=model.id;
        input.dispatchEvent(new Event("input",{bubbles:true}));
      };
      results.append(item);
    }
  }
  function reset(models,source) {
    Object.assign(state,{models,source});
    search.value="";
    vision.checked=false;
    vision.disabled=!models.some(row=>row.vision===true);
    brands.replaceChildren();
    const names=categories(models);
    state.brand=names[0];
    for (const name of names) {
      const item=element("button",name);
      item.type="button";
      item.onclick=()=>{state.brand=name;search.value="";render();};
      brands.append(item);
    }
    brands.scrollTop=0;
    render();
  }
  search.oninput=vision.onchange=render;
  search.onkeydown=event=>{if (event.key==="Enter") event.preventDefault();};
  input.oninput=()=>{
    for (const item of results.querySelectorAll("button"))
      item.setAttribute("aria-pressed",String(item.dataset.id===input.value));
  };
  return {reset,selected:()=>state.models.find(m=>m.id===input.value.trim())};
}
