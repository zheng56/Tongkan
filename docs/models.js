import {BRANDS,OTHER,NON_CHAT,classify} from "./brands.js";
import {snapshot} from "./comfly-models.js";

export const COMFLY = "https://ai.comfly.org/v1";
export const COMMON = "常用";
export const ALL = "全部";
const COMMON_IDS = ["gpt-4.1-mini","gpt-6.3-astra","deepseek-v4.1-flash-1214","deepseek-chat",
  "qwen-plus","qwen3-vl-plus","kimi-k2.5","kimi-k3.1-pro","glm-4.5-flash","doubao-seed-2-0-lite-260215"];
export function modelsFrom(ids,comfly) {
  const models = [];
  for (const id of new Set(ids)) {
    if (typeof id !== "string" || !id || /\s|^sk-/i.test(id) || id.length>180 || NON_CHAT.test(id)) continue;
    const brand = classify(id);
    const vision = comfly && Object.hasOwn(snapshot,id) ? snapshot[id] : null;
    models.push({id,brand,vision});
  }
  return models;
}
export const builtIn = modelsFrom(Object.keys(snapshot),true);
export function categories(models) {
  const names = new Set(models.map(item=>item.brand));
  const brands = [...BRANDS.map(row=>row[0]),OTHER].filter(name=>names.has(name));
  if (models.some(m=>COMMON_IDS.includes(m.id))) return [COMMON,ALL,...brands];
  return [ALL,...brands];
}
export function filterModels(models,options) {
  const {brand,search,vision}=options;
  const words=search.trim().toLowerCase().split(/\s+/);
  let rows=models;
  if (search.trim()) {
    rows=models.filter(row=>{
      const aliases=BRANDS.find(([name])=>name===row.brand)?.[2] || "";
      const text=(row.id+" "+row.brand+" "+aliases).toLowerCase();
      return words.every(word=>text.includes(word));
    });
  } else if (brand===COMMON) {
    rows=COMMON_IDS.map(id=>models.find(m=>m.id===id)).filter(Boolean);
  } else if (brand!==ALL) rows=models.filter(m=>m.brand===brand);
  return vision ? rows.filter(m=>m.vision===true) : rows;
}
export function parseModels(body,comfly) {
  const list=body?.data ?? body?.models ?? body;
  if (!Array.isArray(list)) throw Error("站点没有返回模型清单。可手填模型 ID。");
  const models=modelsFrom(list.map(m=>typeof m==="string"?m:m?.id),comfly);
  if (!models.length) throw Error("没有找到聊天模型，请检查密钥分组或手填模型 ID。");
  return models;
}
