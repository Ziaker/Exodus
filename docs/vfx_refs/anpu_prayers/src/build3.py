import re,base64
S="C:/Users/zerke/AppData/Local/Temp/claude/s/023679120674/scratchpad/"
h=open(S+"proto2_body.html",encoding="utf-8").read()
a=h.index("// ======================= SETI / SESHER");b=h.index("// ======================= HEMA")
h=h[:a]+open(S+"seti3.js",encoding="utf-8").read()+"\n"+h[b:]
def r(x,y):
    global h
    assert h.count(x)==1,x;h=h.replace(x,y)
r("const st={p:'seti',","const st={opt:0,p:'seti',")
r("[['seti','Seti'],['hema','Hema'],['talqa','Talqa Kora']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;if(st.p===k)b.className='on';b.onclick=()=>{st.p=k;if(k==='talqa')st.z=false;st.t=0;ui()};pr.appendChild(b)});",
 "[[0,'A · Flecha única'],[1,'B · Queda'],[2,'C · Mosaico']].forEach(([k,l])=>{const b=document.createElement('button');b.textContent=l;if(st.opt===k)b.className='on';b.onclick=()=>{st.opt=k;st.t=0;ui()};pr.appendChild(b)});")
r("const DUR=()=>st.p==='seti'?(st.z?1.9:2.3)","const DUR=()=>st.p==='seti'?(st.z?2.4:3.0)")
r("<title>Anpu — Seti · Hema · Talqa Kora (hieróglifos NewGardiner como tipografia)</title>","<title>Anpu — Seti: 3 opções (T11 como tipografia)</title>")
r("else{clipOutsideLog(()=>{eff.anticipate&&eff.anticipate();eff.flight();});\n  withCardClip(sc.box,shake,()=>{drawMuralCartouche(sc.box,unfold,P,true);eff.impact()});",
  "else{withCardClip(sc.box,shake,()=>{drawMuralCartouche(sc.box,unfold,P,true);eff.anticipate&&eff.anticipate();eff.flight();eff.impact()});")
r("ctx.lineWidth=th+Math.max(4,s*.12)" if False else "ctx.lineWidth=th+Math.max(4,s*.06)","ctx.lineWidth=th+(s<50?2.2:Math.max(4,s*.06))")
h=h.replace("__B64__",base64.b64encode(open(S+'ng_s3.ttf','rb').read()).decode())
out="C:/Users/zerke/OneDrive/Área de Trabalho/Exodus/docs/vfx_refs/anpu_prayers/anpu_seti_opcoes.html"
open(out,"w",encoding="utf-8").write(h)
js=h[h.index("<script>")+8:h.rindex("</script>")];open(S+"chk.js","w",encoding="utf-8").write(js)
print(len(h),"arc",js.count("ctx.arc("),"grad",len(re.findall("create(Linear|Radial)Gradient",js)),"shadow",js.count("shadowBlur"),"heb",len(re.findall("[\u0590-\u05FF]",h)),"gold",js.count("'#ffd84a'"))
