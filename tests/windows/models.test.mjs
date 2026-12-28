import test from "node:test";
import assert from "node:assert/strict";
import {builtIn,COMMON,ALL,categories,filterModels,parseModels} from "../../docs/models.js";
import {decode,endpoint,readResponse} from "../../docs/core.js";
import {listModels} from "../../docs/platform.js";

test("参考目录分类、中文别名、视觉筛选和完整 ID",()=>{
  const groups=categories(builtIn);
  for (const name of [COMMON,ALL,"阿里 · 千问","DeepSeek","Kimi","OpenAI","豆包","智谱 GLM"])
    assert(groups.includes(name));
  const find=search=>filterModels(builtIn,{brand:COMMON,search});
  assert(find("千问").some(m=>m.id==="qwen-plus"));
  assert(find("月之暗面").some(m=>m.id==="kimi-k2.5"));
  assert(find("6.3").some(m=>m.id==="gpt-6.3-astra"));
  assert(find("").some(m=>m.id==="deepseek-v4.1-flash-1214"));
  const rows=filterModels(builtIn,{brand:ALL,search:"",vision:true});
  assert(rows.length && rows.every(m=>m.vision===true));
  assert(!builtIn.some(m=>/embedding|kling-|suno-|seedance/.test(m.id)));
});
test("第三方站点保留原始大小写与前缀，去重并拒绝空目录",()=>{
  const rows=parseModels({data:[{id:"team/Kimi-abc"},{id:"team/Kimi-abc"},{id:"QWEN-vl"},"my-model"]},false);
  assert.deepEqual(rows.map(r=>r.brand),["Kimi","阿里 · 千问","其他"]);
  assert.equal(rows[0].id,"team/Kimi-abc");
  assert.equal(rows[0].vision,null);
  assert.throws(()=>parseModels({data:[]},false));
});
test("读取模型使用选中站点，禁止跳转，不发送学习上下文",async t=>{
  const url=endpoint("https://test.invalid/api/v1/models");
  assert.equal(url,"https://test.invalid/api/v1/chat/completions");
  assert.throws(()=>endpoint("https://test.invalid/v1/responses"));
  const fetch=t.mock.method(globalThis,"fetch",async()=>new Response('{"data":[]}'));
  await listModels({url,key:"test-only"},new AbortController().signal);
  const [target,request]=fetch.mock.calls[0].arguments;
  assert.equal(target,"https://test.invalid/api/v1/models");
  assert.equal(request.headers.Authorization,"Bearer test-only");
  assert.equal(request.method,"GET");
  assert.equal(request.redirect,"error");
  assert.equal(request.body,undefined);
});
test("区分错误且不显示服务商原文或密钥",()=>{
  for (const [status,code,hint] of [[401,"invalid_api_key","密钥"],[403,"denied","权限"],[404,"model_not_found","模型"],[404,"missing","接口"],[429,"insufficient_quota","余额"],[500,"internal","稍后"]]) {
    assert.throws(()=>readResponse(status,JSON.stringify({error:{code,message:"secret echo"}})),
      err=>err.message.includes(hint)&&err.message.includes(String(status))&&!err.message.includes("secret"));
  }
  assert.throws(()=>decode(200,"<html>"),/JSON/);
});
