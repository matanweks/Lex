// Spotter's 3D movement demos: made from Spotter/web-source/spotter.html by scripts/spotter-catalog.mjs.
// Don't edit here; change the design and run the script.
/* ---------- movement demos: a jointed figure, side view, solved with two-bone IK ---------- */
const COL={body:'#f2f2f7',leg:'#c7c7cc',arm:'#ffffff',prop:'#3a3a3c',prop2:'#48484a',steel:'#aeaeb2',cable:'#8e8e93',floor:'#2c2c2e',plate:'#3a3a3c',plateRim:'#2c2c2e',db:'#636366',path:'rgba(10,132,255,.85)',dot:'#0a84ff'};
function rr(c,x,y,w,h,r){c.beginPath();if(c.roundRect)c.roundRect(x,y,w,h,r);else c.rect(x,y,w,h);c.fill();}
function benchProps(c){c.fillStyle=COL.prop;rr(c,52,134,140,8,4);c.fillStyle=COL.prop2;rr(c,68,142,6,47,2);rr(c,170,142,6,47,2);}
function seatProps(c){c.fillStyle=COL.prop2;rr(c,134,160,8,29,2);c.fillStyle=COL.prop;rr(c,112,152,52,8,4);rr(c,118,70,9,86,4);}
function pulldownProps(c){c.fillStyle=COL.prop2;rr(c,96,6,8,183,3);rr(c,96,4,62,6,3);rr(c,136,160,8,29,2);c.fillStyle=COL.prop;rr(c,114,152,50,8,4);rr(c,170,127,26,10,5);}
function tower(x){return c=>{c.fillStyle=COL.prop2;rr(c,x,4,10,185,3);};}
function mk(base,end,o){return Object.assign({kf:[base,Object.assign({},base,end)]},o);}
const LIE={head:[70,123],sh:[90,127],hip:[160,129],hand:[92,72],ankle:[212,188]};
const SIT={head:[141,72],sh:[138,90],hip:[134,148],hand:[152,86],ankle:[184,188]};
const STAND={head:[150,28],sh:[146,46],hip:[140,102],ankle:[142,188]};
const RIG={
  bench:mk(LIE,{hand:[102,108]},{ua:22,eb:1,kb:-1,face:1,equip:'plate',props:benchProps,tempo:[[0,0,.5],[0,1,2],[1,1,.25],[1,0,1]]}),
  dbbench:mk(LIE,{hand:[102,108]},{ua:22,eb:1,kb:-1,face:1,equip:'db',props:benchProps,tempo:[[0,0,.5],[0,1,2],[1,1,.25],[1,0,1]]}),
  row:mk({head:[198,72],sh:[180,82],hip:[128,108],hand:[182,150],ankle:[150,188]},{hand:[150,114]},{eb:1,kb:-1,face:1,equip:'plate',tempo:[[0,0,.4],[0,1,1],[1,1,.4],[1,0,1.6]]}),
  ohp:mk(SIT,{hand:[141,22]},{eb:1,kb:-1,face:1,equip:'db',props:seatProps,tempo:[[0,0,.4],[0,1,1],[1,1,.3],[1,0,2]]}),
  pulldown:mk({head:[146,74],sh:[140,92],hip:[136,148],hand:[150,24],ankle:[186,188]},{hand:[151,98]},{eb:1,kb:-1,face:1,equip:'handle',pulley:[150,10],props:pulldownProps,tempo:[[0,0,.4],[0,1,1],[1,1,.4],[1,0,2]]}),
  pushdown:mk(Object.assign({hand:[171,62]},STAND),{hand:[156,114]},{eb:1,kb:-1,face:1,equip:'handle',pulley:[206,10],props:tower(212),tempo:[[0,0,.3],[0,1,.9],[1,1,.4],[1,0,1.5]]}),
  face:mk(Object.assign({hand:[196,50]},STAND),{hand:[166,34]},{ua:20,eb:-1,kb:-1,face:1,equip:'handle',pulley:[262,44],props:tower(268),tempo:[[0,0,.3],[0,1,1],[1,1,.6],[1,0,1.5]]}),
  squat:mk({head:[150,28],sh:[146,46],hip:[140,102],hand:[138,51],ankle:[142,188]},{head:[162,93],sh:[147,111],hip:[118,146],hand:[139,101]},{ua:22,eb:-1,kb:-1,face:1,equip:'plate',tempo:[[0,0,.5],[0,1,2],[1,1,.2],[1,0,1]]}),
  deadlift:mk({head:[179,101],sh:[157,113],hip:[118,134],hand:[152,174],ankle:[137,188]},{head:[139,33],sh:[139,57],hip:[140,102],hand:[152,117]},{eb:1,kb:-1,face:1,equip:'plate',tempo:[[0,0,.6],[0,1,1.2],[1,1,.5],[1,0,1.8]]}),
  rdl:mk({head:[142,34],sh:[140,58],hip:[139,103],hand:[150,116],ankle:[139,188]},{head:[182,88],sh:[160,95],hip:[116,110],hand:[150,156]},{eb:1,kb:-1,face:1,equip:'plate',tempo:[[0,0,.4],[0,1,3],[1,1,.3],[1,0,1]]})
};
function ik(a,c,l1,l2,bend){
  let dx=c[0]-a[0],dy=c[1]-a[1],d=Math.hypot(dx,dy);const mx=l1+l2-.5;
  if(d>mx){const f=mx/d;dx*=f;dy*=f;d=mx;} if(d<.001)d=.001;
  const cosA=Math.max(-1,Math.min(1,(l1*l1+d*d-l2*l2)/(2*l1*d)));
  const ang=Math.atan2(dy,dx)+bend*Math.acos(cosA);
  return {j:[a[0]+l1*Math.cos(ang),a[1]+l1*Math.sin(ang)],e:[a[0]+dx,a[1]+dy]};
}
function kAt(r,t){
  const tot=r.tempo.reduce((s,x)=>s+x[2],0);let tt=((t%tot)+tot)%tot;
  for(const [f,to,d] of r.tempo){ if(tt<=d){const u=d?tt/d:1;return f+(to-f)*(1-Math.cos(Math.PI*u))/2;} tt-=d; }
  return 0;
}
function pose(r,k){const a=r.kf[0],b=r.kf[1],P={};for(const n of ['head','sh','hip','hand','ankle'])P[n]=[a[n][0]+(b[n][0]-a[n][0])*k,a[n][1]+(b[n][1]-a[n][1])*k];return P;}
function ln(c,p,q){c.beginPath();c.moveTo(p[0],p[1]);c.lineTo(q[0],q[1]);c.stroke();}
function pl(c,pts){c.beginPath();c.moveTo(pts[0][0],pts[0][1]);for(let i=1;i<pts.length;i++)c.lineTo(pts[i][0],pts[i][1]);c.stroke();}
function dot(c,p,r){c.beginPath();c.arc(p[0],p[1],r,0,Math.PI*2);c.fill();}
const ALIAS2D={bike:'squat',invrow:'row',pike:'bench',diapush:'bench',superman:'row',bridge:'rdl',bwlunge:'squat',bwcalf:'squat',fsquat:'squat',goblet:'squat',bwsquat:'squat',lunge:'squat',lungebar:'squat',legpress:'squat',legext:'squat',legcurl:'squat',abduct:'squat',adduct:'squat',calf:'squat',hipthrust:'rdl',kbswing:'rdl',curl:'pushdown',hammer:'pushdown',bcurl:'pushdown',ccurl:'pushdown',lateral:'face',front:'face',reardelt:'row',uprow:'row',fly:'dbbench',incline:'bench',incdb:'dbbench',press:'ohp',pullup:'pulldown',chinup:'pulldown',pushup:'bench',plank:'bench',dip:'pushdown',crunch:'row',legraise:'pulldown',shrug:'deadlift',dbshrug:'deadlift',ohext:'ohp',dbrow:'row',crow:'face'};
function drawRig(cv,key,t,showPath){
  const r=RIG[key]||RIG[ALIAS2D[key]];if(!r)return;const c=cv.getContext('2d');const W=cv.width,H=cv.height;if(!W||!H)return;
  const s=Math.min(W/320,H/200),ox=(W-320*s)/2,oy=(H-200*s)/2;
  c.setTransform(1,0,0,1,0,0);
  const g=c.createLinearGradient(0,0,0,H);g.addColorStop(0,'#232326');g.addColorStop(1,'#121214');c.fillStyle=g;c.fillRect(0,0,W,H);
  c.setTransform(s,0,0,s,ox,oy);c.lineCap='round';c.lineJoin='round';
  c.strokeStyle=COL.floor;c.lineWidth=2;ln(c,[-300,190],[620,190]);
  if(r.props)r.props(c);
  const k=kAt(r,t),P=pose(r,k);
  const ua=r.ua||36,arm=ik(P.sh,P.hand,ua,34,r.eb),leg=ik(P.hip,P.ankle,46,44,r.kb),hand=arm.e;
  if(showPath){c.save();c.setLineDash([3,4]);c.strokeStyle=COL.path;c.lineWidth=2;c.beginPath();
    for(let i=0;i<=24;i++){const q=pose(r,i/24),h=ik(q.sh,q.hand,ua,34,r.eb).e;if(i)c.lineTo(h[0],h[1]);else c.moveTo(h[0],h[1]);}c.stroke();c.restore();}
  if(r.pulley){c.strokeStyle=COL.cable;c.lineWidth=1.5;ln(c,hand,r.pulley);c.fillStyle=COL.steel;dot(c,r.pulley,5);}
  if(r.equip==='plate'){c.fillStyle=COL.plate;dot(c,hand,20);c.strokeStyle=COL.plateRim;c.lineWidth=3;c.beginPath();c.arc(hand[0],hand[1],14,0,Math.PI*2);c.stroke();c.fillStyle=COL.steel;dot(c,hand,4);}
  c.strokeStyle=COL.leg;c.lineWidth=11;pl(c,[P.hip,leg.j,leg.e]);c.lineWidth=8;ln(c,leg.e,[leg.e[0]+11*r.face,leg.e[1]]);
  c.strokeStyle=COL.body;c.lineWidth=17;ln(c,P.hip,P.sh);c.lineWidth=8;ln(c,P.sh,P.head);c.fillStyle=COL.body;dot(c,P.head,10.5);
  c.strokeStyle=COL.arm;c.lineWidth=9.5;pl(c,[P.sh,arm.j,hand]);
  if(r.equip==='db'){c.fillStyle=COL.db;dot(c,hand,8.5);c.fillStyle=COL.steel;dot(c,hand,3);}
  if(r.equip==='handle'){c.fillStyle=COL.steel;dot(c,hand,4.5);}
  if(showPath){c.fillStyle=COL.dot;dot(c,hand,3);}
}

