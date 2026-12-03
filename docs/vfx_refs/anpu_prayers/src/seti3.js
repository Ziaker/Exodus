// ======================= SETI / SESHER — 3 opções (só T11; modo cartão 100% dentro do cartão) =======================
function setiGeo(sc){const card=sc.ally,aim=card?[sc.box.cx,sc.box.cy+2]:sc.aim,org=card?[sc.box.x+34,sc.box.cy+2]:[190,200],[ux,uy,ang]=unit(org,aim);return{card,aim,org,ux,uy,ang,px:-uy,py:ux,kk:card?.5:1}}
function setiTimes(t,z,a,b,c,d){const tL=z?b:a,tF=z?d:c,tHit=tL+tF,T=te(t,tHit);return{tL,tF,tHit,T,fade:st.side==='allies'?seg(T,tHit+.4,tHit+.8):seg(T,tHit+.55,tHit+1.0)}}
function setiMeta(c){const z=st.z;return{tHit:c.tHit,casterBlock:()=>{},hitT:c.tHit+.07,dmg:'-15+MAK',post:c.T-c.tHit,tag:null,
 log0:z?'SESHER! A hieroglyphic arrow is loosed at once!':'SETI draws a hieroglyph arrow — it joins the queue.',
 log1:z?'SESHER pierces! 15 MAGI + MAK — no time to react!':'SETI strikes! 15 MAGI + MAK.',top:z?'SESHER · IMEDIATO':'SETI · FILA'}}
function setiBurst(g,c,P,sz,n,R){const ft=c.T-c.tHit,r=seg(ft,0,.34),kk=g.kk;if(r>0&&r<1)for(let j=0;j<n;j++){const a=j/n*Math.PI*2;G(GL.T11,g.aim[0]+Math.cos(a)*(10+r*R)*kk,g.aim[1]+Math.sin(a)*(10+r*R)*kk*(g.card?.45:1),sz*kk*(1-r),a,j%2?P.main:P.light,{al:1-r,halo:1.4})}
 if(st.z){const r2=seg(ft,.12,.5);if(r2>0&&r2<1)for(let j=0;j<n+4;j++){const a=j/(n+4)*Math.PI*2+.2;G(GL.T11,g.aim[0]+Math.cos(a)*(16+r2*(R+30))*kk,g.aim[1]+Math.sin(a)*(16+r2*(R+30))*kk*(g.card?.45:1),sz*.9*kk*(1-r2),a,GOLD,{al:1-r2,halo:1.4})}}}
// ---- A · Flecha única: uma T11 grande, com carga, apex, smear, hit-stop e acompanhamento
function setiA(t,sc,P){const z=st.z,g=setiGeo(sc),c=setiTimes(t,z,1.0,.45,.5,.22),{tL,tHit,T}=c,{ux,uy,ang,aim,org,px,py,kk}=g,S=(z?170:130)*kk;
 const anticipate=()=>{if(t>=tL)return;const a=seg(t,0,tL*.8),pull=20*kk*eIO(seg(t,tL*.3,tL*.8)),trem=Math.sin(t*90)*1.3*kk*seg(t,tL*.8,tL);
  for(let j=0;j<14;j++){const a0=j*.9+t*1.6,rr=(1-eOut(a))*(g.card?60:110)*kk+6;G(GL.T11,org[0]+Math.cos(a0)*rr,org[1]+Math.sin(a0)*rr*.8,24*kk*a,a0+Math.PI,j%3?P.light:P.main,{flip:true,al:a*(1-seg(t,tL*.7,tL)),halo:1.2})}
  G(GL.T11,org[0]-ux*pull+px*trem,org[1]-uy*pull+py*trem,S*eBack(Math.max(.001,seg(t,.05,tL*.6))),ang,P.accent,{flip:true})};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=z?eOut(f)*.6+f*.4:eIn(f)*.5+f*.5,hx=lerp(org[0],aim[0],e),hy=lerp(org[1],aim[1],e);
  for(let j=8;j>=1;j--){const ee=Math.max(0,e-j*.06);G(GL.T11,lerp(org[0],aim[0],ee),lerp(org[1],aim[1],ee),S*(1-j*.05),ang,j%2?P.main:P.light,{flip:true,al:.55*(1-j/9),halo:1.4})}
  for(let r=-1;r<=1;r+=2)for(let j=1;j<=4;j++)G(GL.T11,hx-ux*(S*.5+j*S*.28)+px*r*S*.2,hy-uy*(S*.5+j*S*.28)+py*r*S*.2,S*.2*(1-j*.15),ang,P.light,{flip:true,al:.7*(1-j/5),halo:1})
  G(GL.T11,hx,hy,S,ang,P.accent,{flip:true})};
 const impact=()=>{if(t<tHit)return;const shk=wobble(T,tHit,3.4*kk,50,9),al=1-c.fade;G(GL.T11,aim[0]+px*shk,aim[1]+py*shk,S*(1-c.fade*.3),ang+wobble(T,tHit,.05,44,8),P.accent,{flip:true,al});setiBurst(g,c,P,36,12,60)};
 return Object.assign(setiMeta(c),{anticipate,flight,impact})}
