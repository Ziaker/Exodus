// ======================= HEMA / ATON HEMA — 3 opções (só N5; modo cartão 100% dentro do cartão) =======================
function hGeo(sc){const card=sc.ally,aim=sc.aim,org=card?[sc.origin[0],sc.origin[1]]:[sc.casterBox.cx,sc.casterBox.cy-2],[ux,uy,ang]=unit(org,aim);return{card,aim,org,ux,uy,ang,px:-uy,py:ux,kk:card?.62:1}}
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
// ---- A · Anéis aninhados: 4 N5 concêntricos crescem de dentro p/ fora, voam com ecos e, no impacto, saem como ondas em sequência
function hemaA(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk}=g,R0=(z?44:36)*kk,RS=[.25,.48,.74,1],col=i=>i%2?P.main:(z&&i===3?GOLD:P.light),
 ring=(cx,cy,i,k,al)=>G(GL.N5,cx,cy,2*R0*RS[i]*k/.37,0,col(i),{al,halo:Math.max(1,R0*RS[i]*.06)});
 const anticipate=()=>{if(t>=tL)return;for(let i=0;i<4;i++){const k=eBack(Math.max(.001,seg(t,i*.07,i*.07+.25)));ring(org[0],org[1],i,k*(1+Math.sin(t*50)*.03*seg(t,tL*.8,tL)),1)}};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f)*.5+f*.5;for(let j=4;j>=1;j--){const ee=Math.max(0,e-j*.07);ring(lerp(org[0],aim[0],ee),lerp(org[1],aim[1],ee),3,1-j*.1,.4*(1-j/5))}
  for(let i=0;i<4;i++)ring(lerp(org[0],aim[0],e),lerp(org[1],aim[1],e),i,1+Math.sin(f*Math.PI)*.1*(i%2?1:-1),1)};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit;for(let i=0;i<4;i++){const u=seg(ft,i*.05,i*.05+.32),al=1-seg(ft,i*.05+.1,i*.05+.34);if(al>0)ring(aim[0],aim[1],i,1+eOut(u)*(.5+i*.1),al*(i===0?1:.95))}
  const d=seg(ft,0,.12);if(d<1)ring(aim[0],aim[1],0,1+d*.3,1-d)};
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
// ---- C · Fio de contas: um fio de N5 enrolado no conjurador desenrola em S até o alvo, se enrola em espiral e estoura
function hemaC(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk,ux,uy,px,py}=g,nb=z?34:26,L=Math.hypot(aim[0]-org[0],aim[1]-org[1]),gap=.03,sz=i=>(15-i*.2)*kk/.37,col=i=>i%2?P.main:(z&&i%4===0?GOLD:P.light),
 coil=(cx,cy,i,k,sp)=>{const a=i*.55+sp,r=(3+i*(z?1.7:1.5))*kk*k;return[cx+Math.cos(a)*r,cy+Math.sin(a)*r]};
 const bead=(x,y,i,al,k)=>G(GL.N5,x,y,sz(i)*(k||1),0,col(i),{al,halo:1});
 const anticipate=()=>{if(t>=tL)return;for(let i=0;i<nb;i++){const k=eBack(Math.max(.001,seg(t,i*.008,i*.008+.22)));const p=coil(org[0],org[1],i,1,t*6);bead(p[0],p[1],i,1,k)}};
 const lineAt=(e,i,amp,ph)=>{const ee=Math.max(0,e-i*gap),s=ee*L,lat=Math.sin(i*.55-ph*12)*amp*Math.min(1,s/30);return[org[0]+(aim[0]-org[0])*ee+px*lat,org[1]+(aim[1]-org[1])*ee+py*lat,ee]};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f)*.4+f*.6,amp=26*kk*Math.sin(Math.PI*Math.min(1,f*1.1));for(let i=nb-1;i>=0;i--){const p=lineAt(e,i,amp,t);if(p[2]<=0){const q=coil(org[0],org[1],i,1-f,t*6);bead(q[0],q[1],i,1)}else bead(p[0],p[1],i,1)}};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,u1=eOut(seg(ft,0,.2)),u2=seg(ft,.22,.55);if(u2>=1)return;for(let i=0;i<nb;i++){const p=lineAt(1,i,0,0),q=coil(aim[0],aim[1],i,1.5,ft*7),x=lerp(p[0],q[0],u1),y=lerp(p[1],q[1],u1),a=Math.atan2(q[1]-aim[1],q[0]-aim[0]),dd=eOut(u2)*(20+i*1.1)*kk;bead(x+Math.cos(a)*dd,y+Math.sin(a)*dd,i,1-u2,1-u2*.4)}};
 return Object.assign(hMeta(c,P,sc),{anticipate,flight,impact})}
