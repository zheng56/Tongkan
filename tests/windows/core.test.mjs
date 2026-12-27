import test from "node:test";
import assert from "node:assert/strict";
import {compose,endpoint,decode,duration} from "../../docs/core.js";
import {htmlNote,newNote} from "../../docs/storage.js";
test("站点只用 HTTPS，支持完整接口和自定义前缀",()=>{
  for (const bad of ["http://test.invalid","https://user:pass@test.invalid","https://example.com/?key=x"]) assert.throws(()=>endpoint(bad));
  for (const base of ["","/v1/","/v1/chat/completions"]) assert.equal(endpoint("https://test.invalid"+base),"https://test.invalid/v1/chat/completions");
  assert.equal(endpoint("https://test.invalid/vendor/v2"),"https://test.invalid/vendor/v2/chat/completions");
});
test("默认不传截图和视频链接，附图上限为四张",()=>{
  const note = newNote();
  note.source="https://test.invalid/secret";
  note.cards=Array.from({length:7},(_,i)=>({time:duration(i),image:"private-"+i,text:"test"}));
  assert.doesNotMatch(JSON.stringify(compose(note,"question",[])),/private|secret/);
  assert.equal(compose(note,"question",note.cards)[1].content.filter(i=>i.type==="image_url").length,4);
});
test("兼容空错误字段，拒绝无效回复，提示接口错误",()=>{
  assert.equal(decode(200,JSON.stringify({error:null,choices:[{message:{content:"完成"}}]})),"完成");
  assert.throws(()=>decode(400,""),/400/);
  assert.throws(()=>decode(200,"{}"));
});
test("导出笔记阻止脚本和不安全链接",()=>{
  const note = newNote();
  note.source="javascript:alert(1)";
  note.title="<script>title</script>";
  note.messages.push({role:"assistant",text:"<img onerror=alert(1)>"});
  assert.doesNotMatch(htmlNote(note),/<script|<img|javascript:/);
});
