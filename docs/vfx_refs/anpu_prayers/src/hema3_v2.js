// ======================= HEMA / ATON HEMA — 3 opções (só N5; modo cartão 100% dentro do cartão) =======================
function hGeo(sc){const card=sc.ally,aim=sc.aim,org=card?[sc.box.cx+(sc.origin[0]-sc.box.cx)*.15,sc.box.y-6]:[sc.casterBox.cx,sc.casterBox.cy-2],[ux,uy,ang]=unit(org,aim);return{card,aim,org,ux,uy,ang,px:-uy,py:ux,kk:card?.5:1}}
function hT(t,z){const tL=.4,tF=.3,tHit=tL+tF,T=te(t,tHit);return{t,tL,tF,tHit,T,fade:st.side==='allies'?seg(T,tHit+.22,tHit+.5):seg(T,tHit+.3,tHit+.6)}}
function hMarks(t,c,P,sc){if(!st.point||t<c.tHit-.1)return;const z=st.z,k=sc.k,m=ease01(seg(t,c.tHit-.1,c.tHit+.22)),nn=z?2:1,out=1-seg(t,DUR_H-.55,DUR_H-.2),[mx,my]=sc.mark;
 const fr=seg(t,c.tHit,c.tHit+.5);if(fr>0&&fr<1)for(let i=0;i<4;i++){const u=clamp(fr*1.2-i*.12);G(GL.N5,mx+(i-1.5)*5*k,my-u*28*k,26*k*(1-u*.4),0,z?GOLD:P.light,{al:1-u*.5})}
 ctx.save();ctx.globalAlpha=Math.max(0,out)*m;tagBox(mx+(sc.casterIsCard?100:0),my+(sc.casterIsCard?-6:0),'MAK +'+nn,z?GOLD:P.light,P.main);ctx.restore()}
function hMeta(c,P,sc){const z=st.z;return{tHit:c.tHit,casterBlock:()=>{},hitT:c.tHit+.07,dmg:z?'-25':'-15',post:c.T-c.tHit,tag:null,marks:()=>hMarks(c.t,c,P,sc),
 log0:z?'ATON HEMA! A hieroglyph sun-disc of N5 gathers and flies!':'HEMA gathers a sphere of sun-discs and hurls it!',
 log1:st.point?(z?'ATON HEMA lands on POINT! 25 MAGI — MAK +2 until end of next round!':'HEMA lands on POINT! 15 MAGI — MAK +1 until end of next round!'):(z?'ATON HEMA strikes! 25 MAGI (pointer missed POINT).':'HEMA strikes! 15 MAGI (pointer missed POINT).'),top:z?'ATON HEMA':'HEMA'}}
function dDisc(cx,cy,R,al,P,o){o=o||{};if(R<5)return;const z=st.z,d=Math.max(5,R*.3),gs=d/.37,c0=Math.cos(o.ang||0),s0=Math.sin(o.ang||0),sx=1+(o.str||0),spin=o.spin||0;
 const put=(px,py,sz,cl)=>{const u=px*c0+py*s0,v=-px*s0+py*c0,u2=u*sx,v2=v/(1+(sx-1)*.5);G(GL.N5,cx+u2*c0-v2*s0,cy+u2*s0+v2*c0,sz,0,cl,{al,halo:Math.max(.8,d*.12)})};
 let i=0;for(let r=0;r<=R-d*.5;r+=d*.9,i++){const nn=i?Math.max(1,Math.round(2*Math.PI*r/(d*.95))):1;for(let q=0;q<nn;q++){const a=q/nn*Math.PI*2+(i%2?-spin:spin)*.5;put(Math.cos(a)*r,Math.sin(a)*r,gs,i===0?P.light:(i%2?P.main:(z?GOLD:P.light)))}}
 const nr=Math.max(6,Math.round(2*Math.PI*R/(d*1.25)));for(let q=0;q<nr;q++){const a=q/nr*Math.PI*2-spin*.8;put(Math.cos(a)*R,Math.sin(a)*R,d*1.25/.37,z?GOLD:P.light)}}
