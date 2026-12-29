// A fake model: logs each request body, and answers "ok" in the shape asked for.
import http from 'http'; import fs from 'fs';
const LOG = process.env.LOG || '/tmp/requests.jsonl';
http.createServer((q, r) => { let b=''; q.on('data', c => b+=c); q.on('end', () => {
  fs.appendFileSync(LOG, JSON.stringify({ method:q.method, url:q.url, body:b }) + '\n');
  let j={}; try { j=JSON.parse(b); } catch {}
  const sse = (evs) => { r.writeHead(200,{'content-type':'text/event-stream'}); for (const [e,d] of evs) r.write((e?`event: ${e}\n`:'')+`data: ${typeof d==='string'?d:JSON.stringify(d)}\n\n`); r.end(); };
  const js = (o) => { r.writeHead(200,{'content-type':'application/json'}); r.end(JSON.stringify(o)); };
  const u={prompt_tokens:1,completion_tokens:1,total_tokens:2}, m=j.model||'fake';
  if (q.url.includes('/chat/completions')) {
    if (!j.stream) return js({id:'c1',object:'chat.completion',created:1,model:m,choices:[{index:0,message:{role:'assistant',content:'ok'},finish_reason:'stop'}],usage:u});
    const c=(delta,f=null)=>({id:'c1',object:'chat.completion.chunk',created:1,model:m,choices:[{index:0,delta,finish_reason:f}]});
    return sse([[null,c({role:'assistant',content:'ok'})],[null,{...c({},'stop'),usage:u}],[null,'[DONE]']]);
  }
  if (q.url.includes('/responses')) {
    const item={id:'m1',type:'message',status:'completed',role:'assistant',content:[{type:'output_text',text:'ok',annotations:[]}]};
    const R=(s,o)=>({id:'r1',object:'response',created_at:1,status:s,model:m,output:o,parallel_tool_calls:true,tool_choice:'auto',tools:[],error:null,incomplete_details:null,instructions:null,metadata:{},temperature:1,top_p:1,usage:{input_tokens:1,output_tokens:1,total_tokens:2,input_tokens_details:{cached_tokens:0},output_tokens_details:{reasoning_tokens:0}}});
    if (!j.stream) return js(R('completed',[item]));
    let n=0; const e=(t,o)=>[t,{type:t,sequence_number:n++,...o}];
    return sse([e('response.created',{response:R('in_progress',[])}),e('response.output_item.added',{output_index:0,item:{...item,status:'in_progress',content:[]}}),e('response.content_part.added',{item_id:'m1',output_index:0,content_index:0,part:{type:'output_text',text:'',annotations:[]}}),e('response.output_text.delta',{item_id:'m1',output_index:0,content_index:0,delta:'ok'}),e('response.output_text.done',{item_id:'m1',output_index:0,content_index:0,text:'ok'}),e('response.content_part.done',{item_id:'m1',output_index:0,content_index:0,part:item.content[0]}),e('response.output_item.done',{output_index:0,item}),e('response.completed',{response:R('completed',[item])})]);
  }
  if (q.url.includes('/messages/count_tokens')) return js({input_tokens:1});
  if (q.url.includes('/messages')) {
    const msg=(content,stop_reason)=>({id:'msg_1',type:'message',role:'assistant',model:m,content,stop_reason,stop_sequence:null,usage:{input_tokens:1,output_tokens:1}});
    if (!j.stream) return js(msg([{type:'text',text:'ok'}],'end_turn'));
    const e=(type,o={})=>[type,{type,...o}];
    return sse([e('message_start',{message:msg([],null)}),e('content_block_start',{index:0,content_block:{type:'text',text:''}}),e('content_block_delta',{index:0,delta:{type:'text_delta',text:'ok'}}),e('content_block_stop',{index:0}),e('message_delta',{delta:{stop_reason:'end_turn',stop_sequence:null},usage:{output_tokens:1}}),e('message_stop')]);
  }
  if (q.url.includes('/models')) return js({object:'list',data:[{id:'fake',object:'model',created:1,owned_by:'x',context_length:200000}]});
  js({});
});}).listen(8099,'0.0.0.0');