// ---- B · Queda: T11 gigante despenca do alto e crava
function setiB(t,sc,P){const z=st.z,g=setiGeo(sc),c=setiTimes(t,z,.9,.4,.22,.16),{tL,tHit,T}=c,{aim,kk,card}=g,S=card?(z?50:42):(z?250:200)*kk,angB=Math.PI/2,tipY=aim[1]+(card?4:10),cyEnd=tipY-S*.56,cx=aim[0],peek=card?sc.box.y+6:38,cy0=peek-S*.56,gy=aim[1]+(card?13:66),
 ring=cc=>{const n=16,vis=Math.ceil(n*cc),rx=(64-22*cc)*kk*(card?1.5:1),ry=rx*(card?.12:.26);for(let i=0;i<vis;i++){const a=i/n*Math.PI*2+t*1.6,tx=-Math.sin(a)*rx,ty=Math.cos(a)*ry;G(GL.T11,cx+Math.cos(a)*rx,gy+Math.sin(a)*ry,(18+10*cc)*kk,Math.atan2(ty,tx),i%2?P.main:P.light,{flip:true,al:.35+.65*cc,halo:1.2})}};
 const anticipate=()=>{if(t>=tL)return;const cc=seg(t,0,tL),sh=Math.sin(t*70)*2.2*cc*kk;ring(cc);G(GL.T11,cx+sh,cy0+eIO(seg(t,tL*.55,tL))*-8*kk,S,angB,P.accent,{flip:true})};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=eIn(f),cy=lerp(cy0,cyEnd,e);ring(1);for(let j=1;j<=7;j++){G(GL.T11,cx+(j%3-1)*15*kk,cy-S*.5-j*S*.28*f,34*kk*(1-j*.08),angB,j%2?P.main:P.light,{flip:true,al:.55*(1-j/8)*f,halo:1.2})}G(GL.T11,cx,cy,S,angB,P.accent,{flip:true})};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,u=seg(ft,0,.4),fade2=1-seg(T,tHit+.6,tHit+1.1),sc2=1-c.fade*.4;
  const NR=card?6:8,NQ=card?3:5;for(let r=0;r<NR;r++){const a=r*Math.PI*2/NR+.2;for(let q=1;q<=NQ;q++){const d=q*17*u*kk*(card?1.6:1);G(GL.T11,cx+Math.cos(a)*d,gy+Math.sin(a)*d*(card?.12:.28),(26-q*2)*kk,Math.cos(a)>=0?0:Math.PI,q%2?P.main:P.light,{flip:Math.cos(a)>=0,al:fade2*(1-q*.1),halo:1.2})}}
  G(GL.T11,cx,cyEnd+wobble(T,tHit,2*kk,40,8),S*sc2,angB+wobble(T,tHit,.07,38,7),P.accent,{flip:true,al:1-c.fade});
  if(z){const r2=seg(ft,.1,.5);if(r2>0&&r2<1)for(let j=0;j<18;j++){const a=j/18*Math.PI*2;G(GL.T11,cx+Math.cos(a)*(20+r2*90)*kk,gy+Math.sin(a)*(8+r2*26)*kk*(card?.5:1),24*kk*(1-r2),a,GOLD,{al:1-r2,halo:1.2})}}};
 return Object.assign(setiMeta(c),{anticipate,flight,impact})}