function hRing(g,P,r,al,n,sz,R0,R1){const ry=g.card?.5:1;for(let i=0;i<n;i++){const a=i/n*Math.PI*2+.2,rr=lerp(R0,R1,r);G(GL.N5,g.aim[0]+Math.cos(a)*rr,g.aim[1]+Math.sin(a)*rr*ry,sz*(1-r),0,i%2?P.main:P.light,{al,halo:1})}}
// ---- A · Disco: disco compacto de N5 que gira, voa em arco, achata no alvo e se abre em ondas
function hemaA(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk,card}=g,R=(z?54:42)*kk,spin=t*3,ctrl=card?[(org[0]+aim[0])/2,(org[1]+aim[1])/2]:[(org[0]+aim[0])/2-40,Math.min(org[1],aim[1])-50],
 bez=u=>[(1-u)*(1-u)*org[0]+2*(1-u)*u*ctrl[0]+u*u*aim[0],(1-u)*(1-u)*org[1]+2*(1-u)*u*ctrl[1]+u*u*aim[1]];
 const anticipate=()=>{if(t>=tL)return;const gw=eBack(Math.max(.001,seg(t,0,tL*.75))),sq=Math.sin(t*60)*.05*seg(t,tL*.8,tL);dDisc(org[0],org[1],R*gw*(1+sq),1,P,{spin})};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=eIO(seg(T,tL,tHit));for(let j=5;j>=1;j--){const p=bez(Math.max(0,f-j*.06));dDisc(p[0],p[1],R*(1-j*.12),.5*(1-j/6),P,{spin})}const p=bez(f),p2=bez(Math.min(1,f+.02));dDisc(p[0],p[1],R,1,P,{spin,str:.5*Math.sin(f*Math.PI)+.1,ang:Math.atan2(p2[1]-p[1],p2[0]-p[0])})};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,ex=seg(ft,.04,.3);if(ex<1)dDisc(aim[0],aim[1],R*(1+ex*1.2),1-ex*ex,P,{spin,str:-.4*(1-ex),ang:g.ang});
  for(let w=0;w<2;w++){const r=seg(ft,.03+w*.07,.4+w*.07);if(r>0&&r<1)hRing(g,P,r,1-r*.5,16,R*.8,R*.6,R*(w?1.8:2.6))}};
 return Object.assign(hMeta(c,P,sc),{anticipate,flight,impact})}
