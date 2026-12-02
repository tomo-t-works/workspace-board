import "jsr:@supabase/functions-js/edge-runtime.d.ts";
Deno.serve(()=>new Response(JSON.stringify({error:"This one-time cleanup has been disabled"}),{status:410,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}}));