/* ---------- 3D movement demos (three.js): a proportioned figure solved with two-bone IK, on real-size equipment ---------- */
const G3=(function(){
  const T=window.THREE;if(!T)return null;
  if(T.ColorManagement)T.ColorManagement.legacyMode=false;
  let R;try{R=new T.WebGLRenderer({antialias:true,powerPreference:'high-performance'});}catch(e){return null;}
  if(!R||!R.getContext())return null;
  R.setPixelRatio(Math.min(2,window.devicePixelRatio||1));
  R.outputEncoding=T.sRGBEncoding;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=1.0;
  R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
  const CV=R.domElement;CV.style.cssText='position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none';
  const scene=new T.Scene(),BG=0x161618;scene.background=new T.Color(BG);scene.fog=new T.Fog(BG,4.6,10);
  const cam=new T.PerspectiveCamera(30,1.6,0.1,40);
  const V=(x,y,z)=>new T.Vector3(x,y,z),Y=V(0,1,0),lerp=(a,b,k)=>a+(b-a)*k;
  const LV=(a,b,k)=>V(lerp(a[0],b[0],k),lerp(a[1],b[1],k),lerp(a[2],b[2],k));

  /* studio: soft reflections, key light with soft shadows, cool rim, rubber floor with tile seams */
  const pm=new T.PMREMGenerator(R),env=new T.Scene();env.background=new T.Color(0x0b0b0d);
  const eb=(w,h,d,c,p)=>{const m=new T.Mesh(new T.BoxGeometry(w,h,d),new T.MeshBasicMaterial({color:c}));m.position.set(p[0],p[1],p[2]);env.add(m);};
  eb(6,.2,3,0xffffff,[0,5,0]);eb(.2,3,3,0x9db8ff,[-5,2,0]);eb(.2,3,3,0xffe2c4,[5,2,1]);eb(4,2,.2,0x5a5a5a,[0,1.5,-5]);
  scene.environment=pm.fromScene(env,.04).texture;
  const hemi=new T.HemisphereLight(0xeef0f6,0x101012,.38);scene.add(hemi);
  const key=new T.DirectionalLight(0xfff8f0,1.9);key.castShadow=true;key.shadow.mapSize.set(1024,1024);
  Object.assign(key.shadow.camera,{left:-1.8,right:1.8,top:1.8,bottom:-1.8,near:.5,far:12});key.shadow.bias=-.0004;key.shadow.normalBias=.02;key.shadow.radius=4;
  scene.add(key,key.target);
  const rim=new T.DirectionalLight(0x9fc0ff,1.25);rim.position.set(-3,2.6,-3);scene.add(rim);
  const fill=new T.DirectionalLight(0xffe8d6,.28);fill.position.set(-2,1,3);scene.add(fill);
  const floor=new T.Mesh(new T.CircleGeometry(9,64),new T.MeshStandardMaterial({color:0x2a2a2e,roughness:.95,envMapIntensity:.15}));floor.rotation.x=-Math.PI/2;floor.receiveShadow=true;scene.add(floor);
  let grid=new T.GridHelper(9,9,0x3a3a40,0x3a3a40);grid.position.y=.001;grid.material.transparent=true;grid.material.opacity=.45;scene.add(grid);

  const std=(c,r,m)=>new T.MeshStandardMaterial({color:c,roughness:r,metalness:m||0,envMapIntensity:m?1:.35});
  const M={skin:std(0xc9cad0,.5),shirt:std(0x3b3c42,.88),shorts:std(0x17171a,.85),sock:std(0xe6e6ea,.9),shoe:std(0x2b2b30,.55),sole:std(0xe8e8ec,.7),
    steel:std(0xd0d0d6,.26,1),frame:std(0x55565c,.38,.7),pad:std(0x141416,.55),rubber:std(0x1b1b1d,.78),grip:std(0x0f0f11,.95),stack:std(0x46464c,.45,.75),cable:std(0x0c0c0e,.5),rope:std(0x232327,.95),
    path:new T.MeshBasicMaterial({color:0x0071e3,transparent:true,opacity:.9,fog:false})};
  const PM={25:std(0x232325,.62),20:std(0x2a2a2d,.62),15:std(0x313134,.62),10:std(0x38383b,.62),5:std(0x45454a,.6),2.5:std(0x45454a,.6),1.25:std(0xc8c8cc,.3,1)};
  const sh=m=>{m.traverse(o=>{if(o.isMesh){o.castShadow=true;o.receiveShadow=true;}});return m;};
  const cyl=(r1,r2,h,mat,s)=>sh(new T.Mesh(new T.CylinderGeometry(r1,r2,h,s||32),mat));
  const bx=(w,h,d,mat,p,rx)=>{const m=sh(new T.Mesh(new T.BoxGeometry(w,h,d),mat));if(p)m.position.set(p[0],p[1],p[2]);if(rx)m.rotation.x=rx;return m;};
  const alongX=m=>{m.rotation.z=Math.PI/2;return m;};
  function lathe(prof,mat,seg){const c=new T.SplineCurve(prof.map(p=>new T.Vector2(p[1],p[0])));const pts=c.getPoints(36);
    pts.unshift(new T.Vector2(0,pts[0].y));pts.push(new T.Vector2(0,pts[pts.length-1].y));return sh(new T.Mesh(new T.LatheGeometry(pts,seg||28),mat));}
  function limb(prof,mat){const g=new T.Group();g.add(lathe(prof,mat,24));scene.add(g);return g;}
  function place(o,A,B){const d=new T.Vector3().subVectors(B,A),L=d.length()||1e-4;o.position.copy(A);o.quaternion.setFromUnitVectors(Y,d.divideScalar(L));o.scale.set(1,L,1);}
  function ball(r,mat,s){const m=sh(new T.Mesh(new T.SphereGeometry(r,24,16),mat));if(s)m.scale.set(s[0],s[1],s[2]);scene.add(m);return m;}
  function ik3(a,t,l1,l2,pole){const d=new T.Vector3().subVectors(t,a);let L=d.length();const dir=d.clone().divideScalar(L||1);
    L=Math.min(L,l1+l2-.002);L=Math.max(L,Math.abs(l1-l2)+.002);const x=(l1*l1-l2*l2+L*L)/(2*L),h=Math.sqrt(Math.max(0,l1*l1-x*x));
    const p=pole.clone().addScaledVector(dir,-pole.dot(dir)).normalize();return {j:a.clone().addScaledVector(dir,x).addScaledVector(p,h),e:a.clone().addScaledVector(dir,L)};}

  /* the figure */
  const B={};
  B.torso=new T.Group();B.torsoMesh=lathe([[-.16,.06],[-.1,.14],[0,.165],[.15,.165],[.35,.142],[.6,.162],[.8,.178],[.9,.15],[.97,.09],[1,.055]],M.shirt,36);B.torso.add(B.torsoMesh);scene.add(B.torso);
  B.hips=new T.Group();const hm=sh(new T.Mesh(new T.SphereGeometry(1,28,18),M.shorts));hm.scale.set(.174,.13,.114);B.hips.add(hm);scene.add(B.hips);
  B.neck=limb([[0,.05],[1,.046]],M.skin);
  B.head=new T.Group();const hd=sh(new T.Mesh(new T.SphereGeometry(.1,32,24),M.skin));hd.scale.set(.9,1.1,1);B.head.add(hd);
  const nose=sh(new T.Mesh(new T.SphereGeometry(.018,12,10),M.skin));nose.scale.set(.6,1,.8);nose.position.set(0,-.01,.097);B.head.add(nose);scene.add(B.head);
  const UA=[[0,.05],[.15,.056],[.45,.052],[.75,.044],[1,.038]],FA=[[0,.04],[.2,.044],[.55,.037],[.85,.029],[1,.026]];
  const TH=[[0,.082],[.2,.084],[.55,.072],[.85,.058],[1,.052]],SN=[[0,.05],[.25,.055],[.5,.048],[.8,.036],[1,.032]];
  for(const s of ['R','L']){
    B['ua'+s]=limb(UA,M.skin);B['sl'+s]=limb([[0,.063],[.2,.065],[.36,.061]],M.shirt);B['fa'+s]=limb(FA,M.skin);
    B['th'+s]=limb(TH,M.skin);B['so'+s]=limb([[0,.092],[.3,.093],[.5,.087]],M.shorts);B['sn'+s]=limb(SN,M.skin);B['sk'+s]=limb([[.8,.039],[1,.036]],M.sock);
    B['jsh'+s]=ball(.058,M.skin);B['jel'+s]=ball(.04,M.skin);B['jwr'+s]=ball(.028,M.skin);B['jkn'+s]=ball(.052,M.skin);B['jan'+s]=ball(.036,M.sock);
    B['hand'+s]=new T.Group();const hn=sh(new T.Mesh(new T.SphereGeometry(1,20,14),M.skin));hn.scale.set(.042,.058,.032);B['hand'+s].add(hn);scene.add(B['hand'+s]);
    const shoe=new T.Group();const up=sh(new T.Mesh(new T.SphereGeometry(1,24,16),M.shoe));up.scale.set(.052,.05,.13);up.position.set(0,.048,.055);
    const so=bx(.1,.022,.28,M.sole,[0,.011,.055]);shoe.add(up,so);B['shoe'+s]=shoe;scene.add(shoe);
  }
  function setBody(P){
    const y=new T.Vector3().subVectors(P.neck,P.pelvis),L=y.length();y.divideScalar(L);
    const z=P.fwd.clone().addScaledVector(y,-P.fwd.dot(y)).normalize(),x=new T.Vector3().crossVectors(y,z);
    const q=new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z));
    B.torso.position.copy(P.pelvis);B.torso.quaternion.copy(q);B.torsoMesh.scale.set(1,L,.62);
    B.hips.position.copy(P.pelvis).addScaledVector(y,-.03);B.hips.quaternion.copy(q);
    for(const sg of [1,-1]){const s=sg>0?'R':'L';
      const shp=P.neck.clone().addScaledVector(y,-.055+(P.shrug||0)).addScaledVector(x,.19*((P['hand'+s].x-P.neck.x)*x.x>=0?1:-1)).addScaledVector(z,-.01);
      const hp=P.pelvis.clone().addScaledVector(x,.095*((P['foot'+s].x-P.pelvis.x)*x.x>=0?1:-1)).addScaledVector(y,-.02);
      let el,grip;if(P['elbow'+s]){el=P['elbow'+s];grip=P['hand'+s];}else{const r=ik3(shp,P['hand'+s],.29,.32,P['epole'+s]);el=r.j;grip=r.e;}
      const fd=new T.Vector3().subVectors(grip,el).normalize(),wr=el.clone().addScaledVector(fd,.27);
      place(B['ua'+s],shp,el);place(B['sl'+s],shp,el);place(B['fa'+s],el,wr);
      B['jsh'+s].position.copy(shp);B['jel'+s].position.copy(el);B['jwr'+s].position.copy(wr);
      B['hand'+s].position.copy(wr).addScaledVector(fd,.045);B['hand'+s].quaternion.setFromUnitVectors(Y,fd);
      const lr=ik3(hp,P['foot'+s],.44,.43,P['kpole'+s]);
      place(B['th'+s],hp,lr.j);place(B['so'+s],hp,lr.j);place(B['sn'+s],lr.j,lr.e);place(B['sk'+s],lr.j,lr.e);
      B['jkn'+s].position.copy(lr.j);B['jan'+s].position.copy(lr.e);
      const pt=P['pitch'+s]!=null?P['pitch'+s]:(P.pitch||0),so=B['shoe'+s];so.rotation.set(pt,Math.atan2(P.footDir.x,P.footDir.z)+sg*(P.toe||.12),0,'YXZ');so.position.copy(lr.e).sub(V(0,.085,0).applyEuler(so.rotation));
    }
    const nt=P.neck.clone().addScaledVector(y,.085).addScaledVector(z,.01);
    place(B.neck,P.neck.clone().addScaledVector(y,-.03),nt);
    B.head.position.copy(nt).addScaledVector(y,.095).addScaledVector(z,.015);B.head.quaternion.copy(q);
  }

  /* equipment */
  const PL={25:[.225,.054],20:[.225,.046],15:[.225,.038],10:[.225,.03],5:[.115,.026],2.5:[.095,.019],1.25:[.08,.016]},pg={};
  function ring(r0,r1,h,c){return [[r0,-h],[r1-c,-h],[r1,-h+c],[r1,h-c],[r1-c,h],[r0,h],[r0,-h]].map(p=>new T.Vector2(p[0],p[1]));}
  function plate(kg){const [R0,W]=PL[kg];if(!pg[kg])pg[kg]=new T.LatheGeometry(ring(.026,R0,W/2,Math.min(.008,W*.18)),56);
    const g=new T.Group();g.add(sh(new T.Mesh(pg[kg],PM[kg])));if(R0>.2)g.add(sh(new T.Mesh(new T.LatheGeometry(ring(.026,.055,W/2+.004,.002),32),M.steel)));g.rotation.z=Math.PI/2;return g;}
  function barbell(){const g=new T.Group();g.add(alongX(cyl(.014,.014,1.31,M.steel,20)));
    for(const s of [1,-1]){const c=alongX(cyl(.026,.026,.03,M.steel));c.position.x=s*.67;const sl=alongX(cyl(.025,.025,.415,M.steel));sl.position.x=s*.8925;g.add(c,sl);}
    g.userData.pl=new T.Group();g.add(g.userData.pl);scene.add(g);return g;}
  function loadPlates(g,w){if(g.userData.w===w)return;g.userData.w=w;const P=g.userData.pl;while(P.children.length)P.remove(P.children[0]);
    let side=Math.max(0,(w-20)/2);const list=[];for(const kg of [25,20,15,10,5,2.5,1.25]){while(side>=kg-1e-9){list.push(kg);side-=kg;}}
    for(const s of [1,-1]){let x=.687;for(const kg of list){const W=PL[kg][1],p=plate(kg);p.position.x=s*(x+W/2);P.add(p);x+=W+.002;}
      if(list.length){const cl=alongX(cyl(.036,.036,.03,M.steel));cl.position.x=s*(x+.015);P.add(cl);}}}
  function dumbbell(){const g=new T.Group();g.add(alongX(cyl(.016,.016,.14,M.steel,16)));
    for(const s of [1,-1]){const h=alongX(cyl(.062,.062,.075,M.rubber,6));h.position.x=s*.1075;const c=alongX(cyl(.02,.02,.078,M.steel,16));c.position.x=s*.1075;g.add(h,c);}scene.add(g);return g;}
  function latbar(){const g=new T.Group();g.add(alongX(cyl(.013,.013,1.1,M.steel,16)));
    for(const s of [1,-1]){const gr=alongX(cyl(.019,.019,.2,M.grip,16));gr.position.x=s*.44;g.add(gr);
      const d=V(s*Math.cos(.44),-Math.sin(.44),0),e=cyl(.013,.013,.12,M.steel,16);e.quaternion.setFromUnitVectors(Y,d);e.position.set(s*.55,0,0).addScaledVector(d,.06);g.add(e);}
    const sw=cyl(.02,.02,.05,M.steel,16);sw.position.y=.03;g.add(sw);scene.add(g);return g;}
  function cablebar(){const g=new T.Group();g.add(alongX(cyl(.013,.013,.44,M.steel,16)));for(const s of [1,-1]){const gr=alongX(cyl(.017,.017,.12,M.grip,16));gr.position.x=s*.15;g.add(gr);}
    const sw=cyl(.02,.02,.05,M.steel,16);sw.position.y=.03;g.add(sw);scene.add(g);return g;}
  const cgeo=new T.CylinderGeometry(.0045,.0045,1,8);cgeo.translate(0,.5,0);
  const rgeo=new T.CylinderGeometry(.012,.012,1,10);rgeo.translate(0,.5,0);
  const cable=sh(new T.Mesh(cgeo,M.cable));scene.add(cable);
  const ropeR=sh(new T.Mesh(rgeo,M.rope)),ropeL=sh(new T.Mesh(rgeo,M.rope));scene.add(ropeR,ropeL);
  const knobR=ball(.022,M.rope),knobL=ball(.022,M.rope),clip=ball(.016,M.steel);
  function pulley(p){const g=new T.Group();const w=alongX(cyl(.055,.055,.028,M.frame,32));const c=alongX(cyl(.016,.016,.034,M.steel,16));g.add(w,c);g.position.set(p[0],p[1],p[2]);return g;}
  function stack(z){const g=new T.Group();g.add(bx(.26,.5,.11,M.stack,[0,.3,z]));for(const s of [1,-1])g.add(cyl(.008,.008,1.5,M.steel,8).translateX(s*.1).translateY(.8).translateZ(z));return g;}
  const flat=new T.Group();flat.add(bx(.28,.08,1.2,M.pad,[0,.41,-.15]),bx(.06,.06,1.0,M.frame,[0,.34,-.15]),bx(.05,.33,.05,M.frame,[0,.185,.32]),bx(.05,.33,.05,M.frame,[0,.185,-.62]),bx(.42,.04,.06,M.frame,[0,.02,.32]),bx(.42,.04,.06,M.frame,[0,.02,-.62]));
  const rack=new T.Group();for(const s of [1,-1])rack.add(bx(.07,1.35,.07,M.frame,[s*.58,.675,-.7]),bx(.07,.04,.6,M.frame,[s*.58,.02,-.7]),bx(.05,.05,.1,M.frame,[s*.58,.98,-.63]),bx(.05,.06,.02,M.frame,[s*.58,1.01,-.585]));
  const seat=new T.Group();seat.add(bx(.32,.08,.36,M.pad,[0,.44,.02]),bx(.3,.75,.07,M.pad,[0,.88,-.235],-.14),bx(.06,.4,.06,M.frame,[0,.2,0]),bx(.5,.04,.06,M.frame,[0,.02,0]),bx(.05,.8,.05,M.frame,[0,.55,-.3],-.14),bx(.06,.04,.7,M.frame,[0,.02,-.1]));
  const pd=new T.Group();pd.add(bx(.36,.08,.34,M.pad,[0,.44,-.02]),bx(.07,.4,.07,M.frame,[0,.2,0]),bx(.08,.04,1.0,M.frame,[0,.02,.2]),bx(.05,.05,.24,M.frame,[0,.72,.42]),
    alongX(cyl(.05,.05,.34,M.pad,24)).translateX(.72).translateZ(.3),bx(.14,2.3,.14,M.frame,[0,1.15,.62]),bx(.08,.08,.64,M.frame,[0,2.27,.31]),pulley([0,2.2,.02]),stack(.8));
  pd.children[4].position.set(0,.72,.30);
  function tower(p){const g=new T.Group();g.add(bx(.16,2.25,.16,M.frame,[0,1.125,p[2]+.18]),bx(.05,.12,.16,M.frame,[0,p[1],p[2]+.09]),pulley(p),stack(p[2]+.36),bx(.6,.03,.6,M.frame,[0,.015,p[2]+.3]));return g;}
  const PUSH=[0,2.02,.42],FACE=[0,1.62,.95],PULL=[0,2.2,.02],tPush=tower(PUSH),tFace=tower(FACE);
  const wood=new T.MeshStandardMaterial({color:0xb39a7c,roughness:.7,envMapIntensity:.35});
  const plat=new T.Group();plat.add(bx(1.0,.02,2.4,wood,[0,.01,0]),bx(.7,.02,2.4,M.rubber,[.85,.01,0]),bx(.7,.02,2.4,M.rubber,[-.85,.01,0]));
  const srack=new T.Group();for(const s of [1,-1])srack.add(bx(.07,2.0,.07,M.frame,[s*.62,1.0,-.62]),bx(.07,.04,.8,M.frame,[s*.62,.04,-.5]),bx(.05,.05,.1,M.frame,[s*.62,1.36,-.56]),bx(.05,.06,.02,M.frame,[s*.62,1.39,-.515]),bx(.05,.05,.66,M.frame,[s*.62,.55,-.3]));
  scene.add(flat,rack,seat,pd,tPush,tFace,plat,srack);
  const bar=barbell(),dbR=dumbbell(),dbL=dumbbell(),lat=latbar(),cbar=cablebar();
  /* equipment for the full exercise library */
  const incl=new T.Group();incl.add(bx(.3,.07,.38,M.pad,[0,.435,.22]),bx(.3,.07,1.0,M.pad,[0,.583,-.18],.5236),bx(.05,.4,.05,M.frame,[0,.2,.22]),bx(.05,.46,.05,M.frame,[0,.23,-.5]),bx(.45,.04,.06,M.frame,[0,.02,.22]),bx(.45,.04,.06,M.frame,[0,.02,-.5]),bx(.06,.05,.75,M.frame,[0,.05,-.14]));
  const sideb=new T.Group();sideb.add(bx(1.2,.08,.3,M.pad,[0,.39,-.56]),bx(.05,.35,.05,M.frame,[.5,.175,-.56]),bx(.05,.35,.05,M.frame,[-.5,.175,-.56]));
  const pbar=new T.Group();for(const s of [1,-1])pbar.add(bx(.07,2.45,.07,M.frame,[s*.62,1.225,0]),bx(.07,.04,1.0,M.frame,[s*.62,.02,0]));
  const pbr=alongX(cyl(.016,.016,1.3,M.steel,16));pbr.position.set(0,2.25,0);pbar.add(pbr);
  const dipst=new T.Group();for(const s of [1,-1]){const b=cyl(.02,.02,.8,M.steel,16);b.rotation.x=Math.PI/2;b.position.set(s*.25,1.25,0);dipst.add(b,bx(.05,1.25,.05,M.frame,[s*.25,.625,.35]),bx(.05,1.25,.05,M.frame,[s*.25,.625,-.35]),bx(.05,.04,.9,M.frame,[s*.25,.02,0]));}
  const lpm=new T.Group();lpm.add(bx(.42,.07,.9,M.pad,[0,.659,-.601],.698),bx(.42,.07,.36,M.pad,[0,.43,-.25],-.15),bx(.7,.05,2.2,M.frame,[0,.025,.1]),bx(.08,.4,.08,M.frame,[0,.2,-.3]),bx(.5,.05,1.3,M.frame,[0,.65,.57],-.559));
  const sled=new T.Group();sled.add(bx(.62,.6,.05,M.frame),bx(.66,.05,.08,M.steel,[0,-.3,-.02]));sled.rotation.x=-.559;
  const legm=new T.Group();legm.add(bx(.38,.08,.42,M.pad,[0,.45,.12]),bx(.38,.75,.08,M.pad,[0,.88,-.2],-.1),bx(.5,.05,.8,M.frame,[0,.025,.15]),bx(.07,.42,.07,M.frame,[0,.21,.12]),bx(.06,.5,.06,M.frame,[.26,.55,.42]),bx(.04,.04,.25,M.frame,[.3,.5,.05]),bx(.04,.04,.25,M.frame,[-.3,.5,.05]));
  const roller=alongX(cyl(.045,.045,.36,M.pad,24));
  const lgeo=new T.CylinderGeometry(.018,.018,1,10);lgeo.translate(0,.5,0);const lever=sh(new T.Mesh(lgeo,M.frame));
  const tpad=bx(.38,.06,.18,M.pad,[0,.70,.33]);
  const step=bx(.6,.12,.24,M.rubber,[0,.06,.14]);
  const tCurl=tower([0,.18,.6]),tRow=tower([0,.40,1.15]);
  const crowSt=new T.Group();crowSt.add(bx(.3,.07,1.0,M.pad,[0,.38,.15]),bx(.05,.34,.05,M.frame,[0,.17,-.25]),bx(.05,.34,.05,M.frame,[0,.17,.55]),bx(.5,.28,.04,M.frame,[0,.33,.84],.5));
  const mat=bx(.62,.012,1.8,std(0x3a3a3e,.92),[0,.006,-.1]);
  const kb=new T.Group();const kbb=sh(new T.Mesh(new T.SphereGeometry(.095,28,20),M.rubber));kbb.scale.set(1,.95,1);const kbh=sh(new T.Mesh(new T.TorusGeometry(.055,.012,10,28,Math.PI),M.frame));kbh.position.y=.075;kb.add(kbb,kbh);
  scene.add(incl,sideb,pbar,dipst,lpm,sled,legm,roller,lever,tpad,step,tCurl,tRow,crowSt,mat,kb);
  /* stationary bike (every workout starts here) and a table for inverted rows */
  const tgeo=new T.CylinderGeometry(.024,.024,1,12);tgeo.translate(0,.5,0);
  function tube(a,b,mat){const m=sh(new T.Mesh(tgeo,mat||M.frame));place(m,V(a[0],a[1],a[2]),V(b[0],b[1],b[2]));return m;}
  const BC=[0,.30,.18];
  const bikeG=new T.Group();
  bikeG.add(bx(.08,.06,1.1,M.frame,[0,.03,.06]),bx(.5,.05,.08,M.frame,[0,.025,-.48]),bx(.5,.05,.08,M.frame,[0,.025,.6]),
    tube([0,.06,-.46],BC),tube(BC,[0,.84,-.25]),tube(BC,[0,.62,.42]),tube([0,.06,.58],[0,.62,.42]),tube([0,.62,.42],[0,1.0,.33]),bx(.22,.06,.3,M.pad,[0,.88,-.27]));
  const fw=alongX(cyl(.23,.23,.06,M.frame,40));fw.position.set(0,.36,.5);const fwc=alongX(cyl(.07,.07,.07,M.steel,20));fwc.position.set(0,.36,.5);
  const hbar=alongX(cyl(.017,.017,.5,M.grip,16));hbar.position.set(0,1.02,.33);const bbx=alongX(cyl(.045,.045,.26,M.steel,20));bbx.position.set(BC[0],BC[1],BC[2]);bikeG.add(fw,fwc,hbar,bbx);
  const crankR=tube([0,0,0],[0,0,.1],M.steel),crankL=tube([0,0,0],[0,0,.1],M.steel),pedR=bx(.1,.025,.06,M.rubber),pedL=bx(.1,.025,.06,M.rubber);
  const table=new T.Group();table.add(bx(1.2,.05,.7,M.pad,[0,.765,0]));for(const sx of [1,-1])for(const sz of [1,-1])table.add(bx(.05,.74,.05,M.frame,[sx*.55,.37,sz*.3]));
  scene.add(bikeG,crankR,crankL,pedR,pedL,table);

  /* the movements: k=0 is the start of the rep, k=1 the far end */
  function legs(P,fx,fz,pole){P.footR=V(fx,.085,fz);P.footL=V(-fx,.085,fz);P.kpoleR=V(pole[0],pole[1],pole[2]);P.kpoleL=V(-pole[0],pole[1],pole[2]);P.footDir=V(0,0,1);return P;}
  function spine(pel,deg,back){const a=deg*Math.PI/180,s=back?-1:1;return {pelvis:V(pel[0],pel[1],pel[2]),neck:V(pel[0],pel[1]+.5*Math.cos(a),pel[2]+s*.5*Math.sin(a)),fwd:V(0,-s*Math.sin(a),Math.cos(a))};}
  function hang(P,bz,hx,fx,fz){const yd=P.neck.clone().sub(P.pelvis).normalize(),sm=P.neck.clone().addScaledVector(yd,-.055).addScaledVector(P.fwd,-.01);
    const dx=hx-.19,dz=sm.z-bz,by=sm.y-Math.sqrt(Math.max(.01,.603*.603-dx*dx-dz*dz));
    Object.assign(P,{handR:V(hx,by,bz),handL:V(-hx,by,bz),epoleR:V(.3,0,-1),epoleL:V(-.3,0,-1),bar:V(0,by,bz)});return legs(P,fx,fz,[.15,0,1]);}
  const LYING=()=>({pelvis:V(0,.545,.05),neck:V(0,.565,-.45),fwd:V(0,1,0)});
  const DT=[[0,0,.4],[0,1,1],[1,1,.3],[1,0,2]],DT2=[[0,0,.4],[0,1,2],[1,1,.2],[1,0,1]];
  const ss=(a,b,x)=>{const t=Math.max(0,Math.min(1,(x-a)/(b-a)));return t*t*(3-2*t);};
  const mir=v=>V(-v.x,v.y,v.z),nd=(x,y,z)=>V(x,y,z).normalize(),sd=(a,b,k)=>a.clone().lerp(b,k).normalize();
  function arms(P,h,p){P.handR=h;P.handL=mir(h);P.epoleR=p;P.epoleL=mir(p);return P;}
  function fixed(P,e,d){P.elbowR=e;P.elbowL=mir(e);P.handR=e.clone().addScaledVector(d,.32);P.handL=mir(e).addScaledVector(mir(d),.32);return P;}
  function withBar(P){P.bar=P.handR.clone().add(P.handL).multiplyScalar(.5);return P;}
  const STAND=lean=>spine([0,.96,-.02],lean==null?3:lean,false),standing=(P,fx)=>legs(P,fx||.15,0,[.15,0,1]);
  function shMid(P){const yd=P.neck.clone().sub(P.pelvis).normalize();return P.neck.clone().addScaledVector(yd,-.055).addScaledVector(P.fwd,-.01);}
  function squatP(k,mode){const r={back:[8,40],front:[4,22],goblet:[5,25],bw:[8,38]}[mode],pv=LV([0,.93,-.02],[0,.50,mode==='front'||mode==='goblet'?-.20:-.24],k),P=spine([pv.x,pv.y,pv.z],lerp(r[0],r[1],k),false);
    const yd=P.neck.clone().sub(P.pelvis).normalize();P.toe=.35;legs(P,.2,0,[.45,0,1]);
    if(mode==='front'){const b=P.neck.clone().addScaledVector(P.fwd,.09).addScaledVector(yd,-.04);P.bar=b;return arms(P,V(.24,b.y,b.z),V(.3,.1,1));}
    if(mode==='goblet'){const c=P.neck.clone().addScaledVector(yd,-.17).addScaledVector(P.fwd,.17);return arms(P,V(.06,c.y,c.z),V(.3,-1,.2));}
    const sm=shMid(P);return arms(P,V(.2,sm.y-.04,sm.z+.58),V(.3,-1,0));}
  function lungeP(k,mode){const pv=LV([0,.90,-.02],[0,.52,-.04],k),P=spine([pv.x,pv.y,pv.z],4,false);
    P.footR=V(.12,.085,.40);P.footL=V(-.12,.13,-.42);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.05,-1,.3);P.footDir=V(0,0,1);P.pitchL=.9;
    if(mode==='bw')return hips(P);
    if(mode==='bar'){const yd=P.neck.clone().sub(P.pelvis).normalize(),b=P.neck.clone().addScaledVector(P.fwd,-.075).addScaledVector(yd,-.02);P.bar=b;return arms(P,V(.45,b.y,b.z),V(.2,-.5,-1));}
    const sm=shMid(P);return arms(P,V(.24,sm.y-.59,sm.z+.02),V(.2,-.2,-1));}
  const curlP=k=>fixed(standing(STAND()),V(.2,1.12,.043),sd(nd(-.03,-.97,.24),nd(-.05,.75,.66),k));
  const inclP=()=>({pelvis:V(0,.55,.15),neck:V(0,.80,-.283),fwd:V(0,.866,.5)});
  function hangP(k,w,pole){const pv=LV([0,1.24,-.02],[0,1.56,-.05],k),P=spine([pv.x,pv.y,pv.z],lerp(0,10,k),true);
    P.footR=V(.1,pv.y-.78,pv.z-.12);P.footL=V(-.1,pv.y-.78,pv.z-.12);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.1,0,1);P.footDir=V(0,0,1);P.pitch=.6;return arms(P,V(w,2.25,0),pole);}
  function proneP(nk){const an=V(0,.1,.95),d=an.clone().sub(nk).normalize(),pel=nk.clone().addScaledVector(d,.5),s2=nk.clone().sub(pel).normalize();
    const P={pelvis:pel,neck:nk,fwd:V(0,s2.z,-s2.y)};P.footR=V(.1,.1,.95);P.footL=V(-.1,.1,.95);P.kpoleR=V(.1,-1,0);P.kpoleL=V(-.1,-1,0);P.footDir=V(0,0,-1);P.pitch=1.27;P.toe=.05;return P;}
  const SEATED=()=>spine([0,.58,-.05],6,true);
  function seatLegs(P,a,pitch){P.footR=a;P.footL=mir(a);P.kpoleR=V(0,1,.15);P.kpoleL=V(0,1,.15);P.footDir=V(0,0,1);P.pitch=pitch;return arms(P,V(.28,.50,.05),nd(.3,-1,0));}
  function abdP(k){const P=SEATED(),a=LV([.15,.30,.42],[.38,.30,.36],k);P.footR=a;P.footL=mir(a);P.kpoleR=V(.5,1,0);P.kpoleL=V(-.5,1,0);P.footDir=V(0,0,1);P.toe=.2;return arms(P,V(.30,.52,0),nd(.3,-1,0));}
  const CAM={stand:{t:[0,1.1,.1],d:3.4,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},wide:{t:[0,1.15,.1],d:3.9,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},
    lie:{t:[0,.72,-.12],d:3.4,q:[.95,.42],s:[.15,.35],f:[1.5708,.35]},hang:{t:[0,1.5,0],d:4.7,q:[.8,.1],s:[.1,.05],f:[1.5708,.06]},
    floor:{t:[0,.3,.25],d:3.1,q:[.55,.32],s:[.05,.14],f:[1.5708,.3]},seat:{t:[0,.65,.15],d:3.0,q:[.7,.2],s:[.05,.1],f:[1.5708,.12]},
    press:{t:[0,.7,.1],d:3.4,q:[.55,.2],s:[.02,.1],f:[1.5708,.15]},crow:{t:[0,.65,.4],d:3.6,q:[.6,.18],s:[.02,.08],f:[1.3,.12]},
    hip:{t:[0,.45,-.1],d:3.2,q:[.65,.25],s:[.05,.12],f:[1.5708,.2]},dip:{t:[0,1.2,0],d:3.9,q:[.8,.12],s:[.1,.06],f:[1.5708,.08]}};
  const MORE={
    fsquat:{cam:CAM.wide,show:[plat,srack,bar],eq:'bar',tempo:DT2,pose:k=>squatP(k,'front')},
    goblet:{cam:CAM.stand,show:[plat,dbR],eq:'db1v',tempo:DT2,pose:k=>squatP(k,'goblet')},
    bwsquat:{cam:CAM.stand,show:[plat],eq:'none',tempo:DT2,pose:k=>squatP(k,'bw')},
    lunge:{cam:CAM.stand,show:[dbR,dbL],eq:'dbn',tempo:DT2,pose:k=>lungeP(k,'db')},
    lungebar:{cam:CAM.wide,show:[bar],eq:'bar',tempo:DT2,pose:k=>lungeP(k,'bar')},
    legpress:{cam:CAM.press,show:[lpm,sled],eq:'sled',tempo:DT2,pose(k){const P=spine([0,.55,-.3],50,true),a=LV([.18,.95,.45],[.18,.78,.18],k);
      P.footR=a;P.footL=mir(a);P.kpoleR=V(.3,1,0);P.kpoleL=V(-.3,1,0);P.footDir=V(0,0,1);P.pitch=-2.13;P.toe=.15;P.sled=V(0,a.y,a.z).addScaledVector(V(0,.53,.85),.1);return arms(P,V(.3,.5,-.2),nd(.3,-1,0));}},
    legext:{cam:CAM.seat,show:[legm,roller,lever],eq:'roller',axis:[.24,.55,.42],tempo:[[0,0,.3],[0,1,1],[1,1,.5],[1,0,2]],pose(k){const a=LV([.12,.13,.47],[.12,.58,.82],k),P=seatLegs(SEATED(),a,lerp(0,-1.5,k));
      P.roller=V(0,a.y,a.z).add(LV([0,0,.07],[0,.07,0],k));return P;}},
    legcurl:{cam:CAM.seat,show:[legm,roller,lever,tpad],eq:'roller',axis:[.24,.55,.42],tempo:[[0,0,.3],[0,1,1],[1,1,.5],[1,0,2]],pose(k){const a=LV([.12,.55,.80],[.12,.22,.33],k),P=seatLegs(SEATED(),a,lerp(-1.5,-.2,k));
      P.roller=V(0,a.y,a.z).add(LV([0,-.07,0],[0,-.02,-.07],k));return P;}},
    abduct:{cam:CAM.seat,show:[legm],eq:'none',pose:abdP},
    adduct:{cam:CAM.seat,show:[legm],eq:'none',pose:k=>abdP(1-k)},
    calf:{cam:CAM.stand,show:[step,dbR,dbL],eq:'dbn',tempo:[[0,0,.3],[0,1,1],[1,1,.6],[1,0,2]],pose(k){const th=lerp(-.25,.45,k),off=V(0,.085*Math.cos(th)+.13*Math.sin(th),.085*Math.sin(th)-.13*Math.cos(th));
      const aR=V(.12,.12,.12).add(off),P=spine([0,.96+(aR.y-.085),aR.z-.02],2,false);P.footR=aR;P.footL=mir(aR);P.kpoleR=V(.15,0,1);P.kpoleL=V(-.15,0,1);P.footDir=V(0,0,1);P.pitch=th;P.toe=.08;P.track=aR;
      const sm=shMid(P);return arms(P,V(.24,sm.y-.59,sm.z+.02),nd(.2,-.2,-1));}},
    hipthrust:{cam:CAM.hip,show:[sideb,bar],eq:'bar',tempo:[[0,0,.4],[0,1,1],[1,1,.6],[1,0,2]],pose(k){const pel=LV([0,.25,-.05],[0,.56,.05],k),nk=V(0,.52,-.45),yd=nk.clone().sub(pel).normalize(),P={pelvis:pel,neck:nk,fwd:V(0,-yd.z,yd.y)};
      const b=pel.clone().addScaledVector(P.fwd,.13);P.bar=b;legs(P,.2,.45,[.35,1,.4]);return arms(P,V(.35,b.y+.02,b.z-.02),nd(.5,1,0));}},
    kbswing:{cam:CAM.stand,show:[kb],eq:'kb',tempo:[[0,0,.15],[0,1,.7],[1,1,.15],[1,0,.7]],pose(k){const pv=LV([0,.84,-.24],[0,.96,-.02],k),P=spine([pv.x,pv.y,pv.z],lerp(58,-3,k),false);legs(P,.22,0,[.3,0,1]);P.toe=.35;
      const sm=shMid(P),ph=lerp(-25,88,k)*Math.PI/180,ad=V(0,-Math.cos(ph),Math.sin(ph)),hm=sm.clone().addScaledVector(ad,.6);
      P.handR=hm.clone().add(V(.035,0,0));P.handL=hm.clone().add(V(-.035,0,0));P.epoleR=V(.3,0,-1);P.epoleL=V(-.3,0,-1);P.kb=hm.clone().addScaledVector(ad,.13);P.kbDir=ad;return P;}},
    curl:{cam:CAM.stand,show:[dbR,dbL],eq:'dbp',pose:curlP},
    hammer:{cam:CAM.stand,show:[dbR,dbL],eq:'dbn',pose:curlP},
    bcurl:{cam:CAM.stand,show:[bar],eq:'bar',pose:k=>withBar(curlP(k))},
    ccurl:{cam:CAM.stand,show:[tCurl,cbar,cable],eq:'cbar',pulley:[0,.18,.6],pose:k=>withBar(curlP(k))},
    lateral:{cam:CAM.wide,show:[dbR,dbL],eq:'dbn',pose:k=>arms(standing(STAND()),LV([.27,.84,.10],[.74,1.38,.06],k),nd(.1,-1,-.3))},
    front:{cam:CAM.stand,show:[dbR,dbL],eq:'dbp',pose:k=>arms(standing(STAND()),LV([.2,.84,.12],[.2,1.40,.58],k),nd(.5,-1,0))},
    reardelt:{cam:CAM.wide,show:[dbR,dbL],eq:'dbn',pose(k){const P=spine([0,.86,-.2],50,false);legs(P,.16,0,[.2,0,1]);return arms(P,LV([.22,.60,.18],[.70,1.05,.15],k),nd(.1,.6,-.8));}},
    uprow:{cam:CAM.stand,show:[bar],eq:'bar',pose(k){const P=standing(STAND()),h=LV([.12,.82,.11],[.12,1.30,.13],k);arms(P,h,nd(1,.6,-.1));P.bar=V(0,h.y,h.z);return P;}},
    fly:{cam:CAM.lie,show:[flat,dbR,dbL],eq:'dbn',tempo:DT2,pose:k=>legs(arms(LYING(),LV([.12,1.08,-.40],[.62,.72,-.36],k),nd(.3,-1,.2)),.27,.55,[.35,1,0])},
    incline:{cam:CAM.lie,show:[incl,bar],eq:'bar',tempo:DT2,pose(k){const P=inclP(),h=LV([.40,1.33,-.20],[.40,.89,-.15],k);arms(P,h,nd(1,-.7,.3));P.bar=V(0,h.y,h.z);return legs(P,.27,.55,[.35,1,0]);}},
    incdb:{cam:CAM.lie,show:[incl,dbR,dbL],eq:'dbp',tempo:DT2,pose:k=>legs(arms(inclP(),LV([.13,1.30,-.21],[.27,.92,-.14],k),nd(.8,-.8,.2)),.27,.55,[.35,1,0])},
    press:{cam:{t:[0,1.3,.1],d:3.9,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},show:[bar],eq:'bar',pose(k){const P=standing(STAND(1)),y=lerp(1.45,1.98,k),z=.14+.07*Math.sin(Math.PI*Math.min(1,k/.6))-.12*ss(.45,1,k);arms(P,V(.26,y,z),LV([.3,-.5,1],[.8,-.2,.1],k));P.bar=V(0,y,z);return P;}},
    pullup:{cam:CAM.hang,show:[pbar],eq:'none',pose:k=>hangP(k,.40,nd(1,-.5,.2))},
    chinup:{cam:CAM.hang,show:[pbar],eq:'none',pose:k=>hangP(k,.20,nd(.3,-.6,.8))},
    pushup:{cam:CAM.floor,show:[mat],eq:'none',tempo:DT2,pose:k=>arms(proneP(LV([0,.62,-.42],[0,.25,-.41],k)),V(.25,.03,-.36),nd(.6,.7,.4))},
    plank:{cam:CAM.floor,show:[mat],eq:'none',tempo:[[0,0,2]],pose:()=>arms(proneP(V(0,.62,-.42)),V(.25,.03,-.36),nd(.6,.7,.4))},
    dip:{cam:CAM.dip,show:[dipst],eq:'none',tempo:DT2,pose(k){const pv=LV([0,1.40,-.03],[0,1.13,-.15],k),P=spine([pv.x,pv.y,pv.z],lerp(3,20,k),false);
      P.footR=V(.08,pv.y-.62,pv.z-.32);P.footL=V(-.08,pv.y-.62,pv.z-.32);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.1,0,1);P.footDir=V(0,0,1);P.pitch=.5;return arms(P,V(.25,1.25,0),nd(.3,.2,-1));}},
    crunch:{cam:CAM.floor,show:[mat],eq:'none',tempo:[[0,0,.5],[0,1,1],[1,1,.4],[1,0,1.2]],pose(k){const a=lerp(0,35,k)*Math.PI/180,pel=V(0,.12,.02),nk=V(0,.12+.5*Math.sin(a),.02-.5*Math.cos(a)),yd=nk.clone().sub(pel).normalize(),P={pelvis:pel,neck:nk,fwd:V(0,-yd.z,yd.y)};
      const hc=nk.clone().addScaledVector(yd,.17);P.handR=hc.clone().add(V(.11,0,0)).addScaledVector(P.fwd,-.03);P.handL=hc.clone().add(V(-.11,0,0)).addScaledVector(P.fwd,-.03);P.epoleR=V(1,.2,.2);P.epoleL=V(-1,.2,.2);P.track=hc;return legs(P,.15,.45,[.1,1,0]);}},
    legraise:{cam:CAM.hang,show:[pbar],eq:'none',pose(k){const P=spine([0,1.24,-.02],0,false);P.footR=LV([.1,.37,.06],[.1,1.10,.84],k);P.footL=mir(P.footR);P.kpoleR=V(.1,.3,1);P.kpoleL=V(-.1,.3,1);P.footDir=V(0,0,1);P.pitch=lerp(.5,-.4,k);P.track=P.footR;return arms(P,V(.35,2.25,0),nd(1,-.3,0));}},
    shrug:{cam:CAM.stand,show:[bar],eq:'bar',tempo:[[0,0,.3],[0,1,.8],[1,1,.6],[1,0,1]],pose(k){const P=standing(STAND());P.shrug=.06*k;const h=V(.25,.81+.06*k,.09);arms(P,h,nd(.3,0,-1));P.bar=V(0,h.y,h.z);return P;}},
    dbshrug:{cam:CAM.stand,show:[dbR,dbL],eq:'dbn',tempo:[[0,0,.3],[0,1,.8],[1,1,.6],[1,0,1]],pose(k){const P=standing(STAND());P.shrug=.06*k;return arms(P,V(.25,.80+.06*k,0),nd(.3,0,-1));}},
    ohext:{cam:{t:[0,1.3,.1],d:3.8,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},show:[dbR],eq:'db1v',tempo:DT2,pose:k=>fixed(standing(STAND()),V(.13,1.68,.02),sd(nd(-.15,.97,.05),nd(-.1,-.55,-.83),k))},
    dbrow:{cam:CAM.stand,show:[dbR,dbL],eq:'dbn',pose(k){const P=spine([0,.86,-.2],50,false),y=lerp(.585,.91,k),z=lerp(.17,.05,k)+.03*Math.sin(Math.PI*k);legs(P,.16,0,[.2,0,1]);return arms(P,V(.22,y,z),nd(.35,.8,-.5));}},
    crow:{cam:CAM.crow,show:[crowSt,tRow,cbar,cable],eq:'cbar',pulley:[0,.40,1.15],pose(k){const P=spine([0,.50,-.15],lerp(15,-5,k),false),h=LV([.07,.80,.50],[.08,.75,.12],k);arms(P,h,nd(.3,-.2,-1));P.bar=V(0,h.y,h.z);
      P.footR=V(.15,.40,.74);P.footL=V(-.15,.40,.74);P.kpoleR=V(.1,1,.1);P.kpoleL=V(-.1,1,.1);P.footDir=V(0,0,1);P.pitch=-1.07;return P;}}
  };
  const EX={
    bench:{cam:{t:[0,.72,-.12],d:3.4,q:[.95,.42],s:[.15,.35],f:[1.5708,.35]},show:[flat,rack,bar],eq:'bar',
      pose(k){const z=-.40+.13*Math.sin(k*Math.PI/2),y=lerp(1.10,.68,k),P=LYING();Object.assign(P,{handR:V(.40,y,z),handL:V(-.40,y,z),epoleR:V(1,-.7,.45),epoleL:V(-1,-.7,.45),bar:V(0,y,z)});return legs(P,.27,.55,[.35,1,0]);}},
    dbbench:{cam:{t:[0,.72,-.12],d:3.4,q:[.95,.42],s:[.15,.35],f:[1.5708,.35]},show:[flat,dbR,dbL],eq:'dbn',
      pose(k){const z=lerp(-.40,-.30,k),y=lerp(1.08,.70,k),x=lerp(.13,.25,k),P=LYING();Object.assign(P,{handR:V(x,y,z),handL:V(-x,y,z),epoleR:V(.6,-.8,.3),epoleL:V(-.6,-.8,.3)});return legs(P,.27,.55,[.35,1,0]);}},
    row:{cam:{t:[0,.85,0],d:3.1,q:[.6,.22],s:[.22,.3],f:[1.5708,.12]},show:[bar],eq:'bar',
      pose(k){const P=spine([0,.86,-.2],50,false),y=lerp(.585,.91,k),z=lerp(.17,.05,k)+.03*Math.sin(Math.PI*k);
        Object.assign(P,{handR:V(.25,y,z),handL:V(-.25,y,z),epoleR:V(.35,.8,-.5),epoleL:V(-.35,.8,-.5),bar:V(0,y,z)});return legs(P,.16,0,[.2,0,1]);}},
    ohp:{cam:{t:[0,1.05,.05],d:3.2,q:[.75,.16],s:[0,.08],f:[1.5708,.1]},show:[seat,dbR,dbL],eq:'dbp',
      pose(k){const P=spine([0,.585,-.04],8,true);Object.assign(P,{handR:LV([.31,1.06,-.03],[.17,1.60,-.08],k),handL:LV([-.31,1.06,-.03],[-.17,1.60,-.08],k),epoleR:V(1,-1,.25),epoleL:V(-1,-1,.25)});return legs(P,.24,.42,[.2,.6,1]);}},
    pulldown:{cam:{t:[0,1.25,.15],d:3.7,q:[.75,.2],s:[0,.1],f:[1.2,.12]},show:[pd,lat,cable],eq:'lat',pulley:PULL,
      pose(k){const P=spine([0,.585,-.02],12+6*k,true),y=lerp(1.57,1.03,k),z=lerp(.04,0,k);
        Object.assign(P,{handR:V(.42,y,z),handL:V(-.42,y,z),epoleR:V(.6,-.8,-.45),epoleL:V(-.6,-.8,-.45),bar:V(0,y,z)});return legs(P,.2,.43,[.2,.7,1]);}},
    pushdown:{cam:{t:[0,1.2,.15],d:3.3,q:[.8,.14],s:[0,.06],f:[1.25,.1]},show:[tPush,cbar,cable],eq:'cbar',pulley:PUSH,
      pose(k){const P=spine([0,.96,-.03],10,false),d=V(-.2,.55,.81).normalize().lerp(V(-.12,-.98,.16).normalize(),k).normalize();
        const eR=V(.2,1.115,.1),eL=V(-.2,1.115,.1),hR=eR.clone().addScaledVector(d,.32),hL=eL.clone().addScaledVector(V(-d.x,d.y,d.z),.32);
        Object.assign(P,{handR:hR,handL:hL,elbowR:eR,elbowL:eL,bar:hR.clone().add(hL).multiplyScalar(.5)});return legs(P,.16,0,[.2,0,1]);}},
    squat:{cam:{t:[0,.95,0],d:3.5,q:[.75,.18],s:[.22,.3],f:[1.5708,.1]},show:[plat,srack,bar],eq:'bar',
      pose(k){const pv=LV([0,.93,-.02],[0,.50,-.24],k),P=spine([pv.x,pv.y,pv.z],lerp(8,40,k),false);
        const yd=P.neck.clone().sub(P.pelvis).normalize(),b=P.neck.clone().addScaledVector(P.fwd,-.075).addScaledVector(yd,-.02);
        Object.assign(P,{handR:V(.45,b.y,b.z),handL:V(-.45,b.y,b.z),epoleR:V(.2,-.5,-1),epoleL:V(-.2,-.5,-1),bar:b,toe:.35});return legs(P,.2,0,[.45,0,1]);}},
    deadlift:{cam:{t:[0,.75,.05],d:3.3,q:[.7,.18],s:[.22,.3],f:[1.5708,.1]},show:[plat,bar],eq:'bar',
      pose(k){const A=k<.45,u=A?k/.45:(k-.45)/.55,a=A?[[0,.62,-.24],62]:[[0,.80,-.30],52],c=A?[[0,.80,-.30],52]:[[0,.93,-.02],0];
        const pv=LV(a[0],c[0],u);return hang(spine([pv.x,pv.y,pv.z],lerp(a[1],c[1],u),false),.10,.24,.15,-.05);}},
    rdl:{cam:{t:[0,.8,.05],d:3.3,q:[.7,.18],s:[.22,.3],f:[1.5708,.1]},show:[plat,bar],eq:'bar',
      pose(k){const pv=LV([0,.92,-.03],[0,.86,-.25],k);return hang(spine([pv.x,pv.y,pv.z],lerp(2,72,k),false),.08,.24,.15,-.03);}},
    face:{cam:{t:[0,1.3,.3],d:3.6,q:[.85,.16],s:[0,.06],f:[1.25,.1]},show:[tFace,ropeR,ropeL,knobR,knobL,clip,cable],eq:'rope',pulley:FACE,
      pose(k){const P=spine([0,.96,-.05],6,true),hR=LV([.07,1.42,.50],[.26,1.56,.06],k),hL=V(-hR.x,hR.y,hR.z),pl=LV([.5,-.6,0],[1,.35,-.5],k);
        const mid=hR.clone().add(hL).multiplyScalar(.5),cp=mid.clone().addScaledVector(V(FACE[0],FACE[1],FACE[2]).sub(mid).normalize(),.16);
        Object.assign(P,{handR:hR,handL:hL,epoleR:pl,epoleL:V(-pl.x,pl.y,pl.z),clip:cp});return legs(P,.16,0,[.2,0,1]);}}
  };
  const hips=P=>arms(P,V(.21,P.pelvis.y+.04,P.pelvis.z+.05),nd(.6,-.3,-.6));
  const MORE2={
    bike:{cam:{t:[0,.95,.05],d:3.5,q:[.45,.12],s:[.02,.06],f:[1.5708,.08]},show:[bikeG,crankR,crankL,pedR,pedL],eq:'bike',loop:.78,pose(k){
      const P=spine([0,.97,-.24],32,false),C=V(BC[0],BC[1],BC[2]),ph=-2*Math.PI*k,dy=.17*Math.sin(ph),dz=.17*Math.cos(ph);
      const pR=C.clone().add(V(.11,dy,dz)),pL=C.clone().add(V(-.11,-dy,-dz));P.pedR=pR;P.pedL=pL;
      P.footR=pR.clone().add(V(.01,.075,-.03));P.footL=pL.clone().add(V(-.01,.075,-.03));P.kpoleR=V(.08,.2,1);P.kpoleL=V(-.08,.2,1);P.footDir=V(0,0,1);P.pitchR=.12*Math.sin(ph);P.pitchL=-.12*Math.sin(ph);P.toe=.04;P.track=pR;
      return arms(P,V(.21,1.04,.35),nd(.4,-.7,-.2));}},
    invrow:{cam:{t:[0,.45,.7],d:3.4,q:[.55,.2],s:[.02,.08],f:[1.5708,.2]},show:[table],eq:'none',pose(k){
      const A=V(0,.085,1.35),Sm=LV([0,.16,.36],[0,.56,.40],k),d=Sm.clone().sub(A).normalize(),nk=Sm.clone().addScaledVector(d,.055),pel=nk.clone().addScaledVector(d,-.5);
      const P={pelvis:pel,neck:nk,fwd:V(0,-d.z,d.y)};P.footR=V(.1,.085,1.35);P.footL=V(-.1,.085,1.35);P.kpoleR=V(.1,1,0);P.kpoleL=V(-.1,1,0);P.footDir=V(0,0,1);P.pitch=-1.4;P.track=Sm;
      return arms(P,V(.30,.74,.36),nd(.5,-.6,.3));}},
    pike:{cam:{t:[0,.42,.05],d:3.1,q:[.16,.2],s:[.02,.12],f:[1.5708,.25]},show:[mat],eq:'none',tempo:DT2,pose(k){const nk=LV([0,.58,-.28],[0,.30,-.32],k),hT=V(0,.88,0),pel=nk.clone().addScaledVector(hT.clone().sub(nk).normalize(),.5),s2=nk.clone().sub(pel).normalize();
      const P={pelvis:pel,neck:nk,fwd:V(0,s2.z,-s2.y)};P.footR=V(.1,.1,.40);P.footL=V(-.1,.1,.40);P.kpoleR=V(.1,-1,0);P.kpoleL=V(-.1,-1,0);P.footDir=V(0,0,-1);P.pitch=1.27;P.toe=.05;P.track=nk;
      return arms(P,V(.22,.03,-.35),nd(.6,.6,.2));}},
    diapush:{cam:CAM.floor,show:[mat],eq:'none',tempo:DT2,pose:k=>arms(proneP(LV([0,.62,-.42],[0,.25,-.41],k)),V(.09,.03,-.34),nd(.25,.6,.6))},
    superman:{cam:CAM.floor,show:[mat],eq:'none',tempo:[[0,0,.4],[0,1,1],[1,1,1],[1,0,1.2]],pose(k){const pel=V(0,.11,0),nk=LV([0,.12,-.5],[0,.22,-.48],k),s2=nk.clone().sub(pel).normalize();
      const P={pelvis:pel,neck:nk,fwd:V(0,s2.z,-s2.y)};const a=LV([.1,.08,.86],[.1,.24,.84],k);P.footR=a;P.footL=mir(a);P.kpoleR=V(.1,1,0);P.kpoleL=V(-.1,1,0);P.footDir=V(0,0,-1);P.pitch=2.8;P.toe=.02;P.track=nk;
      return arms(P,LV([.22,.06,-1.02],[.22,.30,-.98],k),nd(.2,1,0));}},
    bridge:{cam:CAM.floor,show:[mat],eq:'none',tempo:[[0,0,.4],[0,1,1],[1,1,.8],[1,0,1.5]],pose(k){const nk=V(0,.12,-.45),pel=LV([0,.13,.04],[0,.40,0],k),yd=nk.clone().sub(pel).normalize();
      const P={pelvis:pel,neck:nk,fwd:V(0,-yd.z,yd.y)};P.track=pel;legs(P,.15,.40,[.1,1,.3]);return arms(P,V(.24,.04,.08),nd(.3,-.2,0));}},
    bwlunge:{cam:CAM.stand,show:[],eq:'none',tempo:DT2,pose:k=>lungeP(k,'bw')},
    bwcalf:{cam:CAM.stand,show:[step],eq:'none',tempo:[[0,0,.3],[0,1,1],[1,1,.6],[1,0,2]],pose:k=>hips(MORE.calf.pose(k))}
  };
  Object.assign(EX,MORE,MORE2);
  const ALL=[bikeG,crankR,crankL,pedR,pedL,table,incl,sideb,pbar,dipst,lpm,sled,legm,roller,lever,tpad,step,tCurl,tRow,crowSt,mat,kb,plat,srack,flat,rack,seat,pd,tPush,tFace,bar,dbR,dbL,lat,cbar,cable,ropeR,ropeL,knobR,knobL,clip];
  const paths={},marker=new T.Mesh(new T.SphereGeometry(.022,16,12),M.path);scene.add(marker);
  const pathPt=(ex,P)=>P.track||P.bar||P.kb||P.sled||P.roller||P.handR;
  function pathFor(k){if(paths[k])return paths[k];const ex=EX[k],pts=[];for(let i=0;i<=30;i++)pts.push(pathPt(ex,ex.pose(i/30)));
    const m=new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts),80,.006,6,false),M.path);scene.add(m);paths[k]=m;return m;}

  let distK=1,tyOff=0,host=null,cur=null,showPath=false,weight=80,view={az:.9,el:.3,taz:.9,tel:.3},drag=null,interactive=false;
  function setView(name){const ex=EX[cur];if(!ex)return;const v=ex.cam[name]||ex.cam.q;view.taz=v[0];view.tel=v[1];}
  CV.addEventListener('pointerdown',e=>{if(!interactive)return;drag={x:e.clientX,y:e.clientY};CV.setPointerCapture(e.pointerId);});
  CV.addEventListener('pointermove',e=>{if(!drag)return;view.taz-=(e.clientX-drag.x)*.009;view.tel=Math.max(.02,Math.min(.95,view.tel+(e.clientY-drag.y)*.005));drag={x:e.clientX,y:e.clientY};});
  const endDrag=()=>{drag=null;};CV.addEventListener('pointerup',endDrag);CV.addEventListener('pointercancel',endDrag);
  let themeKey='';
  function applyTheme(el){const cs=getComputedStyle(el),g=n=>(cs.getPropertyValue(n)||'').trim(),bg=g('--ph-3d-bg')||'#15161a';if(bg===themeKey)return;themeKey=bg;const light=g('--ph-3d-mode')==='light';
    scene.background.set(bg);scene.fog.color.set(bg);floor.material.color.set(g('--ph-3d-floor')||'#26272c');floor.material.envMapIntensity=light?.35:.15;
    scene.remove(grid);const gc=new T.Color(g('--ph-3d-grid')||'#34353b');grid=new T.GridHelper(9,9,gc,gc);grid.position.y=.001;grid.material.transparent=true;grid.material.opacity=.3;grid.visible=!light;scene.add(grid);M.path.color.set(g('--ph-blue')||'#0071e3');
    hemi.intensity=light?.55:.38;hemi.groundColor.set(light?0x8c9099:0x101012);key.intensity=light?1.45:1.9;R.toneMappingExposure=light?.92:1;M.skin.color.set(light?'#b9bcc4':'#c9cad0');}
  function attach(el,k,path,w,vname,inter){
    applyTheme(el);
    if(!EX[k])k='bench';const changed=k!==cur;cur=k;host=el;showPath=path;weight=w||weight;interactive=!!inter;CV.style.cursor=inter?'grab':'';
    if(CV.parentNode!==el)el.appendChild(CV);
    const W=el.clientWidth||300,H=el.clientHeight||Math.round(W*.625);R.setSize(W,H,false);cam.aspect=W/H;cam.updateProjectionMatrix();distK=Math.pow(Math.max(1,1.5/(W/H)),.85)*(Number(el.dataset.zoom)||1);tyOff=Number(el.dataset.ty)||0;
    const ex=EX[k];ALL.forEach(o=>{o.visible=ex.show.indexOf(o)>=0;});Object.keys(paths).forEach(p=>{paths[p].visible=false;});
    if(path)pathFor(k).visible=true;marker.visible=!!path;
    const v=ex.cam[vname]||ex.cam.q;if(changed){view.az=view.taz=v[0];view.el=view.tel=v[1];}else{view.taz=v[0];view.tel=v[1];}
    const t=ex.cam.t;key.position.set(t[0]+2.2,t[1]+4.2,t[2]+2.6);key.target.position.set(t[0],t[1],t[2]);
  }
  function frame(t){
    if(!host||!host.isConnected||!cur)return;const ex=EX[cur];
    const k=ex.loop?(((t/ex.loop)%1)+1)%1:kAt({tempo:ex.tempo||(RIG[cur]&&RIG[cur].tempo)||DT},t),P=ex.pose(k);setBody(P);
    if(ex.eq==='bar'){bar.position.copy(P.bar);loadPlates(bar,weight);}
    if(ex.eq==='dbn'||ex.eq==='dbp'){const sc=.85+Math.min(40,weight)*.006;for(const [d,h] of [[dbR,P.handR],[dbL,P.handL]]){d.position.copy(h);d.rotation.set(0,ex.eq==='dbn'?Math.PI/2:0,0);d.scale.setScalar(sc);}}
    if(ex.eq==='lat'){lat.position.copy(P.bar);place(cable,P.bar.clone().add(V(0,.05,0)),V(PULL[0],PULL[1],PULL[2]));}
    if(ex.eq==='cbar'){const pu=ex.pulley||PUSH;cbar.position.copy(P.bar);place(cable,P.bar.clone().add(V(0,.05,0)),V(pu[0],pu[1],pu[2]));}
    if(ex.eq==='db1v'){dbR.position.copy(P.handR).add(P.handL).multiplyScalar(.5);dbR.rotation.set(0,0,Math.PI/2);dbR.scale.setScalar(.85+Math.min(40,weight)*.006);}
    if(ex.eq==='kb'){kb.position.copy(P.kb);kb.quaternion.setFromUnitVectors(Y,P.kbDir.clone().negate());}
    if(ex.eq==='sled')sled.position.copy(P.sled);
    if(ex.eq==='bike'){const c=V(BC[0],BC[1],BC[2]);place(crankR,c,P.pedR);place(crankL,c,P.pedL);pedR.position.copy(P.pedR);pedL.position.copy(P.pedL);}
    if(ex.eq==='roller'){roller.position.copy(P.roller);place(lever,V(ex.axis[0],ex.axis[1],ex.axis[2]),P.roller.clone().add(V(.2,0,0)));}
    if(ex.eq==='rope'){place(ropeR,P.clip,P.handR);place(ropeL,P.clip,P.handL);knobR.position.copy(P.handR);knobL.position.copy(P.handL);clip.position.copy(P.clip);place(cable,P.clip,V(FACE[0],FACE[1],FACE[2]));}
    if(showPath)marker.position.copy(pathPt(ex,P));
    view.az+=(view.taz-view.az)*.12;view.el+=(view.tel-view.el)*.12;
    const c=ex.cam,tg=V(c.t[0],c.t[1]+tyOff,c.t[2]);
    const dd=c.d*distK;cam.position.set(tg.x+dd*Math.cos(view.el)*Math.cos(view.az),tg.y+dd*Math.sin(view.el),tg.z+dd*Math.cos(view.el)*Math.sin(view.az));cam.lookAt(tg);
    R.render(scene,cam);
  }
  return {attach:attach,frame:frame,setView:setView,detach(){host=null;}};
})();
window.G3 = G3;
