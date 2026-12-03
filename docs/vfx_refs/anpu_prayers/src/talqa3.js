// ======================= TALQA KORA (3 opções) =======================
function tqSpear(x,y,d,size,col,al){const L=Math.hypot(d[0],d[1])||1,dx=d[0]/L,dy=d[1]/L;G(GL.T22,x-dx*.34*size,y-dy*.34*size,size,Math.atan2(-dx,dy),col,{al:al==null?1:al})}
function tqPlan(sc,P,wave){const k=sc.k,card=sc.ally,aim=sc.aim,o=sc.origin,opt=st.opt||0,L=[];
 const mk=(E,dir,dist,dl,fd,big,col,sp)=>{let S,d;if(card){S=[o[0]+(sp||0),o[1]];d=unit(S,E);d=[d[0],d[1]]}else{const n=Math.hypot(dir[0],dir[1]);d=[dir[0]/n,dir[1]/n];S=[E[0]-d[0]*dist,E[1]-d[1]*dist]}L.push({E,S,d,dl,fd,big,col})};
 if(opt===0){ // A · Chuva: salva de pontas cai em varredura; no reforço, sobe por baixo
  if(!wave){const w=card?30:26;for(let i=0;i<7;i++)mk([aim[0]+(i-3)*w,aim[1]+(i%2?8:-4)*k],[-(i-3)*.07,1],78*k,i*.045,.13,1,i%2?P.light:P.main,(i-3)*9)}
  else{const w=card?30:26;for(let i=0;i<6;i++)mk([aim[0]+(i-2.5)*w,aim[1]+(i%2?-6:6)*k],[(i-2.5)*.06,-1],78*k,i*.04,.13,1.18,i%2?P.main:P.light,(i-2.5)*9)}}
 else if(opt===1){ // B · Brotam do chão: leque varre e a lança central fecha; no reforço, três descem
  if(!wave){const A=[-.9,-.45,0,.45,.9],dl=[0,.05,.2,.1,.15];for(let i=0;i<5;i++)mk([aim[0]+Math.sin(A[i])*(card?70:64)*k*1.6,aim[1]-Math.cos(A[i])*10*k+8*k],[Math.sin(A[i]),-Math.cos(A[i])],72*k,dl[i],.12,i===2?1.3:1,i%2?P.light:P.main,(i-2)*10)}
  else{for(let i=0;i<3;i++)mk([aim[0]+(i-1)*(card?44:40)*k*1.4,aim[1]-2*k],[(1-i)*.25,1],72*k,i*.05,.12,1.2,i%2?P.main:P.light,(i-1)*10)}}
 else{ // C · Lanceiro: três lanças paralelas atiradas do conjurador; no reforço, quatro
  const d=unit(o,aim),px=-d[1],py=d[0],lat=wave?[-27,-9,9,27]:[-18,0,18],dl=wave?[.03,0,.06,.09]:[.04,0,.08];
  for(let i=0;i<lat.length;i++){const E=[aim[0]+px*lat[i]*k,aim[1]+py*lat[i]*k];L.push({E,S:[o[0]+px*lat[i]*k,o[1]+py*lat[i]*k],d:[d[0],d[1]],dl:dl[i],fd:.22,big:wave?1.3:1.15,col:(i+wave)%2?P.light:P.main})}}
 return L}
function renderTalqa(t,sc,P){
 const k=sc.k,tS=.45,opt=st.opt||0,fd1=opt===2?.22:.13,tHit=tS+fd1,T=te(t,tHit),sz=66*k,aim=sc.aim,t2=tS+.5;
 const w1=tqPlan(sc,P,0),w2=st.rep?tqPlan(sc,P,1):[];
 const draw=(L,t0,travel)=>{L.forEach(s=>{const ts=t0+s.dl,f=eIn(seg(T,ts,ts+s.fd));const size=sz*s.big,dir=s.d,E=s.E,S=s.S;if(T<ts){if(travel){const g=t0===tS?(T>=tS?1:0):eOut(seg(T,t0-.2,t0-.05));if(g>0)tqSpear(S[0],S[1],dir,size*g,s.col,1)}return}
  if(travel){if(f>=1)return;const tp=[lerp(S[0],E[0],f),lerp(S[1],E[1],f)];for(let j=3;j>=1;j--){const ff=Math.max(0,f-j*.14);tqSpear(lerp(S[0],E[0],ff),lerp(S[1],E[1],ff),dir,size*(1-j*.1),s.col,.5-j*.12)}tqSpear(tp[0],tp[1],dir,size,s.col,1);return}
  if(f<1)return;const sl=T-(ts+s.fd),out=eIn(seg(sl,.5,.8));if(out>=1)return;const wb=wobble(T,ts+s.fd,2.4*k,50,11),back=lerp(0,.45,out);
  tqSpear(E[0]+dir[0]*wb+(S[0]-E[0])*back,E[1]+dir[1]*wb+(S[1]-E[1])*back,dir,size*(1-out*.4),s.col,1-out);
  if(sl<.4){const a0=Math.atan2(dir[1],dir[0])+Math.PI;for(let q=0;q<3;q++){const a=a0+(q-1)*.9;G(GL.T22,E[0]+Math.cos(a)*sl*70*k,E[1]+Math.sin(a)*sl*70*k+60*sl*sl*k,sz*.22*(1-sl/.4),a+sl*8,q%2?P.light:P.main,{al:1-sl/.4})}}})};
 const anticipate=()=>{if(t>=tS)return;const c=eOut(seg(t,.05,tS));w1.forEach(s=>tqSpear(s.S[0],s.S[1],s.d,sz*s.big*c,s.col,1))};
 const flight=()=>{draw(w1,tS,true);if(st.rep)draw(w2,t2,true)};
 const impact=()=>{draw(w1,tS,false);if(st.rep)draw(w2,t2,false);
  if(st.rep&&T>t2+.35){const out=1-seg(T,DUR()-.35,DUR()-.1);ctx.save();ctx.globalAlpha=out;tagBox(aim[0]+(sc.ally?96:0),aim[1]-(sc.ally?20:78*k),'+15 PHYS · ATK',P.light,P.main);ctx.restore()}};
 const lg=['TALQA KORA! A volley of hieroglyph spear-points falls and impales at once!','TALQA KORA! Hieroglyph spear-points spring up from below at once!','TALQA KORA! Three hieroglyph spears are hurled at once!'][opt];
 return{tHit,anticipate,flight,impact,marks:()=>{},casterBlock:()=>{},hitT:tHit+.07,dmg:st.rep?'-15 / -15':'-15+MAK',post:T-tHit,
  log0:lg,log1:st.rep?'TALQA KORA again! 15 MAGI + MAK, then 15 PHYS + ATK on contact!':'TALQA KORA impales! 15 MAGI + MAK on contact.',top:'TALQA KORA · IMEDIATO'}
}