// ---- B · Órbita: um N5 grande no centro e satélites de N5 que o orbitam; no impacto cada satélite acerta o alvo
function hemaB(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk,card}=g,Rc=(z?30:24)*kk,ro=(z?60:48)*kk,n=z?4:3,spin=t*4.2,SC=Rc*2/.37;
 const sat=(cx,cy,i,rad,al)=>{const a=i/n*Math.PI*2+spin;return[cx+Math.cos(a)*rad,cy+Math.sin(a)*rad]};
 const draw=(cx,cy,coreS,orbitK,al,skip)=>{const nb=24,vis=Math.ceil(nb*orbitK);for(let q=0;q<vis;q++){const a=q/nb*Math.PI*2;G(GL.N5,cx+Math.cos(a)*ro*orbitK,cy+Math.sin(a)*ro*orbitK,7*kk/.37*.9,0,P.dark===undefined?P.main:P.main,{al:al*.55,halo:.8})}
  for(let i=0;i<n;i++){if(skip&&skip(i))continue;const p=sat(cx,cy,i,ro*orbitK);G(GL.N5,p[0],p[1],13*kk/.37,0,i%2?P.light:P.main,{al,halo:1.2})}
  G(GL.N5,cx,cy,SC*coreS,0,P.light,{al});G(GL.N5,cx,cy,SC*coreS*.5,0,P.main,{al})};
 const anticipate=()=>{if(t>=tL)return;const gw=eBack(Math.max(.001,seg(t,0,tL*.5))),ok=eOut(seg(t,.2,tL*.85));draw(org[0],org[1],gw,ok,1)};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f)*.55+f*.45;for(let j=4;j>=1;j--){const ee=Math.max(0,e-j*.07);G(GL.N5,lerp(org[0],aim[0],ee),lerp(org[1],aim[1],ee),SC*(1-j*.12),0,P.main,{al:.45*(1-j/5)})}draw(lerp(org[0],aim[0],e),lerp(org[1],aim[1],e),1,1,1)};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,ex=seg(ft,.04+n*.06,.22+n*.06);
  draw(aim[0],aim[1],(1+.12*wobble(T,tHit,1,30,6))*(1-ex)*(1-c.fade*.0),1,1-c.fade,i=>{const hi=.02+i*.06,u=seg(ft,hi,hi+.07);return u>=1});
  for(let i=0;i<n;i++){const hi=.02+i*.06,u=seg(ft,hi,hi+.07);if(u>0&&u<1){const p=sat(aim[0],aim[1],i,ro*(1-eIn(u)));G(GL.N5,p[0],p[1],13*kk/.37*(1-.3*u),0,P.light,{al:1})}
   const r=seg(ft,hi+.07,hi+.32);if(r>0&&r<1)hRing(g,P,r,1,6,Rc*.9,Rc*.4,Rc*2.1)}
  if(ex>0&&ex<1)hRing(g,P,ex,1,14,Rc*1.2,Rc*.8,Rc*3.2)};
 return Object.assign(hMeta(c,P,sc),{anticipate,flight,impact})}
// ---- C · Sol de Aton: disco com raios de contas de N5; raios se varrem para trás no voo e chicoteiam no impacto
function hemaC(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk,ang}=g,Rc=(z?24:20)*kk,L=(z?54:54)*kk,n=z?16:12,aB=ang+Math.PI,spin=t*1.1,SC=Rc*2/.37;
 const adiff=(a,b)=>((b-a+Math.PI*3)%(Math.PI*2))-Math.PI;
 const sun=(cx,cy,grow,len,sweep,al)=>{for(let i=0;i<n;i++){const a=i/n*Math.PI*2+spin,dA=adiff(a,aB);for(let j=0;j<6;j++){const f=j/5,r=Rc*1.2*grow+f*L*len,aa=a+dA*sweep*f,sz=(10-j*1.3)*kk/.37;G(GL.N5,cx+Math.cos(aa)*r,cy+Math.sin(aa)*r,sz,0,(i+j)%2?P.main:P.light,{al,halo:1})}}
  G(GL.N5,cx,cy,SC*grow,0,P.light,{al});G(GL.N5,cx,cy,SC*grow*.5,0,P.main,{al})};
 const anticipate=()=>{if(t>=tL)return;sun(org[0],org[1],eBack(Math.max(.001,seg(t,0,tL*.55))),eOut(seg(t,.2,tL*.9)),Math.sin(t*50)*.05*seg(t,tL*.75,tL),1)};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f)*.5+f*.5,sw=.85*Math.min(1,f*5);sun(lerp(org[0],aim[0],e),lerp(org[1],aim[1],e),1,1.15,sw,1)};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,sw=lerp(.85,-.6,seg(ft,0,.08)),len=1.15+seg(ft,.08,.35)*1.1,al=1-seg(ft,.12,.4);if(al>0)sun(aim[0],aim[1],1-seg(ft,.15,.4)*.7,len,sw,al);
  const r=seg(ft,.05,.4);if(r>0&&r<1)hRing(g,P,r,1,12,Rc*.9,Rc,Rc*3.4)};
 return Object.assign(hMeta(c,P,sc),{anticipate,flight,impact})}
function renderHema(t,sc,P){return[hemaA,hemaB,hemaC][st.opt||0](t,sc,P)}
const DUR_H=2.0;
function ease01(k){return eOut(clamp(k))}