// ---- C · Mosaico: a flecha é uma figura montada por poucos T11 grandes (cada um é um traço do contorno)
const MOS=[[-72,0,0,34,1],[-42,0,0,34,1],[-12,0,0,34,1],[18,0,0,34,1],[46,0,0,32,0],[45,13,-37,38,0],[45,-13,37,38,0],[36,7,-37,26,0],[36,-7,37,26,0],[28,0,90,46,0],[-92,9,-45,26,2],[-92,-9,45,26,2]];
function setiC(t,sc,P){const z=st.z,g=setiGeo(sc),c=setiTimes(t,z,1.0,.5,.45,.2),{tL,tHit,T}=c,{ux,uy,ang,aim,org,px,py,kk}=g,M=(g.card?.62:1)*(z?1.15:1),rnd=i=>{const v=Math.sin(i*12.9898+1.3)*43758.5453;return v-Math.floor(v)};
 const colOf=k=>k===0?P.accent:(k===1?P.main:P.light),wp=(hx,hy,lx,ly)=>[hx+ux*lx*M+px*ly*M,hy+uy*lx*M+py*ly*M],D2R=Math.PI/180;
 const anticipate=()=>{if(t>=tL)return;const pull=14*kk*eIO(seg(t,tL*.55,tL));MOS.forEach(([lx,ly,dr,sz,k],i)=>{const d0=i*.06,a=seg(t,d0,d0+.45),e=eOut(a),r0=((g.card?40:90)+rnd(i)*(g.card?30:60))*kk,a0=rnd(i+9)*6.28,sx=org[0]+Math.cos(a0)*r0,sy=org[1]+Math.sin(a0)*r0*(g.card?1:.4),[tx,ty]=wp(org[0]-ux*pull,org[1]-uy*pull,lx,ly),spin=(1-e)*(rnd(i+3)*8-4);
   if(a>0)G(GL.T11,lerp(sx,tx,e),lerp(sy,ty,e),sz*M*(.4+.6*e),ang+dr*D2R*e+spin,colOf(k),{flip:true,al:a})})};
 const flight=()=>{if(t<tL||(T>=tHit&&t>=tHit))return;const f=seg(T,tL,tHit),e=z?eOut(f)*.6+f*.4:eIn(f)*.5+f*.5,hx=lerp(org[0],aim[0],e),hy=lerp(org[1],aim[1],e),st2=1+Math.sin(f*Math.PI)*.6;
  MOS.forEach(([lx,ly,dr,sz,k])=>{const[x,y]=wp(hx,hy,k===0?lx:(lx-30)*st2+30,ly);G(GL.T11,x,y,sz*M,ang+dr*D2R,colOf(k),{flip:true})})};
 const impact=()=>{if(t<tHit)return;const ft=T-tHit,shk=wobble(T,tHit,3*kk,50,9),al=1-c.fade;
  MOS.forEach(([lx,ly,dr,sz,k],i)=>{const[x,y]=wp(aim[0]+ux*shk,aim[1]+uy*shk,lx-40,ly);if(k===0){G(GL.T11,x,y,sz*M*(1-c.fade*.3),ang+dr*D2R,colOf(k),{flip:true,al})}
   else{const u=seg(ft,.1+i*.03,.6+i*.03),dir=ang+Math.PI+(rnd(i)-.5)*3.4,dd=u*(45+rnd(i+5)*50)*kk;G(GL.T11,x+Math.cos(dir)*dd,y+Math.sin(dir)*dd*(g.card?.4:1)+(g.card?0:80*u*u*kk),sz*M*(1-u*.4),ang+dr*D2R+u*(rnd(i+2)*6-3),colOf(k),{flip:true,al:1-u})}});
  setiBurst(g,c,P,26,10,52)};
 return Object.assign(setiMeta(c),{anticipate,flight,impact})}
function renderSeti(t,sc,P){return[setiA,setiB,setiC][st.opt||0](t,sc,P)}