// ---- D · Fio + Anéis (mix C+A): fio de contas enrolado no conjurador; a cabeça é um N5 aninhado que puxa o fio em S; no alvo o fio se enrola e os anéis saem em ondas
function hemaD(t,sc,P){const z=st.z,g=hGeo(sc),c=hT(t,z),{tL,tHit,T}=c,{org,aim,kk,px,py}=g,nb=z?24:18,L=Math.hypot(aim[0]-org[0],aim[1]-org[1]),gap=.035,R0=(z?32:26)*kk,RS=[.25,.48,.74,1],
 col=i=>i%2?P.main:(z&&i%4===0?GOLD:P.light),szb=i=>(12-i*.22)*kk/.37,rcol=i=>i%2?P.main:(z&&i===3?GOLD:P.light),
 ring=(cx,cy,i,k,al)=>G(GL.N5,cx,cy,2*R0*RS[i]*k/.37,0,rcol(i),{al,halo:Math.max(1,R0*RS[i]*.07)}),
 bead=(x,y,i,al,k)=>G(GL.N5,x,y,szb(i)*(k||1),0,col(i),{al,halo:1}),
 coil=(cx,cy,i,k,sp)=>{const a=i*.6+sp,r=(R0*.8+i*(z?1.6:1.4)*kk)*k;return[cx+Math.cos(a)*r,cy+Math.sin(a)*r]},
 lineAt=(e,i,amp,ph)=>{const ee=Math.max(0,e-(i+3)*gap),lat=Math.sin(i*.55-ph*12)*amp*Math.min(1,ee*L/30);return[org[0]+(aim[0]-org[0])*ee+px*lat,org[1]+(aim[1]-org[1])*ee+py*lat,ee]};
 const anticipate=()=>{if(t>=tL)return;for(let i=0;i<nb;i++){const k=eBack(Math.max(.001,seg(t,i*.008,i*.008+.22))),p=coil(org[0],org[1],i,1,t*6);bead(p[0],p[1],i,1,k)}
  for(let i=0;i<4;i++)ring(org[0],org[1],i,eBack(Math.max(.001,seg(t,.12+i*.06,.12+i*.06+.22))),1)};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f)*.4+f*.6,amp=24*kk*Math.sin(Math.PI*Math.min(1,f*1.1));
  for(let i=nb-1;i>=0;i--){const p=lineAt(e,i,amp,t);if(p[2]<=0){const q=coil(org[0],org[1],i,1-f,t*6);bead(q[0],q[1],i,1)}else bead(p[0],p[1],i,1)}
  const hx=lerp(org[0],aim[0],e),hy=lerp(org[1],aim[1],e);for(let i=0;i<4;i++)ring(hx,hy,i,1+Math.sin(f*Math.PI)*.08*(i%2?1:-1),1)};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,u1=eOut(seg(ft,0,.2)),u2=seg(ft,.22,.5);
  for(let i=0;i<4;i++){const u=seg(ft,i*.05,i*.05+.32),al=1-seg(ft,i*.05+.1,i*.05+.34);if(al>0)ring(aim[0],aim[1],i,1+eOut(u)*(.55+i*.12),al)}
  if(u2<1)for(let i=0;i<nb;i++){const p=lineAt(1,i,0,0),q=coil(aim[0],aim[1],i,1.4,ft*7),x=lerp(p[0],q[0],u1),y=lerp(p[1],q[1],u1),a=Math.atan2(q[1]-aim[1],q[0]-aim[0]),dd=eOut(u2)*(18+i*1)*kk;bead(x+Math.cos(a)*dd,y+Math.sin(a)*dd,i,1-u2,1-u2*.4)}};
 return Object.assign(hMeta(c,P,sc),{anticipate,flight,impact})}
function renderHema(t,sc,P){return[hemaA,hemaB,hemaC,hemaD][st.opt||0](t,sc,P)}
const DUR_H=2.0;
function ease01(k){return eOut(clamp(k))}
