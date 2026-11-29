// Spotter's 3D movement demos, first taken from the design (Spotter/web-source/spotter.html), now edited here.
// The body is body.glb (Quaternius, CC0); the movements are the pose functions below.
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
  const cam=new T.PerspectiveCamera(24,1.6,0.1,40),LENS=Math.tan(15*Math.PI/180)/Math.tan(12*Math.PI/180)*1.08;   // 24°: less perspective, joints read like a drawing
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

  /* ---------- the real body: Quaternius' Universal Base Characters "Superhero" male (CC0, body.glb),
     posed from the same joints as the figure: the torso turns as one piece, each arm and leg is
     solved with the model's own bone lengths, forearms twist so the palm wraps the bar or handle,
     and the fingers close around it. ---------- */
  let curEx=null;
  const SK=(function(){
    const gltf=window.SPOTTER_BODY;if(!gltf)return null;
    const pivot=new T.Group(),model=gltf.scene;pivot.add(model);scene.add(pivot);
    const bones={},meshes=[];
    model.traverse(o=>{if(o.isBone)bones[o.name]=o;if(o.isMesh){o.castShadow=true;o.receiveShadow=true;o.frustumCulled=false;meshes.push(o);}});
    for(const n of ['pelvis','spine_03','neck_01','Head','clavicle_l','clavicle_r','upperarm_l','upperarm_r','lowerarm_l','lowerarm_r','hand_l','hand_r',
      'thigh_l','thigh_r','calf_l','calf_r','foot_l','foot_r','ball_l','ball_r','index_01_l','index_01_r','pinky_01_l','pinky_01_r','middle_01_l','middle_01_r'])
      if(!bones[n]){console.error('Spotter body: missing bone '+n);return null;}
    const W=n=>bones[n].getWorldPosition(new T.Vector3());
    model.updateMatrixWorld(true);
    // As tall as the figure: hip to ankle 0.87 m.
    model.scale.multiplyScalar(.87/(W('thigh_l').distanceTo(W('calf_l'))+W('calf_l').distanceTo(W('foot_l'))));
    pivot.updateMatrixWorld(true);
    const bind={};for(const n in bones){const b=bones[n];bind[n]={q:b.getWorldQuaternion(new T.Quaternion()),p:b.getWorldPosition(new T.Vector3()),local:b.quaternion.clone()};}
    const fwd0=new T.Vector3().subVectors(bind.ball_l.p,bind.foot_l.p).setY(0).normalize(),up0=V(0,1,0),side0=new T.Vector3().crossVectors(up0,fwd0);
    const B0qi=new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(side0,up0,fwd0)).invert();
    const hip0=bind.thigh_l.p.clone().add(bind.thigh_r.p).multiplyScalar(.5);
    const plusL=bind.upperarm_l.p.clone().sub(hip0).dot(side0)>0;   // the model's left side is the figure's +x side
    const seg=(a,b)=>bind[a].p.distanceTo(bind[b].p);
    const len={ua:seg('upperarm_l','lowerarm_l'),fa:seg('lowerarm_l','hand_l'),palm:seg('hand_l','middle_01_l')*.75,th:seg('thigh_l','calf_l'),sh:seg('calf_l','foot_l')};
    const dir=(a,b)=>new T.Vector3().subVectors(b,a).normalize();
    // A frame from a direction and a second direction (made perpendicular to the first).
    const fq=(a,d)=>{const x=a.clone().normalize(),y=d.clone().addScaledVector(x,-d.dot(x)).normalize(),z=new T.Vector3().crossVectors(x,y);
      return new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z));};
    // Each limb bone's bind frame (along the bone, and the hinge it bends about) folded into its bind rotation.
    const F0={};
    const limb=(n,child,bend)=>{const a=dir(bind[n].p,bind[child].p),h=new T.Vector3().crossVectors(a,bend).normalize();F0[n]=fq(a,h).invert().multiply(bind[n].q);};
    for(const m of ['_l','_r']){
      limb('upperarm'+m,'lowerarm'+m,fwd0);limb('lowerarm'+m,'hand'+m,fwd0);
      limb('thigh'+m,'calf'+m,fwd0.clone().negate());limb('calf'+m,'foot'+m,fwd0.clone().negate());
      F0['foot'+m]=fq(fwd0,up0).invert().multiply(bind['foot'+m].q);
      const ha=dir(bind['hand'+m].p,bind['middle_01'+m].p),hx=dir(bind['index_01'+m].p,bind['pinky_01'+m].p);
      F0['hand'+m]=fq(ha,new T.Vector3().crossVectors(ha,hx).multiplyScalar(m==='_l'?1:-1)).invert().multiply(bind['hand'+m].q);
    }
    const tq=new T.Quaternion();
    function setWorld(n,Qw){const b=bones[n];b.parent.getWorldQuaternion(tq);b.quaternion.copy(tq.invert().multiply(Qw));b.updateMatrixWorld(true);}
    const aim=(n,along,hinge)=>setWorld(n,fq(along,hinge).multiply(F0[n]));
    // Fingers: each joint bends toward the palm about its own axis.
    const fingers=[];
    for(const m of ['_l','_r'])for(const f of ['index','middle','ring','pinky','thumb'])for(const j of ['01','02','03']){
      const n=f+'_'+j+m,c=f+'_'+(j==='01'?'02':j==='02'?'03':'04_leaf')+m;if(!bones[n]||!bones[c])continue;
      const a=dir(bind[n].p,bind[c].p),across=dir(bind['index_01'+m].p,bind['pinky_01'+m].p),
        palm=new T.Vector3().crossVectors(dir(bind['hand'+m].p,bind['middle_01'+m].p),across).multiplyScalar(m==='_l'?1:-1).normalize();
      const axisW=new T.Vector3().crossVectors(a,palm).normalize(),axisL=axisW.applyQuaternion(bind[n].q.clone().invert());
      fingers.push({n,m,axis:axisL,amt:f==='thumb'?[.25,.35,.3][+j-1]:[.95,1.15,.7][+j-1]});
    }
    let fingerSign=1;
    function grip(m,on){for(const f of fingers)if(f.m===m)bones[f.n].quaternion.copy(bind[f.n].local).multiply(tq.setFromAxisAngle(f.axis,on?f.amt*fingerSign:.12*fingerSign));}

    // hold: {axis} wraps the fingers round a bar or handle along axis; {flat} puts the palm flat on
    // the floor with the fingers pointing along flat; null leaves the hand open.
    // Which way each hand's knuckle line pointed last frame, so a grip never flips over mid-rep.
    const lastA={},lastD={};
    // hold.k is the grip: x a bar across the body (palms down, or up with hold.sup), y an upright
    // handle or rope, z a handle front to back. B is the torso's axes (x, y up the spine, z the chest).
    function arm(m,G,pole,elbow,hold,B,wrist){
      bones['upperarm'+m].updateMatrixWorld(true);
      const S=W('upperarm'+m),flat=hold&&hold.flat,axis=hold&&hold.axis,w=flat?(hold.w==null?1:hold.w):0;
      // A flat hand reaches with the wrist, above and behind the palm (part-way while it lands or lifts).
      const Gt=w?G.clone().lerp(G.clone().addScaledVector(flat,-len.palm).add(V(0,.035,0)),w):G;
      let E,Gc;
      if(elbow){
        // The elbow stays where the pose pins it (curls, pushdowns): the upper arm points at it, the
        // forearm at the hand, and the weight goes where the model's hand ends up.
        E=S.clone().addScaledVector(dir(S,elbow),len.ua);Gc=E.clone().addScaledVector(dir(E,Gt),len.fa+len.palm*(1-w));
      }else{const r=ik3(S,Gt,len.ua,len.fa+len.palm*(1-w),pole);E=r.j;Gc=r.e;}
      const au=dir(S,E),af=dir(E,Gc);
      // The way the elbow bends; a straight arm has none, so it leans on last frame's.
      let d=af.clone().addScaledVector(au,-af.dot(au));
      if(lastD[m])d.addScaledVector(lastD[m],.06);
      if(d.lengthSq()<1e-5)d=pole.clone().addScaledVector(au,-pole.dot(au)).negate();
      d.addScaledVector(au,-d.dot(au)).normalize();lastD[m]=d.clone();
      const h=new T.Vector3().crossVectors(au,d.normalize()).normalize();
      aim('upperarm'+m,au,h);aim('lowerarm'+m,af,h);
      if(axis){
        // Twist the forearm so the hand's knuckle line runs along the bar or handle.
        bones['hand'+m].updateMatrixWorld(true);
        const c=dir(W('index_01'+m),W('pinky_01'+m)),cp=c.addScaledVector(af,-c.dot(af)).normalize();
        // A dumbbell curled like a hammer turns with the forearm: across it, in the body's front-back plane.
        const A=hold.sag?new T.Vector3().crossVectors(B.x,af):axis.clone().addScaledVector(af,-axis.dot(af));
        // Near the forearm's own line the grip direction is lost: keep last frame's.
        if(A.lengthSq()<.04&&lastA[m])A.copy(lastA[m]).addScaledVector(af,-lastA[m].dot(af));
        if(A.lengthSq()>1e-4){A.normalize();
          // The pinky: out to the side on a bar (in, palms up), toward the floor on a rope, down and
          // back on a dumbbell. After the first frame the hand just carries on from where it was.
          if(lastA[m])A.multiplyScalar(A.dot(lastA[m])<0?-1:1);
          else{const R=hold.k==='x'?B.x.clone().multiplyScalar((G.clone().sub(B.neck).dot(B.x)<0?-1:1)*(hold.sup?-1:1)):hold.k==='y'?B.y.clone().negate():B.y.clone().add(B.z).negate();
            if(A.dot(R.addScaledVector(af,-R.dot(af)))<0)A.negate();}
          lastA[m]=A.clone();
          let ang=Math.acos(Math.max(-1,Math.min(1,cp.dot(A))));if(new T.Vector3().crossVectors(cp,A).dot(af)<0)ang=-ang;
          const b=bones['lowerarm'+m];b.getWorldQuaternion(tq);setWorld('lowerarm'+m,new T.Quaternion().setFromAxisAngle(af,ang).multiply(tq.clone()));}
      }
      if(wrist){bones['hand'+m].getWorldQuaternion(tq);setWorld('hand'+m,new T.Quaternion().setFromAxisAngle(h,wrist).multiply(tq.clone()));}   // the wrist bends about the elbow's hinge
      if(w){const Qf=fq(flat,V(0,1,0)).multiply(F0['hand'+m]);   // F0 hand's second axis is the back of the hand
        bones['hand'+m].getWorldQuaternion(tq);setWorld('hand'+m,w<1?tq.clone().slerp(Qf,w):Qf);}
      grip(m,!!axis);
      // Where the hand holds things: in the closed fingers, a little in front of the knuckles on the
      // palm side; a dumbbell's handle runs across the knuckles, square to the forearm so the heads
      // clear the wrist.
      bones['hand'+m].updateMatrixWorld(true);
      const i1=W('index_01'+m),p1=W('pinky_01'+m),kn=dir(i1,p1),ha=dir(W('hand'+m),W('middle_01'+m));
      const palm=new T.Vector3().crossVectors(ha,kn).multiplyScalar(m==='_l'?-1:1).normalize();   // F0's second axis is the back of the hand
      return {g:Gc,ax:kn.clone().addScaledVector(af,-kn.dot(af)).normalize(),c:i1.add(p1).multiplyScalar(.5).addScaledVector(palm,.025)};
    }
    function leg(m,A,pole,pitch,yaw,roll){
      bones['thigh'+m].updateMatrixWorld(true);
      const H=W('thigh'+m),r=ik3(H,A,len.th,len.sh,pole),at=dir(H,r.j),as=dir(r.j,r.e);
      let d=as.clone().addScaledVector(at,-as.dot(at));
      if(d.lengthSq()<1e-5)d=pole.clone().addScaledVector(at,-pole.dot(at)).negate();
      const h=new T.Vector3().crossVectors(at,d.normalize()).normalize();
      aim('thigh'+m,at,h);aim('calf'+m,as,h);
      const e=new T.Euler(pitch,yaw,roll||0,'YXZ');
      setWorld('foot'+m,fq(V(0,0,1).applyEuler(e),V(0,1,0).applyEuler(e)).multiply(F0['foot'+m]));
    }
    // What each hand does (see arm): from the pose's `hand` (it can change mid-rep), the movement's own, else its equipment.
    const AX={x:V(1,0,0),y:V(0,1,0),z:V(0,0,1),'-z':V(0,0,-1)};
    function handHold(ex,h){
      if(!ex)return null;if(h===undefined)h=ex.hand;
      const g=k=>({axis:AX[k],k,sup:ex.grip==='sup',sag:ex.grip==='sag'});
      if(h==='open')return null;
      if(h&&h.startsWith('flat'))return {flat:AX[h.slice(4)||'-z']};
      if(h)return g(h);
      if(['bar','lat','cbar','kb','bike','ez','dbp','dbx','chop'].includes(ex.eq))return g('x');
      if(ex.eq==='dbn')return g('z');
      if(ex.eq==='rope')return g('y');
      return null;
    }
    function pose(P){
      const y=new T.Vector3().subVectors(P.neck,P.pelvis).normalize();
      const z=P.fwd.clone().addScaledVector(y,-P.fwd.dot(y)).normalize(),x=new T.Vector3().crossVectors(y,z);
      const Qb=new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z)).multiply(B0qi);
      for(const n in bones)bones[n].quaternion.copy(bind[n].local);
      pivot.quaternion.copy(Qb);
      pivot.position.copy(P.pelvis).addScaledVector(y,-.02).sub(hip0.clone().applyQuaternion(Qb));
      pivot.updateMatrixWorld(true);
      if(P.shrug){for(const m of ['_l','_r']){const sgn=(m==='_l')===plusL?1:-1,b=bones['clavicle'+m];b.getWorldQuaternion(tq);
        setWorld('clavicle'+m,new T.Quaternion().setFromAxisAngle(z,sgn*P.shrug/seg('clavicle'+m,'upperarm'+m)).multiply(tq.clone()));}}
      // Hands and feet go to the model's arm and leg on their side of the body.
      // (The shoulder blades, below, need to know which arm reaches for which hand.)
      const lat=v=>v?new T.Vector3().subVectors(v,P.neck).dot(x):0;
      const rPlus=lat(P.handR)>=lat(P.handL),fPlus=lat(P.footR)>=lat(P.footL);
      const mArm=s=>((s==='R')===rPlus)===plusL?'_l':'_r',mLeg=s=>((s==='R')===fPlus)===plusL?'_l':'_r';
      // The spine rounds forward (P.bend > 0, radians in all) or arches back, spread over its three bones.
      if(P.bend)for(const n of ['spine_01','spine_02','spine_03']){bones[n].getWorldQuaternion(tq);setWorld(n,new T.Quaternion().setFromAxisAngle(x,P.bend/3).multiply(tq.clone()));}
      // Shoulder blades: up as the arm goes overhead, forward as it reaches, back as it pulls.
      for(const s of ['R','L']){const m=mArm(s),G=P['hand'+s];if(!G)continue;const sgn=(m==='_l')===plusL?1:-1;
        bones['upperarm'+m].updateMatrixWorld(true);const d=new T.Vector3().subVectors(G,W('upperarm'+m)).normalize();
        const elev=Math.max(0,d.dot(y)-.15)*.32,prot=Math.max(-.12,Math.min(.12,d.dot(z)*.12));bones['clavicle'+m].getWorldQuaternion(tq);
        setWorld('clavicle'+m,new T.Quaternion().setFromAxisAngle(z,sgn*elev).multiply(new T.Quaternion().setFromAxisAngle(y,-sgn*prot)).multiply(tq.clone()));}
      const holdOf=h=>{const o=handHold(curEx,h);return o&&o.flat&&P.flatW!=null?{flat:o.flat,w:P.flatW}:o;};   // P.hand can be {R, L}: each hand its own
      const B={x,y,z,neck:P.neck};
      const grips={};
      for(const s of ['R','L']){const a=arm(mArm(s),P['hand'+s],P['epole'+s]||V(0,-1,0),P['elbow'+s],holdOf(P.hand&&typeof P.hand==='object'?P.hand[s]:P.hand),B,P['wrist'+s]);if(P['elbow'+s])P['hand'+s]=a.g;grips[s]={ax:a.ax,c:a.c};}
      if(P.elbowR&&P.bar)P.bar=P.handR.clone().add(P.handL).multiplyScalar(.5);   // what the hands carry follows them
      for(const s of ['R','L']){const sg=s==='R'?1:-1,pt=P['pitch'+s]!=null?P['pitch'+s]:(P.pitch||0);
        leg(mLeg(s),P['foot'+s],P['kpole'+s]||z,pt,Math.atan2(P.footDir.x,P.footDir.z)+sg*(P.toe!=null?P.toe:.12),P['roll'+s]!=null?P['roll'+s]:P.roll);}
      return grips;   // each hand's grip point and knuckle line, for what it holds
    }
    /* ---------- muscles: every vertex gets the muscle under it, from the bone that moves it most and
       which way it faces at rest; a tint in the skin shader lights the ones an exercise works
       (primary strong, secondary soft, with a slow pulse) ---------- */
    const body=meshes.filter(o=>o.isSkinnedMesh).sort((a,b)=>b.geometry.attributes.position.count-a.geometry.attributes.position.count)[0];
    const MUS=['','chest','upper_chest','front_delts','side_delts','rear_delts','biceps','triceps','forearms','lats','upper_back','traps','lower_back','abs','obliques','glutes','side_glutes','quads','hamstrings','adductors','calves','hip_flexors','neck'];
    const region=new Uint8Array(body.geometry.attributes.position.count),domB=new Uint16Array(region.length);
    {
      const g=body.geometry,pos=g.attributes.position,nor=g.attributes.normal,si=g.attributes.skinIndex,sw=g.attributes.skinWeight,sb=body.skeleton.bones;
      body.updateMatrixWorld(true);
      const nm=new T.Matrix3().getNormalMatrix(body.matrixWorld),p=new T.Vector3(),n=new T.Vector3();
      const shoulder=bind.upperarm_l.p.clone().sub(hip0),Hs=shoulder.dot(up0),halfW=Math.abs(shoulder.dot(side0));
      const along=(a,b,q)=>{const A=bind[a].p,d=new T.Vector3().subVectors(bind[b].p,A);return new T.Vector3().subVectors(q,A).dot(d)/d.lengthSq();};
      for(let i=0;i<pos.count;i++){
        const ws=[sw.getX(i),sw.getY(i),sw.getZ(i),sw.getW(i)],is=[si.getX(i),si.getY(i),si.getZ(i),si.getW(i)];let bi=is[0],bw=ws[0];for(let j=1;j<4;j++)if(ws[j]>bw){bw=ws[j];bi=is[j];}
        const bn=sb[bi].name,base=bn.replace(/_[lr]$/,''),m=bn.slice(-2);
        p.fromBufferAttribute(pos,i).applyMatrix4(body.matrixWorld);n.fromBufferAttribute(nor,i).applyMatrix3(nm).normalize();
        const r=p.clone().sub(hip0),x=r.dot(side0),h=r.dot(up0)/Hs,ax=Math.abs(x)/halfW,out=x<0?-1:1;
        const nf=n.dot(fwd0),ns=n.dot(side0)*out,nu=n.dot(up0);
        let k='';
        if(base==='neck_01')k='neck';
        else if(base==='clavicle'||(base==='upperarm'&&along('upperarm'+m,'lowerarm'+m,p)<.38)){
          const delt=nf>.35?'front_delts':nf<-.35?'rear_delts':'side_delts';
          k=base==='upperarm'||ax>.75?delt:nf>.2?'upper_chest':'traps';}
        else if(base==='upperarm')k=nf>=0?'biceps':'triceps';
        else if(base==='lowerarm')k='forearms';
        else if(/^(spine|pelvis)/.test(base)){
          if(nf>.2)k=h>.62?(h>.86?'upper_chest':'chest'):h>-.08?(ax>.55?'obliques':'abs'):(ax>.35?'hip_flexors':'');
          else if(nf<-.2)k=h>.86&&ax<.55?'traps':h>.6?(ax>.7?'lats':'upper_back'):h>.3?(ax>.22?'lats':'lower_back'):h>-.02?(ax>.45?'obliques':'lower_back'):'glutes';
          else k=h>.3?'lats':h>-.05?'obliques':'side_glutes';
        }
        else if(base==='thigh'){const t=along('thigh'+m,'calf'+m,p);
          k=nf<-.3?(t<.32?'glutes':'hamstrings'):ns<-.45?(t<.55?'adductors':'quads'):ns>.55&&t<.25?'side_glutes':t<.12&&nf>.5?'hip_flexors':'quads';}
        else if(base==='calf'){const t=along('calf'+m,'foot'+m,p);k=nf<.15&&t<.75?'calves':'';}
        region[i]=Math.max(0,MUS.indexOf(k));domB[i]=bi;
      }
    }
    // Neighbours, to soften the edge of a lit muscle over a couple of triangles.
    const nb=Array.from({length:region.length},()=>new Set());
    {const ix=body.geometry.index;if(ix)for(let i=0;i<ix.count;i+=3){const a=ix.getX(i),b=ix.getX(i+1),c=ix.getX(i+2);nb[a].add(b).add(c);nb[b].add(a).add(c);nb[c].add(a).add(b);}}
    const nbl=nb.map(s=>Int32Array.from(s));
    const mw=new Float32Array(region.length*2),tmp=new Float32Array(region.length*2);
    body.geometry.setAttribute('aMus',new T.BufferAttribute(mw,2));
    /* The look of a gym poster: smooth grey skin and dark shorts (told apart by the body's own
       texture), the muscles at work in red and the ones that help in a lighter red. The shape of the
       muscles comes from the normal map. */
    const U={uMain:{value:new T.Color(0xd6352b)},uSoft:{value:new T.Color(0xf0a08c)},uPulse:{value:0},uSkin:{value:new T.Color(0xbdbdc0)},uShorts:{value:new T.Color(0x2c2e33)}};
    body.material.onBeforeCompile=s=>{Object.assign(s.uniforms,U);
      s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nattribute vec2 aMus;\nvarying vec2 vMus;').replace('#include <begin_vertex>','#include <begin_vertex>\nvMus=aMus;');
      s.fragmentShader=s.fragmentShader.replace('#include <common>','#include <common>\nvarying vec2 vMus;\nuniform vec3 uMain;\nuniform vec3 uSoft;\nuniform float uPulse;\nuniform vec3 uSkin;\nuniform vec3 uShorts;')
        .replace('#include <map_fragment>','#include <map_fragment>\nfloat lum=dot(diffuseColor.rgb,vec3(.2126,.7152,.0722));\ndiffuseColor.rgb=mix(uShorts,uSkin,smoothstep(.035,.11,lum));\ndiffuseColor.rgb=mix(diffuseColor.rgb,uSoft,clamp(vMus.y*.85,0.,1.));\ndiffuseColor.rgb=mix(diffuseColor.rgb,uMain,clamp(vMus.x*uPulse,0.,1.));')
        .replace('#include <emissivemap_fragment>','#include <emissivemap_fragment>\ntotalEmissiveRadiance+=uMain*vMus.x*uPulse*.08;\ndiffuseColor.rgb*=mix(.7,1.,smoothstep(0.,.55,abs(dot(normal,normalize(vViewPosition)))));');};   // edges a little darker, so the figure stands off the white
    body.material.customProgramCacheKey=()=>'spotter-muscles';
    for(const o of meshes)if(o!==body)o.visible=false;   // eyes and eyebrows: a plain head reads better at this size
    Object.assign(body.material,{vertexColors:false,roughnessMap:null,metalnessMap:null,roughness:.62,metalness:0,envMapIntensity:.45});
    body.material.color.set(0xffffff);body.material.emissive.set(0x000000);
    body.material.needsUpdate=true;
    // Hevy's muscle groups and the catalog's names both work: "upper_back", "Upper back", "Front shoulders".
    const ALIAS={chest:['chest','upper_chest'],shoulders:['front_delts','side_delts','rear_delts'],front_shoulders:['front_delts'],side_shoulders:['side_delts'],
      rear_shoulders:['rear_delts'],abdominals:['abs','obliques'],core:['abs','obliques'],quadriceps:['quads'],abductors:['side_glutes']};
    const ids=list=>{const o=new Set();for(const s of list||[]){const k=String(s).toLowerCase().trim().replace(/\s+/g,'_');for(const r of ALIAS[k]||[k]){const i=MUS.indexOf(r);if(i>0)o.add(i);}}return o;};
    let lit=false;
    function muscles(sel){
      const P=ids(sel&&sel.primary),S=ids(sel&&sel.secondary);lit=P.size+S.size>0;
      for(let i=0;i<region.length;i++){const r=region[i];mw[i*2]=P.has(r)?1:0;mw[i*2+1]=!P.has(r)&&S.has(r)?1:0;}
      for(let pass=0;pass<2;pass++){for(let i=0;i<region.length;i++){const l=nbl[i];let a=0,b=0;for(let j=0;j<l.length;j++){a+=mw[l[j]*2];b+=mw[l[j]*2+1];}
        tmp[i*2]=l.length?.5*mw[i*2]+.5*a/l.length:mw[i*2];tmp[i*2+1]=l.length?.5*mw[i*2+1]+.5*b/l.length:mw[i*2+1];}mw.set(tmp);}
      body.geometry.attributes.aMus.needsUpdate=true;
    }
    function pulse(){U.uPulse.value=lit?.9:0;}
    /* ---------- keeping the weights out of the body: the skin's points (all but hands and
       forearms, which hold the weight) in a grid, and how far a point sits inside it ---------- */
    const solidIdx=[];for(let i=0;i<region.length;i++)if(!/hand|index|middle|ring|pinky|thumb|lowerarm/.test(body.skeleton.bones[domB[i]].name))solidIdx.push(i);
    const SN=solidIdx.length,BP=new Float32Array(SN*3),BN=new Float32Array(SN*3),W4=new Float32Array(SN*4),I4=new Uint16Array(SN*4),DB=new Uint16Array(SN);
    {const g=body.geometry,p=g.attributes.position,n=g.attributes.normal,si=g.attributes.skinIndex,sw=g.attributes.skinWeight;
      solidIdx.forEach((i,q)=>{BP[q*3]=p.getX(i);BP[q*3+1]=p.getY(i);BP[q*3+2]=p.getZ(i);BN[q*3]=n.getX(i);BN[q*3+1]=n.getY(i);BN[q*3+2]=n.getZ(i);DB[q]=domB[i];
        W4.set([sw.getX(i),sw.getY(i),sw.getZ(i),sw.getW(i)],q*4);I4.set([si.getX(i),si.getY(i),si.getZ(i),si.getW(i)],q*4);});}
    const SP=new Float32Array(SN*3),SNn=new Float32Array(SN*3),CS=.06,cells=new Map(),pre=new T.Matrix4();
    const bm=body.skeleton.bones.map(()=>new T.Matrix4()),nm=bm.map(()=>new T.Matrix3()),sv=new T.Vector3(),sa=new T.Vector3();
    const cell=(x,y,z)=>(Math.floor(x/CS)+500)*1e6+(Math.floor(y/CS)+500)*1e3+Math.floor(z/CS)+500;
    function skin(){
      const sk=body.skeleton;sk.update();body.updateMatrixWorld(true);pre.multiplyMatrices(body.matrixWorld,body.bindMatrixInverse);
      for(let j=0;j<bm.length;j++){bm[j].fromArray(sk.boneMatrices,j*16).premultiply(pre).multiply(body.bindMatrix);nm[j].getNormalMatrix(bm[j]);}
      cells.clear();
      for(let q=0;q<SN;q++){sa.set(0,0,0);
        for(let j=0;j<4;j++){const w=W4[q*4+j];if(w){sv.set(BP[q*3],BP[q*3+1],BP[q*3+2]).applyMatrix4(bm[I4[q*4+j]]);sa.addScaledVector(sv,w);}}
        SP[q*3]=sa.x;SP[q*3+1]=sa.y;SP[q*3+2]=sa.z;sv.set(BN[q*3],BN[q*3+1],BN[q*3+2]).applyMatrix3(nm[DB[q]]).normalize();SNn[q*3]=sv.x;SNn[q*3+1]=sv.y;SNn[q*3+2]=sv.z;
        const c=cell(sa.x,sa.y,sa.z);let l=cells.get(c);if(!l)cells.set(c,l=[]);l.push(q);}
    }
    // Which way and how far to move points (each with a radius) so none is inside the skin, or null.
    function clearOf(pts){
      const push=new T.Vector3(),deep=new T.Vector3();let worst=0;
      for(const {p,r} of pts){const cx=Math.floor(p.x/CS),cy=Math.floor(p.y/CS),cz=Math.floor(p.z/CS);let best=1e9,b=-1;
        for(let x=-2;x<=2;x++)for(let y=-2;y<=2;y++)for(let z=-2;z<=2;z++){const l=cells.get((cx+x+500)*1e6+(cy+y+500)*1e3+cz+z+500);if(!l)continue;
          for(const q of l){const dx=p.x-SP[q*3],dy=p.y-SP[q*3+1],dz=p.z-SP[q*3+2],d=dx*dx+dy*dy+dz*dz;if(d<best){best=d;b=q;}}}
        if(b<0)continue;const pen=r-((p.x-SP[b*3])*SNn[b*3]+(p.y-SP[b*3+1])*SNn[b*3+1]+(p.z-SP[b*3+2])*SNn[b*3+2]);
        if(pen>0){push.x+=SNn[b*3]*pen;push.y+=SNn[b*3+1]*pen;push.z+=SNn[b*3+2]*pen;if(pen>worst){worst=pen;deep.set(SNn[b*3],SNn[b*3+1],SNn[b*3+2]);}}}
      if(!worst)return null;
      return (push.length()<worst*.5?deep:push.normalize()).multiplyScalar(worst+.006);   // squeezed between two parts: out the way the deepest point faces
    }
    return {pose,bones,meshes,model,muscles,pulse,skin,clearOf,regions:{MUS,region},resetGrip(){for(const k in lastA)delete lastA[k];for(const k in lastD)delete lastD[k];},setFingerSign(s){fingerSign=s;}};
  })();
  if(SK)for(const k in B)B[k].visible=false;
  function setBody(P){
    if(SK)return SK.pose(P);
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
  /* equipment for the exact demos added in Spotter: cable crossover, preacher bench + EZ bar,
     45° back-extension bench, lying leg curl */
  const sideTower=sx=>{const g=tower([0,1.95,0]);g.rotation.y=sx*Math.PI/2;g.position.set(sx*.85,0,-.1);return g;};
  const flyR=sideTower(1),flyL=sideTower(-1),FLY=[.85,1.95,-.1];
  const cable2=sh(new T.Mesh(cgeo,M.cable)),hdlR=cyl(.017,.017,.12,M.grip,16),hdlL=cyl(.017,.017,.12,M.grip,16);
  const prch=new T.Group();prch.add(bx(.34,.07,.32,M.pad,[0,.485,-.2]),bx(.06,.45,.06,M.frame,[0,.225,-.2]),bx(.5,.04,.06,M.frame,[0,.02,-.2]),bx(.06,.04,.7,M.frame,[0,.02,.05]),
    bx(.06,.72,.06,M.frame,[0,.37,.27]),bx(.5,.05,.34,M.pad,[0,.85,.08],.785));
  const ez=new T.Group();ez.add(alongX(cyl(.013,.013,1.0,M.steel,16)));
  for(const s of [1,-1]){const pl=alongX(cyl(.12,.12,.03,PM[10],40));pl.position.x=s*.38;const c=alongX(cyl(.025,.025,.1,M.steel,16));c.position.x=s*.44;ez.add(pl,c);}
  const hyper=new T.Group();hyper.add(bx(.38,.08,.32,M.pad,[0,.588,-.004],.785),bx(.4,.03,.3,M.frame,[0,.132,.688],-.785),alongX(cyl(.04,.04,.34,M.pad,24)).translateY(.292).translateZ(.628),
    bx(.08,.05,1.0,M.frame,[0,.025,.3]),bx(.5,.05,.08,M.frame,[0,.025,-.15]),bx(.5,.05,.08,M.frame,[0,.025,.75]),tube([0,.03,.76],[0,.12,.69]),tube([0,.03,-.12],[0,.52,-.06]),tube([0,.12,.69],[0,.5,.05]));
  const lyb=new T.Group();lyb.add(bx(.36,.08,1.1,M.pad,[0,.50,-.15]),bx(.05,.46,.05,M.frame,[0,.23,-.6]),bx(.05,.46,.05,M.frame,[0,.23,.3]),bx(.5,.04,.06,M.frame,[0,.02,-.6]),bx(.5,.04,.06,M.frame,[0,.02,.3]),
    bx(.04,.16,.04,M.frame,[0,.40,-.72]),alongX(cyl(.016,.016,.52,M.grip,16)).translateY(.48).translateZ(-.72),bx(.05,.05,.3,M.frame,[.22,.6,.36]),bx(.05,.6,.05,M.frame,[.26,.3,.46]));
  scene.add(flyR,flyL,cable2,hdlR,hdlL,prch,ez,hyper,lyb);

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
    curl:{cam:CAM.stand,show:[dbR,dbL],grip:'sup',eq:'dbp',pose:curlP},
    hammer:{grip:'sag',cam:CAM.stand,show:[dbR,dbL],eq:'dbn',pose:curlP},
    bcurl:{cam:CAM.stand,show:[bar],grip:'sup',eq:'bar',pose:k=>withBar(curlP(k))},
    ccurl:{cam:CAM.stand,show:[tCurl,cbar,cable],grip:'sup',eq:'cbar',pulley:[0,.18,.6],pose:k=>withBar(curlP(k))},
    lateral:{cam:CAM.wide,show:[dbR,dbL],eq:'dbn',pose:k=>arms(standing(STAND()),LV([.27,.84,.10],[.74,1.38,.06],k),nd(.1,-1,-.3))},
    front:{cam:CAM.stand,show:[dbR,dbL],eq:'dbp',pose:k=>arms(standing(STAND()),LV([.2,.84,.12],[.2,1.40,.58],k),nd(.5,-1,0))},
    reardelt:{cam:CAM.wide,show:[dbR,dbL],eq:'dbn',pose(k){const P=spine([0,.86,-.2],50,false);legs(P,.16,0,[.2,0,1]);return arms(P,LV([.22,.60,.18],[.70,1.05,.15],k),nd(.1,.6,-.8));}},
    uprow:{cam:CAM.stand,show:[bar],eq:'bar',pose(k){const P=standing(STAND()),h=LV([.12,.82,.11],[.12,1.30,.13],k);arms(P,h,nd(1,.6,-.1));P.bar=V(0,h.y,h.z);return P;}},
    fly:{cam:CAM.lie,show:[flat,dbR,dbL],eq:'dbn',tempo:DT2,pose:k=>legs(arms(LYING(),LV([.12,1.08,-.40],[.62,.72,-.36],k),nd(.3,-1,.2)),.27,.55,[.35,1,0])},
    incline:{cam:CAM.lie,show:[incl,bar],eq:'bar',tempo:DT2,pose(k){const P=inclP(),h=LV([.40,1.33,-.20],[.40,.89,-.15],k);arms(P,h,nd(1,-.7,.3));P.bar=V(0,h.y,h.z);return legs(P,.27,.55,[.35,1,0]);}},
    incdb:{cam:CAM.lie,show:[incl,dbR,dbL],eq:'dbp',tempo:DT2,pose:k=>legs(arms(inclP(),LV([.13,1.30,-.21],[.27,.92,-.14],k),nd(.8,-.8,.2)),.27,.55,[.35,1,0])},
    press:{cam:{t:[0,1.3,.1],d:3.9,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},show:[bar],eq:'bar',pose(k){const P=standing(STAND(1)),y=lerp(1.45,1.98,k),z=.14+.07*Math.sin(Math.PI*Math.min(1,k/.6))-.12*ss(.45,1,k);arms(P,V(.26,y,z),LV([.3,-.5,1],[.8,-.2,.1],k));P.bar=V(0,y,z);return P;}},
    pullup:{cam:CAM.hang,show:[pbar],eq:'none',pose:k=>hangP(k,.40,nd(1,-.5,.2))},
    chinup:{grip:'sup',cam:CAM.hang,show:[pbar],eq:'none',pose:k=>hangP(k,.20,nd(.3,-.6,.8))},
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
    dbrow:{cam:CAM.stand,show:[dbR,dbL],eq:'dbn',pose(k){const P=spine([0,.86,-.2],50,false),y=lerp(.585,.91,k),z=lerp(.17,.05,k)+.03*Math.sin(Math.PI*k);legs(P,.16,0,[.2,0,1]);return arms(P,V(lerp(.31,.25,k),y,z),nd(.35,.8,-.5));}},   // dumbbells start outside the thighs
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
      pose(k){const P=spine([0,.96,-.03],10,false),d=V(-.2,.55,.81).normalize().lerp(V(-.12,-.95,.3).normalize(),k).normalize();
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
  /* the exact demos added in Spotter */
  const Ry=(v,a)=>V(v.x*Math.cos(a)+v.z*Math.sin(a),v.y,-v.x*Math.sin(a)+v.z*Math.cos(a));
  // The same pose turned to face -z (for the burpee's plank, which faces the other way from the push-up).
  function flipZ(P){const o={};for(const k in P){const v=P[k],n=k.replace(/^(hand|epole|foot|kpole|pitch|elbow)([RL])$/,(_,a,s)=>a+(s==='R'?'L':'R'));o[n]=v&&v.isVector3?V(-v.x,v.y,-v.z):v;}return o;}   // R and L swap so each stays on its side
  // Between two whole poses; the torso keeps its length.
  function blendP(A,B,t){const P={};for(const k in A){const a=A[k],b=B[k];P[k]=a&&a.isVector3&&b&&b.isVector3?a.clone().lerp(b,t):typeof a==='number'&&typeof b==='number'?lerp(a,b,t):t<.5?a:b;}
    for(const k in B)if(!(k in P))P[k]=B[k];
    const fa=String(A.hand).startsWith('flat'),fb=String(B.hand).startsWith('flat');if(fa!==fb){P.hand=fa?A.hand:B.hand;P.flatW=fa?1-t:t;}
    P.fwd.normalize();P.footDir.normalize();P.neck=P.pelvis.clone().addScaledVector(P.neck.clone().sub(P.pelvis).normalize(),.5);return P;}
  function kneel(P,z){P.footR=V(.12,.1,z-.42);P.footL=V(-.12,.1,z-.42);P.kpoleR=V(.1,-.6,.8);P.kpoleL=V(-.1,-.6,.8);P.footDir=V(0,0,1);P.pitch=Math.PI;P.toe=.05;return P;}
  const burpS=()=>{const P=standing(STAND());arms(P,V(.22,.86,.06),nd(.2,-.2,-1));P.hand='open';P.pitch=0;P.toe=.12;return P;};
  const burpQ=()=>{const P=spine([0,.38,-.14],58,false);legs(P,.17,0,[.35,.2,1]);P.toe=.25;P.pitch=0;arms(P,V(.2,.03,.38),nd(.6,.2,-.4));P.hand='flatz';return P;};
  const burpPl=nk=>()=>{const P=flipZ(arms(proneP(nk),V(.2,.03,-.38),nd(.6,.7,.4)));P.hand='flatz';return P;};
  const burpJ=()=>{const P=spine([0,1.12,-.02],2,false);legs(P,.15,0,[.15,0,1]);P.footR.y=P.footL.y=.25;P.pitch=.55;P.toe=.12;arms(P,V(.3,2.15,.04),nd(1,0,-.2));P.hand='open';return P;};
  const burpR=()=>{const P=spine([0,1.0,-.02],2,false);legs(P,.15,0,[.15,0,1]);P.pitch=.3;P.toe=.12;arms(P,V(.22,1.45,.45),nd(1,-.3,-.2));P.hand='open';return P;};   // arms swinging up
  // [when, pose, hop: the feet jump (and the hips rise) on the way to the next pose]
  const BURPEE=[[0,burpS],[.14,burpQ,1],[.26,burpPl(V(0,.62,-.42))],[.36,burpPl(V(0,.25,-.41))],[.46,burpPl(V(0,.62,-.42)),1],[.58,burpQ],[.70,burpS],[.745,burpR],[.79,burpJ],[.835,burpR],[.88,burpS],[1,burpS]];
  const MORE3={
    skull:{cam:CAM.lie,show:[flat,bar],eq:'bar',tempo:DT2,pose:k=>legs(withBar(fixed(LYING(),V(.15,.84,-.47),sd(nd(-.08,.95,-.3),nd(0,-.3,-.95),k))),.27,.55,[.35,1,0])},
    benchdip:{cam:{t:[0,.6,-.15],d:3.3,q:[.5,.16],s:[.05,.1],f:[1.5708,.1]},show:[sideb],eq:'none',hand:'flatz',tempo:DT2,pose(k){const pv=LV([0,.58,-.30],[0,.22,-.27],k),P=spine([pv.x,pv.y,pv.z],3,true);
      P.track=pv;legs(P,.15,.38,[.1,1,.4]);return arms(P,V(.2,.445,-.47),V(.2,0,-1));}},
    cablefly:{cam:{t:[0,1.2,.05],d:4.0,q:[1.05,.16],s:[.12,.08],f:[1.5708,.1]},show:[flyR,flyL,cable,cable2,hdlR,hdlL],eq:'cfly',hand:'y',tempo:[[0,0,.3],[0,1,1],[1,1,.5],[1,0,1.5]],pose(k){
      const P=spine([0,.95,-.04],12,false),a=Math.PI/2*k;legs(P,.15,0,[.15,0,1]);P.footR.z=.12;P.footL.z=-.12;
      const h=V(.06+.64*Math.cos(a),lerp(1.42,1.12,k),-.05+.47*Math.sin(a));P.track=h;return arms(P,h,LV([.3,.2,-1],[1,.2,-.2],k).normalize());}},
    csrow:{cam:{t:[0,.65,-.1],d:3.3,q:[.45,.2],s:[.05,.12],f:[1.5708,.15]},show:[incl,dbR,dbL],eq:'dbn',pose(k){
      const P={pelvis:V(0,.668,-.038),neck:V(0,.918,-.471),fwd:V(0,-.866,-.5)};P.footR=V(.32,.085,.62);P.footL=V(-.32,.085,.62);P.kpoleR=V(.3,0,-1);P.kpoleL=V(-.3,0,-1);P.footDir=V(0,0,-1);P.toe=.2;
      return arms(P,LV([.22,.35,-.45],[.24,.70,-.22],k),nd(.35,.55,.75));}},
    preacher:{grip:'sup',cam:{t:[0,.85,.1],d:3.2,q:[.6,.16],s:[.05,.1],f:[1.5708,.12]},show:[prch,ez],eq:'ez',tempo:DT,pose:k=>legs(withBar(fixed(spine([0,.60,-.17],25,false),V(.17,.80,.24),sd(nd(0,-.5,.87),nd(0,.9,.25),k))),.2,.22,[.2,.5,1])},
    backext:{cam:{t:[0,.7,.05],d:3.4,q:[.4,.15],s:[.02,.1],f:[1.5708,.12]},show:[hyper],eq:'none',hand:'open',tempo:[[0,0,.4],[0,1,1],[1,1,.6],[1,0,1.5]],pose(k){
      const f=lerp(-50,45,k)*Math.PI/180,u=V(0,Math.sin(f),-Math.cos(f)),pel=V(0,.80,.01),nk=pel.clone().addScaledVector(u,.5),fw=V(0,-Math.cos(f),-Math.sin(f)),P={pelvis:pel,neck:nk,fwd:fw};
      P.footR=V(.11,.2,.62);P.footL=V(-.11,.2,.62);P.kpoleR=V(.1,-.7,-.7);P.kpoleL=V(-.1,-.7,-.7);P.footDir=V(0,0,-1);P.pitch=.785;P.toe=.05;P.track=nk;
      const c=nk.clone().addScaledVector(u,-.16).addScaledVector(fw,.13);P.handR=c.clone().add(V(.1,0,0));P.handL=c.clone().add(V(-.1,0,0));P.epoleR=V(1,0,0).addScaledVector(fw,-.3);P.epoleL=V(-1,0,0).addScaledVector(fw,-.3);return P;}},
    bss:{cam:{t:[0,.85,-.1],d:3.6,q:[.35,.14],s:[.05,.08],f:[1.5708,.08]},show:[sideb,dbR,dbL],eq:'dbn',tempo:DT2,pose(k){const pv=LV([0,.88,-.08],[0,.50,-.12],k),P=spine([pv.x,pv.y,pv.z],10,false);
      P.footR=V(.12,.085,.30);P.footL=V(-.12,.50,-.50);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.05,-1,.3);P.footDir=V(0,0,1);P.pitchL=2.6;P.pitchR=0;P.track=pv;
      const sm=shMid(P);return arms(P,V(.24,sm.y-.59,sm.z+.02),V(.2,-.2,-1));}},
    lylegcurl:{cam:{t:[0,.6,.1],d:3.3,q:[.55,.3],s:[.05,.2],f:[1.5708,.25]},show:[lyb,roller,lever],eq:'roller',hand:'x',axis:[.24,.60,.46],tempo:[[0,0,.3],[0,1,1],[1,1,.5],[1,0,2]],pose(k){
      const a=lerp(0,1.9,k),s=V(0,Math.sin(a),Math.cos(a)),b=V(0,Math.cos(a),-Math.sin(a)),P={pelvis:V(0,.66,.02),neck:V(0,.65,-.48),fwd:V(0,-1,0)};
      const an=V(.1,.60,.46).addScaledVector(s,.43);P.footR=an;P.footL=mir(an);P.kpoleR=V(.1,-1,0);P.kpoleL=V(-.1,-1,0);P.footDir=V(0,0,-1);P.pitch=Math.PI/2+a;P.toe=.03;
      P.roller=V(0,an.y,an.z).addScaledVector(s,-.04).addScaledVector(b,.07);P.track=P.roller;return arms(P,V(.22,.48,-.72),nd(.6,.3,.2));}},
    cablecrunch:{cam:{t:[0,.75,.15],d:3.4,q:[.6,.15],s:[.02,.08],f:[1.5708,.08]},show:[tPush,ropeR,ropeL,knobR,knobL,clip,cable],eq:'rope',pulley:PUSH,tempo:[[0,0,.4],[0,1,1],[1,1,.5],[1,0,1.5]],pose(k){
      const P=kneel(spine([0,.55,-.25],lerp(15,70,k),false),-.2),u=P.neck.clone().sub(P.pelvis).normalize(),x=new T.Vector3().crossVectors(u,P.fwd);
      const c=P.neck.clone().addScaledVector(u,.07).addScaledVector(P.fwd,.07);P.handR=c.clone().addScaledVector(x,.1);P.handL=c.clone().addScaledVector(x,-.1);
      P.epoleR=nd(.3,-1,.5);P.epoleL=nd(-.3,-1,.5);P.track=P.neck;P.clip=c.clone().addScaledVector(V(PUSH[0],PUSH[1],PUSH[2]).sub(c).normalize(),.16);return P;}},
    deadbug:{cam:CAM.floor,show:[mat],eq:'none',hand:'open',loop:4.4,pose(k){const w=Math.sin(2*Math.PI*k),eA=ss(0,1,Math.max(0,w)),eB=ss(0,1,Math.max(0,-w));
      const P={pelvis:V(0,.11,0),neck:V(0,.12,-.5),fwd:V(0,1,0)},up=V(.2,.70,-.40),over=V(.2,.2,-1.0),bent=V(.12,.54,.43),out=V(.12,.14,.86);
      P.handR=up.clone().lerp(over,eA);P.handL=mir(up.clone().lerp(over,eB));P.epoleR=V(1,0,0);P.epoleL=V(-1,0,0);
      P.footL=mir(bent.clone().lerp(out,eA));P.footR=bent.clone().lerp(out,eB);P.kpoleR=V(.1,1,0);P.kpoleL=V(-.1,1,0);P.footDir=V(0,0,1);P.pitch=-1.4;P.toe=.05;P.track=P.handR;return P;}},
    russtwist:{cam:CAM.floor,show:[mat,dbR],eq:'dbx',loop:2.4,pose(k){const s=Math.sin(2*Math.PI*k),f=.6*s,pel=V(0,.12,0);
      const P={pelvis:pel,neck:pel.clone().add(Ry(V(0,.354,-.354),f)),fwd:Ry(V(0,.707,.707),f)},side=Ry(V(1,0,0),f);
      // The weight, held across, goes from in front of the chest down to beside the hip, over the thighs.
      const w=V(0,.50,.22).lerp(V(.30*Math.sign(s),.27,.03),ss(0,1,Math.abs(s)));P.handR=w.clone().addScaledVector(side,.06);P.handL=w.clone().addScaledVector(side,-.06);
      P.epoleR=side.clone().add(V(0,-.5,0));P.epoleL=side.clone().negate().add(V(0,-.5,0));P.footR=V(.2,.085,.7);P.footL=V(-.2,.085,.7);P.kpoleR=V(.2,1,.2);P.kpoleL=V(-.2,1,.2);P.footDir=V(0,0,1);P.pitch=0;P.toe=.1;P.track=w;return P;}},
    burpee:{cam:{t:[0,.7,-.2],d:4.3,q:[.35,.14],s:[.05,.1],f:[1.5708,.12]},show:[mat],eq:'none',loop:3.4,pose(k){
      let i=0;while(i<BURPEE.length-2&&k>=BURPEE[i+1][0])i++;const [a,A,hop]=BURPEE[i],[b,B]=BURPEE[i+1],t=ss(0,1,(k-a)/(b-a)),P=blendP(A(),B(),t);
      if(hop){const l=Math.sin(Math.PI*t);P.footR.y+=.2*l;P.footL.y+=.2*l;P.pelvis.y+=.24*l;P.neck.y+=.12*l;}P.track=P.pelvis;return P;}}
  };
  /* more exact demos, for the exercises in his own Hevy routines */
  // Poses at moments of a rep (k from 0 to 1, the last key at 1), blended in between.
  function keyed(keys){return k=>{let i=0;while(i<keys.length-2&&k>=keys[i+1][0])i++;const [a,A,hop]=keys[i],[b,B]=keys[i+1],t=ss(0,1,(k-a)/(b-a)),P=blendP(A(),B(),t);
    if(hop){const l=Math.sin(Math.PI*t);P.footR.y+=hop*l;P.footL.y+=hop*l;P.pelvis.y+=hop*1.1*l;P.neck.y+=hop*1.1*l;}return P;};}
  const jsArms=(P,h,p)=>{const sm=shMid(P);return arms(P,V(h[0],sm.y+h[1],sm.z+h[2]),p);};
  const jsS=()=>{const P=squatP(0,'bw');P.pitch=0;P.hand='open';return jsArms(P,[.22,-.58,.04],nd(.3,-.3,-1));};
  const jsQ=()=>{const P=squatP(1,'bw');P.pitch=0;P.hand='open';return jsArms(P,[.2,-.45,-.3],nd(.3,-.3,-1));};   // arms back, loading the jump
  const jsJ=()=>{const P=squatP(0,'bw');for(const v of [P.pelvis,P.neck])v.y+=.22;P.footR.y+=.2;P.footL.y+=.2;P.pitch=.6;P.hand='open';return jsArms(P,[.24,.25,.35],nd(.4,-.5,-.6));};
  const jsM=()=>{const P=squatP(.6,'bw');P.pitch=0;P.hand='open';return jsArms(P,[.24,-.55,.06],nd(.3,-.3,-1));};   // arms swinging through, down by the hips
  const jsL=()=>{const P=squatP(.5,'bw');P.pitch=0;P.hand='open';return jsArms(P,[.22,-.2,.45],nd(.3,-.3,-1));};
  const jl=front=>()=>{const P=lungeP(1,'bw');P.pitchR=0;P.pitchL=.9;
    if(front==='L'){const r=P.footR.clone(),l=P.footL.clone();P.footR=V(r.x,l.y,l.z);P.footL=V(l.x,r.y,r.z);P.kpoleR=V(.05,-1,.3);P.kpoleL=V(-.1,0,1);P.pitchR=.9;P.pitchL=0;}return P;};
  const jlAir=()=>{const P=spine([0,1.0,-.03],4,false);P.footR=V(.12,.32,.05);P.footL=V(-.12,.32,-.12);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.1,-.3,1);P.footDir=V(0,0,1);P.pitchR=.4;P.pitchL=.6;P.toe=.1;return hips(P);};
  const cpTop=()=>{const P=arms(proneP(V(0,.62,-.42)),V(.25,.03,-.36),nd(.6,.7,.4));P.hand='flat';return P;};
  const cpLow=()=>{const P=arms(proneP(V(0,.25,-.41)),V(.25,.03,-.36),nd(.6,.7,.4));P.hand='flat';return P;};
  const cpAir=()=>{const P=arms(proneP(V(0,.82,-.40)),V(.03,.44,-.38),nd(1,.2,0));P.hand='open';return P;};   // hands meet under the chest
  const tread=new T.Group();tread.add(bx(.72,.12,1.7,M.frame,[0,.06,0]),bx(.56,.02,1.5,M.rubber,[0,.13,0]),tube([.32,.12,.55],[.32,1.05,.62]),tube([-.32,.12,.55],[-.32,1.05,.62]),bx(.7,.05,.06,M.frame,[0,1.05,.62]),bx(.5,.2,.08,M.pad,[0,1.12,.66],-.5));
  const scalf=new T.Group();scalf.add(bx(.38,.07,.36,M.pad,[0,.475,-.12]),bx(.06,.44,.06,M.frame,[0,.22,-.12]),bx(.5,.04,.06,M.frame,[0,.02,-.12]),bx(.06,.04,.8,M.frame,[0,.02,.2]),
    bx(.44,.08,.22,M.rubber,[0,.04,.52]),bx(.05,.62,.05,M.frame,[.3,.31,.36]),bx(.05,.62,.05,M.frame,[-.3,.31,.36]));
  const kpad=bx(.56,.07,.16,M.pad);   // rises with the heels
  const nord=new T.Group();nord.add(bx(.5,.05,.5,M.pad,[0,.025,-.12]),alongX(cyl(.045,.045,.44,M.pad,24)).translateY(.2).translateZ(-.47),bx(.05,.2,.05,M.frame,[.24,.1,-.47]),bx(.05,.2,.05,M.frame,[-.24,.1,-.47]));
  const lowT=tower([0,.22,0]);lowT.rotation.y=-Math.PI/2;lowT.position.set(-.9,0,0);const LOW=V(-.9,.22,0);   // a low pulley on the left
  scene.add(tread,scalf,kpad,nord,lowT);
  const MORE4={
    sideplank:{cam:{t:[0,.35,0],d:3.2,q:[1.15,.22],s:[.05,.12],f:[1.5708,.2]},show:[],eq:'none',tempo:[[0,0,2]],pose(){
      const th=.31,d=V(Math.cos(th),-Math.sin(th),0),up=d.clone().negate(),nk=V(-.5,.57,0),pel=nk.clone().addScaledVector(d,.5),P={pelvis:pel,neck:nk,fwd:V(0,0,1)};
      const xb=new T.Vector3().crossVectors(up,V(0,0,1));   // the body's right side, pointing up
      P.footR=pel.clone().addScaledVector(xb,.09).addScaledVector(d,.86);P.footL=pel.clone().addScaledVector(xb,-.09).addScaledVector(d,.86);P.kpoleR=V(0,0,1);P.kpoleL=V(0,0,1);
      P.footDir=V(0,0,1);P.pitch=0;P.toe=0;P.roll=Math.atan2(-up.x,up.y);   // feet on their edges
      P.elbowL=V(-.5,.05,.03);P.handL=V(-.5,.03,.34);P.epoleL=V(0,0,-1);   // the bottom forearm flat on the floor
      P.handR=pel.clone().addScaledVector(xb,.2).add(V(0,0,.05));P.epoleR=V(0,.3,-1);P.hand={R:'open',L:'flatz'};return P;}},
    ropepush:{cam:{t:[0,1.2,.15],d:3.3,q:[.8,.14],s:[0,.06],f:[1.25,.1]},show:[tPush,ropeR,ropeL,knobR,knobL,clip,cable],eq:'rope',pulley:PUSH,tempo:[[0,0,.3],[0,1,.9],[1,1,.4],[1,0,1.5]],pose(k){
      const P=spine([0,.96,-.03],10,false),d=nd(-.32,.55,.77).lerp(nd(-.08,-.96,.26),k).normalize(),eR=V(.2,1.115,.1),eL=mir(eR);
      const hR=eR.clone().addScaledVector(d,.32),hL=eL.clone().addScaledVector(V(-d.x,d.y,d.z),.32),mid=hR.clone().add(hL).multiplyScalar(.5);   // the rope ends spread at the bottom
      Object.assign(P,{handR:hR,handL:hL,elbowR:eR,elbowL:eL,clip:mid.clone().addScaledVector(V(PUSH[0],PUSH[1],PUSH[2]).sub(mid).normalize(),.18)});return legs(P,.16,0,[.2,0,1]);}},
    seatcalf:{cam:{t:[0,.55,.1],d:2.9,q:[.7,.18],s:[.05,.1],f:[1.5708,.12]},show:[scalf,kpad],eq:'scalf',tempo:[[0,0,.3],[0,1,1],[1,1,.6],[1,0,2]],pose(k){
      const th=lerp(-.3,.45,k),off=th=>V(0,.085*Math.cos(th)+.13*Math.sin(th),.085*Math.sin(th)-.13*Math.cos(th)),aR=V(.12,.1,.56).add(off(th));
      const P=spine([0,.56,-.12],8,false);P.footR=aR;P.footL=mir(aR);P.kpoleR=V(.1,1,.3);P.kpoleL=V(-.1,1,.3);P.footDir=V(0,0,1);P.pitch=th;P.toe=.06;
      P.kpad=V(0,.63+off(th).y-off(-.3).y,.33);P.track=aR;return arms(P,V(.29,.64,.33),nd(.4,-.6,-.4));}},
    slbridge:{cam:CAM.floor,show:[],eq:'none',hand:'flatz',tempo:[[0,0,.4],[0,1,1],[1,1,.8],[1,0,1.5]],pose(k){const nk=V(0,.12,-.45),pel=LV([0,.13,.04],[0,.40,0],k),yd=nk.clone().sub(pel).normalize();
      const P={pelvis:pel,neck:nk,fwd:V(0,-yd.z,yd.y)};P.track=pel;legs(P,.15,.40,[.1,1,.3]);
      const dl=nd(0,.3,1).lerp(yd.clone().negate().add(V(0,.3,0)).normalize(),k).normalize();P.footL=pel.clone().add(V(-.09,0,0)).addScaledVector(dl,.86);   // the free leg straight, in line with the thigh
      P.kpoleL=V(-.1,1,0);P.pitchL=-.7;P.pitchR=0;return arms(P,V(.24,.04,.08),nd(.3,-.2,0));}},
    revlunge:{cam:{t:[0,.9,-.2],d:3.4,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},show:[],eq:'none',hand:'open',tempo:DT2,pose(k){
      const pv=V(0,lerp(.92,.52,ss(0,1,k)),lerp(-.02,-.34,k)),P=spine([pv.x,pv.y,pv.z],lerp(2,6,k),false);
      P.footR=V(.12,.085,.02);P.footL=V(-.12,lerp(.085,.13,k)+.1*Math.sin(Math.PI*Math.min(1,k/.6))*(k<.6?1:0),lerp(0,-.8,ss(0,.7,k)));   // the back foot steps back in an arc
      P.kpoleR=V(.1,0,1);P.kpoleL=V(-.05,lerp(0,-1,k),lerp(1,.3,k)).normalize();P.footDir=V(0,0,1);P.pitchL=lerp(0,.9,ss(.3,1,k));P.pitchR=0;P.track=pv;return hips(P);}},
    jumpsquat:{cam:CAM.stand,show:[],eq:'none',loop:2.4,pose:keyed([[0,jsS],[.34,jsQ],[.45,jsM],[.57,jsJ],[.73,jsL],[.87,jsS],[1,jsS]])},
    jumplunge:{cam:CAM.stand,show:[],eq:'none',hand:'open',loop:2.4,pose:keyed([[0,jl('R')],[.08,jl('R')],[.25,jlAir],[.42,jl('L')],[.58,jl('L')],[.75,jlAir],[.92,jl('R')],[1,jl('R')]])},
    bicycle:{cam:CAM.floor,show:[],eq:'none',hand:'open',loop:2.2,pose(k){
      const s=Math.sin(2*Math.PI*k),a=32*Math.PI/180,pel=V(0,.12,.02),ax=V(0,Math.sin(a),-Math.cos(a)),fw=V(0,Math.cos(a),Math.sin(a)).applyAxisAngle(ax,.5*s);
      const P={pelvis:pel,neck:pel.clone().addScaledVector(ax,.5),fwd:fw},x=new T.Vector3().crossVectors(ax,fw),hc=P.neck.clone().addScaledVector(ax,.17);
      P.handR=hc.clone().addScaledVector(x,.11).addScaledVector(fw,-.03);P.handL=hc.clone().addScaledVector(x,-.11).addScaledVector(fw,-.03);P.epoleR=x.clone().add(V(0,.2,0));P.epoleL=x.clone().negate().add(V(0,.2,0));
      const bent=V(.12,.34,.26),out=V(.12,.22,.84);P.footR=out.clone().lerp(bent,ss(0,1,(s+1)/2));P.footL=mir(out.clone().lerp(bent,ss(0,1,(1-s)/2)));   // turning right brings the right knee in
      P.kpoleR=V(.1,1,0);P.kpoleL=V(-.1,1,0);P.footDir=V(0,0,1);P.pitch=-1.2;P.toe=.05;P.track=P.neck;return P;}},
    clappush:{cam:CAM.floor,show:[],eq:'none',loop:2.6,pose:keyed([[0,cpTop],[.3,cpLow],[.45,cpAir],[.55,cpAir],[.7,cpTop],[1,cpTop]])},
    wristcurl:{grip:'sup',cam:{t:[0,.62,-.25],d:2.6,q:[.7,.25],s:[.05,.12],f:[1.5708,.15]},show:[sideb,dbR,dbL],eq:'dbp',pose(k){
      const P=spine([0,.56,-.52],28,false);legs(P,.16,.02,[.2,.5,1]);fixed(P,V(.14,.63,-.36),nd(0,-.08,1));P.wristR=P.wristL=lerp(-.6,.55,k);return P;}},   // forearms on the thighs, the wrists do the work
    dbpress:{cam:{t:[0,1.3,.1],d:3.9,q:[.75,.14],s:[.12,.08],f:[1.5708,.08]},show:[dbR,dbL],eq:'dbp',tempo:[[0,0,.4],[0,1,1],[1,1,.3],[1,0,2]],pose:k=>arms(standing(STAND(1)),LV([.30,1.46,.06],[.17,1.98,.02],k),LV([.9,-.5,.2],[.8,-.2,.1],k).normalize())},
    ezcurl:{grip:'sup',cam:CAM.stand,show:[ez],eq:'ez',pose:k=>withBar(curlP(k))},
    nordic:{cam:{t:[0,.5,.15],d:3.4,q:[.6,.18],s:[.05,.1],f:[1.5708,.12]},show:[nord],eq:'none',tempo:[[0,0,.4],[0,1,3],[1,1,.3],[1,0,1.6]],pose(k){
      const al=lerp(0,72,k)*Math.PI/180,u=V(0,Math.cos(al),Math.sin(al)),pel=V(0,.07,0).addScaledVector(u,.46),P=kneel({pelvis:pel,neck:pel.clone().addScaledVector(u,.5),fwd:V(0,-Math.sin(al),Math.cos(al))},0);
      P.kpoleR=V(.1,-.3,1);P.kpoleL=V(-.1,-.3,1);const c=ss(.65,1,k),chest=P.neck.clone().addScaledVector(u,-.15).addScaledVector(P.fwd,.14);   // the hands come down to catch at the bottom
      P.handR=chest.clone().add(V(.08,0,0)).lerp(V(.22,.03,.62),c);P.handL=mir(P.handR);P.epoleR=V(1,-.2,-.3);P.epoleL=V(-1,-.2,-.3);P.hand='flatz';P.flatW=ss(.4,1,c);P.track=P.neck;return P;}},   // the hands open out flat as they reach for the floor
    woodchop:{cam:{t:[-.1,1.05,0],d:3.9,q:[.75,.14],s:[.1,.08],f:[1.5708,.08]},show:[lowT,cable,hdlR],eq:'chop',hand:'y',tempo:[[0,0,.3],[0,1,1.4],[1,1,.4],[1,0,1.8]],pose(k){
      const tw=lerp(-.55,.5,k),P=spine([0,.94,-.02],lerp(14,2,k),false);P.neck=P.pelvis.clone().add(Ry(P.neck.clone().sub(P.pelvis),tw));P.fwd=Ry(P.fwd,tw);
      legs(P,.24,0,[.25,0,1]);P.toe=.3;const h=V(-.34,.5,.14).lerp(V(.36,1.55,.22),ss(0,1,k));   // low by the left knee to high over the right shoulder
      // Both hands on one D-handle, the right one a little above and to the right, so each arm keeps its hand.
      P.handR=h.clone().add(V(.03,.04,0));P.handL=h.clone().add(V(-.03,-.04,0));P.epoleR=nd(.1,-1,-.3);P.epoleL=nd(-.1,-1,-.3);   /* elbows down and a little back all the way */P.track=h;return P;}},
    treadmill:{cam:{t:[0,1.05,0],d:3.9,q:[.75,.14],s:[.06,.08],f:[1.5708,.08]},show:[tread],eq:'none',hand:'open',loop:.72,pose(k){
      const ph=2*Math.PI*k,P=spine([0,1.07+.025*Math.cos(2*ph),-.04],9,false),deck=.245;
      const foot=p=>V(0,deck+.16*Math.max(0,-Math.sin(p)),.3*Math.cos(p));   // on the belt going back, then up and forward through the air
      P.footR=foot(ph).add(V(.1,0,0));P.footL=foot(ph+Math.PI).add(V(-.1,0,0));P.kpoleR=V(.1,0,1);P.kpoleL=V(-.1,0,1);P.footDir=V(0,0,1);P.pitchR=.35*Math.sin(ph+.6);P.pitchL=.35*Math.sin(ph+Math.PI+.6);P.toe=.05;
      const sm=shMid(P);P.handR=V(.2,sm.y-.3,sm.z+.1+.22*Math.cos(ph+Math.PI));P.handL=V(-.2,sm.y-.3,sm.z+.1+.22*Math.cos(ph));P.epoleR=V(.2,-.6,-1);P.epoleL=V(-.2,-.6,-1);P.track=P.footR;return P;}},
    negpull:{cam:CAM.hang,show:[pbar],eq:'none',hand:'x',tempo:[[0,0,.4],[0,1,.6],[1,1,.6],[1,0,4]],pose:k=>hangP(k,.40,nd(1,-.5,.2))}
  };
  /* stretches (the 5-minute stretch): held positions that breathe (a slow loop that eases a little
     deeper on each breath out), and cat-cow, which moves */
  const post=bx(.08,2.1,.08,M.frame),wall=bx(1.2,1.8,.06,std(0xe2e2e6,.9),[0,.9,.62]);
  scene.add(post,wall);
  const breath=k=>ss(0,1,.5-.5*Math.cos(2*Math.PI*k));   // 0 → 1 → 0 over one breath
  const MORE5={
    hipflexor:{cam:{t:[0,.6,0],d:3.3,q:[.75,.12],s:[.06,.08],f:[1.5708,.1]},show:[],eq:'none',hand:'open',loop:5,pose(k){
      const b=breath(k),pv=V(0,.5-.02*b,lerp(-.02,.07,b)),P=spine([pv.x,pv.y,pv.z],-3,false);   // hips ease forward
      P.footR=V(.12,.085,.44);P.footL=V(-.12,.1,-.48);P.kpoleR=V(.1,0,1);P.kpoleL=V(-.05,-1,.2).normalize();P.footDir=V(0,0,1);P.pitchR=0;P.pitchL=Math.PI;P.toe=.06;
      P.handR=V(.16,.56,.34);P.epoleR=V(.4,-.3,-.5);P.handL=V(-.12,1.56,.02);P.epoleL=V(-1,0,0);P.track=pv;return P;}},   // the stretched side's arm reaches up
    hamstretch:{cam:{t:[0,.3,.3],d:3.1,q:[.75,.25],s:[.05,.12],f:[1.5708,.2]},show:[],eq:'none',hand:'open',loop:5,pose(k){
      const a=lerp(28,46,breath(k))*Math.PI/180,pel=V(0,.13,0),P={pelvis:pel,neck:pel.clone().add(V(0,.5*Math.cos(a),.5*Math.sin(a))),fwd:V(0,-Math.sin(a),Math.cos(a))};
      P.footR=V(.11,.08,.86);P.kpoleR=V(.1,1,0);P.pitchR=-1.45;P.footL=V(.02,.07,.38);P.kpoleL=V(-1,.25,0);P.pitchL=-.4;P.footDir=V(0,0,1);P.toe=.05;   // the bent leg's sole against the straight one
      const reach=P.neck.clone().addScaledVector(P.fwd,.1).add(V(0,-.2,.45));P.handR=reach.clone().add(V(.15,0,0));P.handL=reach.clone().add(V(.05,0,0));P.epoleR=V(1,-.3,0);P.epoleL=V(-1,-.3,0);P.track=P.neck;return P;}},
    figure4:{cam:{t:[0,.25,0],d:3.0,q:[.95,.35],s:[.05,.2],f:[1.5708,.3]},show:[],eq:'none',hand:'open',loop:5,pose(k){
      const b=breath(k),P={pelvis:V(0,.11,0),neck:V(0,.12,-.5),fwd:V(0,1,0)},knee=V(-.1,.44,lerp(.22,.15,b));   // the left thigh drawn in, the right ankle over the left knee
      P.footL=knee.clone().add(V(-.02,.02,.34));P.kpoleL=V(-.1,1,.2);P.footR=knee.clone().add(V(.06,.07,0));P.kpoleR=V(1,.3,.1);P.footDir=V(0,0,1);P.pitchL=-.8;P.pitchR=-.2;P.toe=.1;
      P.handL=knee.clone().add(V(-.05,-.04,-.12));P.handR=knee.clone().add(V(.06,-.04,-.12));P.epoleR=V(1,.3,0);P.epoleL=V(-1,.3,0);P.track=knee;return P;}},
    quadstretch:{cam:{...CAM.stand,q:[.35,.14]},show:[],eq:'none',hand:'open',loop:5,pose(k){
      const b=breath(k),P=standing(STAND(2),.1),an=V(.11,.9-.02*b,lerp(-.12,-.16,b));
      // the knee straight down, a little behind the hip
      P.footR=an;P.kpoleR=V(0,-1,-.3).normalize();P.pitchR=2.3;P.footL=V(-.1,.085,0);P.pitchL=0;
      P.handR=an.clone().add(V(.03,.02,-.04));P.epoleR=V(.3,0,-1);P.handL=V(-.55,1.25,.08);P.epoleL=V(-.3,-1,0);P.track=an;return P;}},   // the heel to the seat, held by the hand; the other arm out for balance
    calfstretch:{cam:{t:[0,.9,.1],d:3.4,q:[-.25,.12],s:[.06,.08],f:[1.5708,.08]},   // from behind and to the side: the wall is in front of him
    show:[wall],eq:'none',hand:'flatz',loop:5,pose(k){
      const b=breath(k),pv=V(0,.88,lerp(.06,.12,b)),P=spine([pv.x,pv.y,pv.z],lerp(16,22,b),false);
      P.footL=V(-.12,.085,.3);P.kpoleL=V(-.1,0,1);P.footR=V(.12,.085,-.38);P.kpoleR=V(.1,0,1);P.footDir=V(0,0,1);P.pitchR=-.2;P.pitchL=0;P.toe=.08;   // the back heel stays down
      P.handR=V(.22,1.3,.565);P.handL=V(-.22,1.3,.565);P.epoleR=V(.6,-.8,0);P.epoleL=V(-.6,-.8,0);P.track=pv;return P;}},
    butterfly:{cam:{t:[0,.3,.1],d:3.0,q:[1.2,.3],s:[.05,.12],f:[1.5708,.25]},show:[],eq:'none',hand:'x',loop:5,pose(k){
      const a=lerp(8,24,breath(k))*Math.PI/180,pel=V(0,.13,-.02),P={pelvis:pel,neck:pel.clone().add(V(0,.5*Math.cos(a),.5*Math.sin(a))),fwd:V(0,-Math.sin(a),Math.cos(a))};
      P.footR=V(.05,.07,.32);P.footL=V(-.05,.07,.32);P.kpoleR=V(1,.25,0);P.kpoleL=V(-1,.25,0);P.footDir=V(0,0,1);P.pitch=-.3;P.rollR=-1.1;P.rollL=1.1;P.toe=0;   // soles together, knees out
      P.handR=V(.06,.12,.36);P.handL=V(-.06,.12,.36);P.epoleR=V(1,-.2,0);P.epoleL=V(-1,-.2,0);P.track=P.neck;return P;}},
    chestdoor:{cam:{t:[0,1.15,0],d:3.6,q:[2.2,.12],s:[3.08,.08],f:[1.5708,.08]},show:[post],eq:'post',hand:'flatz',loop:5,pose(k){
      const tw=-lerp(.05,.28,breath(k)),P=standing(STAND(2),.13);P.neck=P.pelvis.clone().add(Ry(P.neck.clone().sub(P.pelvis),tw));P.fwd=Ry(P.fwd,tw);   // turning away from the arm
      P.elbowR=V(.47,1.37,.03);P.handR=V(.47,1.65,.06);P.epoleR=V(0,-1,0);P.handL=V(-.24,.86,.04);P.epoleL=V(-.3,0,-1);P.post=V(.53,1.05,.08);P.track=P.neck;return P;}},
    latstretch:{cam:{t:[0,.85,.2],d:3.6,q:[.6,.14],s:[.06,.1],f:[1.5708,.1]},show:[post],eq:'post',hand:'y',loop:5,pose(k){
      const b=breath(k),pv=V(0,.82,lerp(-.22,-.3,b)),P=spine([pv.x,pv.y,pv.z],lerp(74,80,b),false);legs(P,.14,0,[.15,0,1]);P.toe=.1;   // hips back, arms long
      P.handR=V(.04,1.02,.62);P.handL=V(-.04,.96,.62);P.epoleR=V(.6,-.8,0);P.epoleL=V(-.6,-.8,0);P.post=V(0,1.05,.7);P.track=pv;return P;}},
    crossbody:{cam:CAM.stand,show:[],eq:'none',hand:'open',loop:5,pose(k){
      const b=breath(k),P=standing(STAND(2));P.handR=V(lerp(-.3,-.36,b),1.3,.2);P.epoleR=V(0,-.4,1);   // the right arm straight across, the left forearm pulling it in
      P.handL=V(-.02,1.27,.27);P.epoleL=V(-.3,-1,.2);P.track=P.handR;return P;}},
    tricepstretch:{cam:{t:[0,1.3,.1],d:3.6,q:[.9,.12],s:[.12,.08],f:[1.5708,.08]},show:[],eq:'none',hand:'open',loop:5,pose(k){
      const b=breath(k),P=standing(STAND(2));P.elbowR=V(.08,lerp(1.72,1.75,b),-.02);P.handR=V(.0,1.47,-.12);   // the elbow up by the head, the hand down the back
      P.handL=V(.06,lerp(1.72,1.75,b),.03);P.epoleL=V(-1,-.2,.2);P.track=P.elbowR;return P;}},
    childpose:{cam:CAM.floor,show:[],eq:'none',hand:'flat',loop:6,pose(k){
      const b=breath(k),pel=V(0,lerp(.33,.29,b),lerp(-.22,-.26,b)),u=nd(0,-.28,1),P={pelvis:pel,neck:pel.clone().addScaledVector(u,.5),fwd:nd(0,-1,-.28)};
      P.bend=.25;kneel(P,.04);P.kpoleR=V(.1,-1,.6);P.kpoleL=V(-.1,-1,.6);P.footR=V(.08,.06,-.36);P.footL=V(-.08,.06,-.36);   // sitting back on the heels, arms long on the floor
      P.handR=V(.24,.03,.72);P.handL=V(-.24,.03,.72);P.epoleR=V(1,.6,0);P.epoleL=V(-1,.6,0);P.hand='flatz';P.track=pel;return P;}},
    catcow:{cam:{t:[0,.45,0],d:3.2,q:[.25,.15],s:[.04,.1],f:[1.5708,.12]},show:[],eq:'none',hand:'flatz',loop:6,pose(k){
      const s=Math.sin(2*Math.PI*k),P=kneel({pelvis:V(0,.6,-.25),neck:V(0,.64,.25),fwd:V(0,-1,0)},-.25);P.kpoleR=V(.1,-1,.3);P.kpoleL=V(-.1,-1,.3);
      P.footR=V(.12,.06,-.66);P.footL=V(-.12,.06,-.66);P.bend=s>0?.5*s:.32*s;   // round the back up (cat), then let it sink (cow)
      P.handR=V(.2,.03,.22);P.handL=V(-.2,.03,.22);P.epoleR=V(1,.2,-.2);P.epoleL=V(-1,.2,-.2);P.track=P.neck;return P;}},
    downdog:{cam:{t:[0,.45,0],d:3.5,q:[.3,.15],s:[.04,.1],f:[1.5708,.12]},show:[],eq:'none',hand:'flat',loop:6,pose(k){
      const b=breath(k),pel=V(0,lerp(.9,.94,b),lerp(.06,.1,b)),hands=V(0,.03,-.5),u=hands.clone().sub(pel).normalize(),P={pelvis:pel,neck:pel.clone().addScaledVector(u,.5),fwd:V(0,u.z,-u.y)};   // hips up and back
      P.footR=V(.12,.12,.48);P.footL=V(-.12,.12,.48);P.kpoleR=V(.1,0,-1);P.kpoleL=V(-.1,0,-1);P.footDir=V(0,0,-1);P.pitch=.75;P.toe=.05;
      P.handR=V(.22,.03,-.5);P.handL=V(-.22,.03,-.5);P.epoleR=V(1,.2,.2);P.epoleL=V(-1,.2,.2);P.track=pel;return P;}},
    cobra:{cam:CAM.floor,show:[],eq:'none',hand:'flat',loop:5,pose(k){
      const b=breath(k),pel=V(0,.12,0),nk=V(0,lerp(.36,.42,b),lerp(-.4,-.37,b)),u=nk.clone().sub(pel).normalize(),P={pelvis:pel,neck:nk,fwd:V(0,-u.z,u.y).negate()};   // hips down, chest up
      P.footR=V(.1,.06,.86);P.footL=V(-.1,.06,.86);P.kpoleR=V(.1,-1,0);P.kpoleL=V(-.1,-1,0);P.footDir=V(0,0,1);P.pitch=.15;P.roll=Math.PI;P.toe=0;
      P.handR=V(.22,.03,-.36);P.handL=V(-.22,.03,-.36);P.epoleR=V(.4,.6,.6);P.epoleL=V(-.4,.6,.6);P.track=nk;return P;}}
  };
  Object.assign(EX,MORE,MORE2,MORE3,MORE4,MORE5);
  // The demo starts with the second half of the rep (it starts at the bottom, or in the hinge).
  for(const k of ['ohp','press','backext','kbswing'])EX[k].swap=true;
  // Hands that don't follow from the equipment: x/z grip a bar along that axis, flat = palm on the
  // floor with the fingers ahead (flatz: toward the feet), open = relaxed.
  for(const [k,h] of Object.entries({pullup:'x',chinup:'x',legraise:'x',invrow:'x',dip:'z',pushup:'flat',plank:'flat',diapush:'flat',pike:'flat',bridge:'flatz',superman:'open',crunch:'open'}))EX[k].hand=h;
  const ALL=[post,wall,tread,scalf,kpad,nord,lowT,flyR,flyL,cable2,hdlR,hdlL,prch,ez,hyper,lyb,bikeG,crankR,crankL,pedR,pedL,table,incl,sideb,pbar,dipst,lpm,sled,legm,roller,lever,tpad,step,tCurl,tRow,crowSt,mat,kb,plat,srack,flat,rack,seat,pd,tPush,tFace,bar,dbR,dbL,lat,cbar,cable,ropeR,ropeL,knobR,knobL,clip];
  const CLUTTER=new Set([rack,srack,plat,mat]);   // only what the body touches is drawn
  const paths={},marker=new T.Mesh(new T.SphereGeometry(.022,16,12),M.path);scene.add(marker);
  const pathPt=(ex,P)=>P.track||P.bar||P.kb||P.sled||P.roller||P.handR;
  function pathFor(k){if(paths[k])return paths[k];const ex=EX[k],pts=[];for(let i=0;i<=30;i++)pts.push(pathPt(ex,ex.pose(i/30)));
    const m=new T.Mesh(new T.TubeGeometry(new T.CatmullRomCurve3(pts),80,.006,6,false),M.path);scene.add(m);paths[k]=m;return m;}

  let distK=1,tyOff=0,host=null,cur=null,showPath=false,weight=80,view={az:.9,el:.3,taz:.9,tel:.3},drag=null,interactive=false;
  // A named camera: q (front quarter), s (side), f (front), b (back quarter), or auto: the view a
  // coach would draw it from, the side unless the movement opens out to the sides.
  const viewName=(ex,name)=>name==='auto'?'q':name;   // auto: the three-quarter view, as exercise posters use
  function viewFor(ex,name){const q=ex.cam.q,n=viewName(ex,name);if(n==='b')return [-q[0],q[1]];
    const v=(ex.cam[n]||q).slice();
    // A bar seen from the side is seen level and end on: from higher up it would seem to cut across the body.
    if(n==='s'&&['bar','ez','cbar','lat'].includes(ex.eq)){v[0]=Math.min(v[0],.06);v[1]=Math.min(v[1],.1);}
    return v;}
  function setView(name){const ex=EX[cur];if(!ex)return;const v=viewFor(ex,name);view.taz=v[0];view.tel=v[1];seeThrough(viewName(ex,name)==='s');}
  // Seen from the side, the near plates would cover the lifter: they turn see-through.
  const plateMats=Object.values(PM);plateMats.forEach(m=>{m.transparent=true;});
  function seeThrough(on){for(const m of plateMats){m.opacity=on?.28:1;m.depthWrite=!on;}}
  CV.addEventListener('pointerdown',e=>{if(!interactive)return;drag={x:e.clientX,y:e.clientY};CV.setPointerCapture(e.pointerId);});
  CV.addEventListener('pointermove',e=>{if(!drag)return;view.taz-=(e.clientX-drag.x)*.009;view.tel=Math.max(.02,Math.min(.95,view.tel+(e.clientY-drag.y)*.005));drag={x:e.clientX,y:e.clientY};});
  const endDrag=()=>{drag=null;};CV.addEventListener('pointerup',endDrag);CV.addEventListener('pointercancel',endDrag);
  let themeKey='';
  // One look everywhere, like a gym poster: a white studio where only the figure's shadow marks the floor.
  function applyTheme(){if(themeKey)return;themeKey='studio';
    scene.background.set(0xf4f4f6);scene.fog=null;floor.material=new T.ShadowMaterial({opacity:.14});grid.visible=false;
    hemi.color.set(0xffffff);hemi.groundColor.set(0xa9adb6);hemi.intensity=.7;key.intensity=1.6;fill.intensity=.45;rim.intensity=.25;R.toneMappingExposure=1;}
  function attach(el,k,path,w,vname,inter){
    applyTheme(el);
    if(!EX[k])k='bench';const changed=k!==cur;cur=k;host=el;showPath=path;weight=w||weight;interactive=!!inter;CV.style.cursor=inter?'grab':'';
    if(CV.parentNode!==el)el.appendChild(CV);
    const W=el.clientWidth||300,H=el.clientHeight||Math.round(W*.625);R.setSize(W,H,false);cam.aspect=W/H;cam.updateProjectionMatrix();distK=Math.pow(Math.max(1,1.5/(W/H)),.85)*(Number(el.dataset.zoom)||1);tyOff=Number(el.dataset.ty)||0;
    const ex=EX[k];ALL.forEach(o=>{o.visible=ex.show.indexOf(o)>=0&&!CLUTTER.has(o);});Object.keys(paths).forEach(p=>{paths[p].visible=false;});
    if(path)pathFor(k).visible=true;marker.visible=!!path;
    if(changed&&SK){SK.resetGrip();curEx=ex;setBody(ex.pose(0));}   // grips start from the start position
    seeThrough(viewName(ex,vname)==='s');
    const v=viewFor(ex,vname);if(changed){view.az=view.taz=v[0];view.el=view.tel=v[1];}else{view.taz=v[0];view.tel=v[1];}
    const t=ex.cam.t;key.position.set(t[0]+2.2,t[1]+4.2,t[2]+2.6);key.target.position.set(t[0],t[1],t[2]);
  }
  /* What the hands carry, as points with a radius (R and L for a dumbbell in each hand, both for
     anything held together), and the shifts that keep it out of the body: worked out once for each
     of NB slices of the rep (at most one new slice a frame), then blended. */
  const CARRY=new Set(['bar','cbar','lat','ez','kb','db1v','dbx','dbn','dbp']),NB=16,X1=V(1,0,0);let budget=0;
  const dbScale=()=>.85+Math.min(40,weight)*.006;
  // What's held goes through the hands: a bar between the two grips, a dumbbell held in both at their middle.
  function hold(ex,P,gr){if(!gr)return;const m=gr.R.c.clone().add(gr.L.c).multiplyScalar(.5);if(['bar','cbar','lat','ez'].includes(ex.eq))P.bar=m;P.held=m;}
  function carried(ex,P,ax){
    const S={R:[],L:[],both:[]},seg=(l,c,a,h0,h1,r,st)=>{for(let s=h0;s<=h1+1e-9;s+=st)l.push({p:c.clone().addScaledVector(a,s),r});},sc=dbScale();
    const db=(l,c,a)=>{seg(l,c,a,-.07*sc,.07*sc,.016*sc,.035*sc);seg(l,c,a,-.145*sc,-.07*sc,.062*sc,.0375*sc);seg(l,c,a,.07*sc,.145*sc,.062*sc,.0375*sc);};
    switch(ex.eq){
      case 'bar':seg(S.both,P.bar,X1,-.66,.66,.016,.03);break;
      case 'cbar':seg(S.both,P.bar,X1,-.22,.22,.017,.03);break;
      case 'lat':seg(S.both,P.bar,X1,-.55,.55,.015,.03);break;
      case 'ez':seg(S.both,P.bar,X1,-.5,.5,.014,.03);seg(S.both,P.bar,X1,-.395,-.365,.12,.03);seg(S.both,P.bar,X1,.365,.395,.12,.03);break;
      case 'kb':S.both.push({p:P.kb.clone(),r:.095});break;
      case 'db1v':db(S.both,P.held,Y);break;
      case 'dbx':db(S.both,P.held,ax?ax.R.c.clone().sub(ax.L.c).normalize():X1);break;
      default:for(const s of ['R','L'])db(S[s],ax?ax[s].c:P['hand'+s],ax?ax[s].ax:X1);
    }
    return S;
  }
  function shiftP(P,sR,sL){P.handR.add(sR);P.handL.add(sL);const m=sR.clone().add(sL).multiplyScalar(.5);if(P.bar)P.bar.add(m);if(P.kb)P.kb.add(m);}
  function shiftsAt(ex,b){
    const key=b+'|'+(['dbn','dbp','db1v','dbx'].includes(ex.eq)?Math.round(weight/5):0);ex._clr=ex._clr||{};
    if(key in ex._clr)return ex._clr[key];if(budget<=0)return null;budget--;
    const sR=V(0,0,0),sL=V(0,0,0);
    for(let it=0;it<4;it++){const P=ex.pose(b/NB);shiftP(P,sR,sL);const ax=setBody(P);hold(ex,P,ax);SK.skin();const S=carried(ex,P,ax);let moved=false;
      const a=SK.clearOf(S.both);if(a){sR.add(a);sL.add(a);moved=true;}
      for(const [s,v] of [['R',sR],['L',sL]]){const d=SK.clearOf(S[s]);if(d){v.add(d);moved=true;}}
      if(!moved)break;}
    return ex._clr[key]={R:sR,L:sL};
  }
  // A slice's shift blended with its neighbours', so a push eases in and out instead of snapping,
  // but never less than the slice itself needs.
  function shiftAt(ex,b){
    const at=j=>shiftsAt(ex,ex.loop?(j+NB)%NB:Math.max(0,Math.min(NB,j))),c=at(b);if(!c)return null;
    const out={R:V(0,0,0),L:V(0,0,0)};
    for(const s of ['R','L']){let w=0;for(const [j,wt] of [[b-1,.25],[b,.5],[b+1,.25]]){const v=at(j);if(v){out[s].addScaledVector(v[s],wt);w+=wt;}}
      out[s].divideScalar(w);const need=c[s].length(),have=out[s].length();if(have>1e-6&&have<need)out[s].multiplyScalar(need/have);}
    return out;
  }
  function frame(t){
    if(!host||!host.isConnected||!cur)return;const ex=EX[cur];
    // Every rep stops for a moment at each end, so the start and finish positions can be seen.
    if(!ex.loop&&!ex._tempo)ex._tempo=(ex.tempo||(RIG[cur]&&RIG[cur].tempo)||DT).map(([a,b,d])=>[a,b,a===b?Math.max(d,.35):d]);
    const k=ex.loop?(((t/ex.loop)%1)+1)%1:kAt({tempo:ex._tempo},t);curEx=ex;
    let P=ex.pose(k),ax=setBody(P);
    if(SK&&CARRY.has(ex.eq)){budget=G3pub.thumbing?99:1;const f=k*NB,b0=Math.min(NB-1,Math.floor(f)),u=f-b0,s0=shiftAt(ex,b0),s1=shiftAt(ex,b0+1),s=s0&&s1?{R:s0.R.clone().lerp(s1.R,u),L:s0.L.clone().lerp(s1.L,u)}:s0||s1;
      P=ex.pose(k);if(s)shiftP(P,s.R,s.L);ax=setBody(P);}
    if(SK)hold(ex,P,ax);
    if(ex.eq==='bar'){bar.position.copy(P.bar);loadPlates(bar,weight);}
    if(ex.eq==='dbn'||ex.eq==='dbp'){const sc=dbScale();for(const [d,h,s] of [[dbR,P.handR,'R'],[dbL,P.handL,'L']]){
      if(ax){d.position.copy(ax[s].c);d.quaternion.setFromUnitVectors(X1,ax[s].ax);}else{d.position.copy(h);d.rotation.set(0,ex.eq==='dbn'?Math.PI/2:0,0);}d.scale.setScalar(sc);}}
    if(ex.eq==='lat'){lat.position.copy(P.bar);place(cable,P.bar.clone().add(V(0,.05,0)),V(PULL[0],PULL[1],PULL[2]));}
    if(ex.eq==='cbar'){const pu=ex.pulley||PUSH;cbar.position.copy(P.bar);place(cable,P.bar.clone().add(V(0,.05,0)),V(pu[0],pu[1],pu[2]));}
    if(ex.eq==='dbx'){dbR.position.copy(P.held||P.handR);if(ax)dbR.quaternion.setFromUnitVectors(X1,ax.R.c.clone().sub(ax.L.c).normalize());dbR.scale.setScalar(dbScale());}   // held across, in both hands
    if(ex.eq==='db1v'){if(P.held)dbR.position.copy(P.held);else dbR.position.copy(P.handR).add(P.handL).multiplyScalar(.5);dbR.rotation.set(0,0,Math.PI/2);dbR.scale.setScalar(.85+Math.min(40,weight)*.006);}
    if(ex.eq==='kb'){kb.position.copy(P.kb);kb.quaternion.setFromUnitVectors(Y,P.kbDir.clone().negate());}
    if(ex.eq==='sled')sled.position.copy(P.sled);
    if(ex.eq==='bike'){const c=V(BC[0],BC[1],BC[2]);place(crankR,c,P.pedR);place(crankL,c,P.pedL);pedR.position.copy(P.pedR);pedL.position.copy(P.pedL);}
    if(ex.eq==='roller'){roller.position.copy(P.roller);place(lever,V(ex.axis[0],ex.axis[1],ex.axis[2]),P.roller.clone().add(V(.2,0,0)));}
    if(ex.eq==='rope'){place(ropeR,P.clip,P.handR);place(ropeL,P.clip,P.handL);knobR.position.copy(P.handR);knobL.position.copy(P.handL);clip.position.copy(P.clip);const pu=ex.pulley||FACE;place(cable,P.clip,V(pu[0],pu[1],pu[2]));}
    if(ex.eq==='cfly'){place(cable,P.handR,V(FLY[0],FLY[1],FLY[2]));place(cable2,P.handL,V(-FLY[0],FLY[1],FLY[2]));hdlR.position.copy(P.handR);hdlL.position.copy(P.handL);}
    if(ex.eq==='ez')ez.position.copy(P.bar);
    if(ex.eq==='scalf')kpad.position.copy(P.kpad);
    if(ex.eq==='post')post.position.copy(P.post);
    if(ex.eq==='chop'){const m=P.held||P.track;hdlR.position.copy(m);if(ax)hdlR.quaternion.setFromUnitVectors(Y,ax.R.c.clone().sub(ax.L.c).normalize());place(cable,m,LOW);}   // one handle in both hands, to the low pulley
    if(showPath)marker.position.copy(pathPt(ex,P));
    if(SK)SK.pulse(t);
    view.az+=(view.taz-view.az)*.12;view.el+=(view.tel-view.el)*.12;
    const c=ex.cam,tg=V(c.t[0],c.t[1]+tyOff,c.t[2]);
    const dd=c.d*distK*LENS;cam.position.set(tg.x+dd*Math.cos(view.el)*Math.cos(view.az),tg.y+dd*Math.sin(view.el),tg.z+dd*Math.cos(view.el)*Math.sin(view.az));cam.lookAt(tg);
    R.render(scene,cam);
    return ex.loop?null:phaseAt(ex,t);
  }
  // Which half of the rep is playing: half 0 or 1 in the catalog's order, how far through it (u),
  // how long it takes, or a pause (half null).
  function phaseAt(ex,t){
    const tp=ex._tempo,moves=tp.filter(p=>p[0]!==p[1]);if(moves.length<2)return null;
    const tot=tp.reduce((a,p)=>a+p[2],0);let tt=((t%tot)+tot)%tot,m=0;
    for(const [a,b,d] of tp){if(tt<=d){if(a===b)return {half:null,secs:moves.map(p=>p[2])[ex.swap?'reverse':'slice']()};
        const h=ex.swap?1-m:m;return {half:h,u:d?tt/d:1,secs:moves.map(p=>p[2])[ex.swap?'reverse':'slice']()};}
      tt-=d;if(a!==b)m++;}
    return null;
  }
  // How long one rep (or one loop) of a movement takes, in seconds.
  function period(k){const ex=EX[k];if(!ex)return 4;if(ex.loop)return ex.loop;if(!ex._tempo)ex._tempo=(ex.tempo||(RIG[k]&&RIG[k].tempo)||DT).map(([a,b,d])=>[a,b,a===b?Math.max(d,.35):d]);return ex._tempo.reduce((a,p)=>a+p[2],0);}
  // thumbing: making the little pictures for lists, when every slice of the rep is worked out at once.
  const G3pub={attach:attach,frame:frame,setView:setView,period,thumbing:false,detach(){host=null;},muscles(sel){if(SK)SK.muscles(sel);},body:SK,debug:{cam,R,scene,eq:{bar,dbR,dbL,lat,cbar,ez,kb}}};
  return G3pub;   // body and debug: for checking poses in a browser
})();
window.G3 = G3;
