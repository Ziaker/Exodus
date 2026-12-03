import re,base64
S="C:/Users/zerke/AppData/Local/Temp/claude/s/023679120674/scratchpad/"
h=open(S+"proto2_body.html",encoding="utf-8").read()
a=h.index("// ======================= TALQA KORA");b=h.index("const R={seti")
h=h[:a]+open(S+"talqa3.js",encoding="utf-8").read()+h[b:]
def r(x,y):
    global h
    assert h.count(x)==1,x;h=h.replace(x,y)
r("const st={p:'seti',","const st={opt:0,p:'talqa',")
r("[['seti','Seti'],['hema','Hema'],['talqa','Talqa Kora']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;if(st.p===k)b.className='on';b.onclick=()=>{st.p=k;if(k==='talqa')st.z=false;st.t=0;ui()};pr.appendChild(b)});",
 "[[0,'A · Chuva'],[1,'B · Brotam do chão'],[2,'C · Lanceiro']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;if(st.opt===k)b.className='on';b.onclick=()=>{st.opt=k;st.t=0;ui()};pr.appendChild(b)});")
r("(st.rep?2.9:2.4)","(st.rep?2.3:1.7)")
r("<title>Anpu — Seti · Hema · Talqa Kora (hieróglifos NewGardiner como tipografia)</title>","<title>Anpu — Talqa Kora: 3 novas opções (T22 como tipografia)</title>")
r("ctx.lineWidth=th+Math.max(4,s*.06)","ctx.lineWidth=th+(s<26?2:(s<50?3.8:Math.max(4,s*.06)))")
h=h.replace("__B64__",base64.b64encode(open(S+'ng_s3.ttf','rb').read()).decode())
out="C:/Users/zerke/OneDrive/Área de Trabalho/Exodus/docs/vfx_refs/anpu_prayers/anpu_talqa_opcoes.html"
open(out,"w",encoding="utf-8").write(h)
js=h[h.index("<script>")+8:h.rindex("</script>")];open(S+"chk.js","w",encoding="utf-8").write(js)
print(len(h),"arc",js.count("ctx.arc("),"grad",len(re.findall("create(Linear|Radial)Gradient",js)),"shadow",js.count("shadowBlur"),"heb",len(re.findall("[\u0590-\u05FF]",h)))
