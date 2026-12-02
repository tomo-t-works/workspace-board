import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"content-type, apikey, authorization","Access-Control-Allow-Methods":"POST, OPTIONS"};
const json=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{...cors,"Content-Type":"application/json","Cache-Control":"no-store"}});

Deno.serve(async(req:Request)=>{
  if(req.method==="OPTIONS")return new Response(null,{headers:cors});
  if(req.method!=="POST")return json({error:"Method not allowed"},405);
  const secrets=JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS")??"{}"),secret=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")??secrets.default;
  if(!secret)return json({error:"Server secret is unavailable"},500);
  const supabase=createClient(Deno.env.get("SUPABASE_URL")!,secret);
  const {data:rows,error}=await supabase.from("workspace_boards").select("id,revision,updated_at,data").order("updated_at",{ascending:false});
  if(error)return json({error:error.message},500);
  const boards=await Promise.all((rows??[]).map(async row=>{
    const {data:files}=await supabase.storage.from("workspace-files").list(row.id,{limit:1000,sortBy:{column:"name",order:"asc"}});
    const bytes=(files??[]).reduce((sum,file)=>sum+Number(file.metadata?.size??0),0);
    return{id:row.id,title:row.data?.title||"名称未設定",iconText:row.data?.iconText||"資",iconColor:row.data?.iconColor||"#203c38",updatedAt:row.updated_at,itemCount:Array.isArray(row.data?.items)?row.data.items.length:0,fileCount:files?.length??0,bytes,deletedAt:row.data?.deletedAt||null,adminRequired:row.data?.access?.adminPasscodeRequired===true};
  }));
  return json({boards});
});
