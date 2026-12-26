// Draws the app's own 3D food pictures: dart run tool/food_3d.dart <folder> <name> <name>…
// ignore_for_file: type=lint
// Small ray marcher: draws 3D food (and the robot) as transparent PNGs.
import 'dart:io'; import 'dart:math' as m; import 'dart:typed_data';
class V { final double x,y,z; const V(this.x,this.y,this.z);
 V operator+(V o)=>V(x+o.x,y+o.y,z+o.z); V operator-(V o)=>V(x-o.x,y-o.y,z-o.z); V operator*(double s)=>V(x*s,y*s,z*s);
 double dot(V o)=>x*o.x+y*o.y+z*o.z; double get len=>m.sqrt(dot(this)); V get n=>this*(1/len);
 V rx(double a){final c=m.cos(a),s=m.sin(a);return V(x,y*c-z*s,y*s+z*c);} V ry(double a){final c=m.cos(a),s=m.sin(a);return V(x*c+z*s,y,-x*s+z*c);} V rz(double a){final c=m.cos(a),s=m.sin(a);return V(x*c-y*s,x*s+y*c,z);}
 V cross(V o)=>V(y*o.z-z*o.y,z*o.x-x*o.z,x*o.y-y*o.x);}
V rgb(int c)=>V(m.pow((c>>16&255)/255,2.2).toDouble(),m.pow((c>>8&255)/255,2.2).toDouble(),m.pow((c&255)/255,2.2).toDouble());
class H { final double d; final int mat; const H(this.d,this.mat); }
class Mat { final V Function(V p) col; final double gloss; Mat(this.col,[this.gloss=.25]); }
Mat flat(int c,[double g=.25]){final v=rgb(c);return Mat((_)=>v,g);}
double hash(double x,double y,double z){final s=m.sin(x*127.1+y*311.7+z*74.7)*43758.5453;return s-s.floorToDouble();}
double noise(V p){final xi=p.x.floorToDouble(),yi=p.y.floorToDouble(),zi=p.z.floorToDouble();double f(double t)=>t*t*(3-2*t);final u=f(p.x-xi),v=f(p.y-yi),w=f(p.z-zi);
 double l(double a,double b,double t)=>a+(b-a)*t; double h(int i,int j,int k)=>hash(xi+i,yi+j,zi+k);
 return l(l(l(h(0,0,0),h(1,0,0),u),l(h(0,1,0),h(1,1,0),u),v),l(l(h(0,0,1),h(1,0,1),u),l(h(0,1,1),h(1,1,1),u),v),w);}
double fbm(V p)=>noise(p)*.6+noise(p*2.1)*.3+noise(p*4.3)*.1;
V mix(V a,V b,double t){t=t.clamp(0.0,1.0);return a*(1-t)+b*t;}
double ss(double a,double b,double x){final t=((x-a)/(b-a)).clamp(0.0,1.0);return t*t*(3-2*t);}
double sph(V p,double r)=>p.len-r;
double ell(V p,V r){final k0=V(p.x/r.x,p.y/r.y,p.z/r.z).len,k1=V(p.x/(r.x*r.x),p.y/(r.y*r.y),p.z/(r.z*r.z)).len;return k1==0?-m.min(r.x,m.min(r.y,r.z)):k0*(k0-1)/k1;}
double box(V p,V b,double r){final q=V(p.x.abs()-b.x+r,p.y.abs()-b.y+r,p.z.abs()-b.z+r);return V(m.max(q.x,0),m.max(q.y,0),m.max(q.z,0)).len+m.min(m.max(q.x,m.max(q.y,q.z)),0)-r;}
double cap(V p,V a,V b,double r){final pa=p-a,ba=b-a;final h=(pa.dot(ba)/ba.dot(ba)).clamp(0.0,1.0);return (pa-ba*h).len-r;}
double cyl(V p,double r,double h,double e){final dx=m.sqrt(p.x*p.x+p.z*p.z)-r+e,dy=p.y.abs()-h+e;return m.min(m.max(dx,dy),0)+m.sqrt(m.pow(m.max(dx,0),2)+m.pow(m.max(dy,0),2))-e;}
double tor(V p,double R,double r){final q=m.sqrt(p.x*p.x+p.z*p.z)-R;return m.sqrt(q*q+p.y*p.y)-r;}
double smin(double a,double b,double k){final h=m.max(k-(a-b).abs(),0)/k;return m.min(a,b)-h*h*k*.25;}
double smax(double a,double b,double k)=>-smin(-a,-b,k);
class Scene { final H Function(V) f; final List<Mat> mats; final double pitch,yaw,zoom,cy; Scene(this.f,this.mats,{this.pitch=.55,this.yaw=0,this.zoom=1.35,this.cy=0}); }
H u(List<H> l){var b=l.first;for(final h in l){if(h.d<b.d)b=h;}return b;}
// ---- dishes ----
H bowl(V p,{double r=1,int out=0,int food=1,double level=.18}){ // half-sphere bowl, open top at y=0
 final shell=smax(m.max((p.len-r),-(p.len-(r-.09))),p.y,.05); final rim=tor(p,r-.045,.06); final foot=cyl(p+const V(0,.98,0),.42,.1,.04);
 final f=smax(p.len-(r-.07),p.y+level,.04); return u([H(m.min(m.min(shell,rim),foot),out),H(f,food)]);}
Mat soup(int a,int b,[double g=.7]){final x=rgb(a),y=rgb(b);return Mat((p)=>mix(x,y,ss(.35,.65,fbm(p*3.2))),g);}
Scene dip(int a,int b,List<int> bits,{int bowlCol=0xF4F1EE,double swirl=1}){final A=rgb(a),B=rgb(b);
 return Scene((p){final f=p+const V(0,.18,0);final ang=m.atan2(p.z,p.x),rad=m.sqrt(p.x*p.x+p.z*p.z);final h=swirl*.04*m.sin(ang+rad*9)*ss(.85,.2,rad);
  final l=[bowl(p,level:.16-h)];for(var i=0;i<bits.length*7;i++){final an=i*2.4,ra=.12+.6*m.sqrt(hash(i*1.0,3,1));final c=V(m.cos(an)*ra,-.13,m.sin(an)*ra);l.add(H(ell((p-c).ry(i*1.0),V(.075,.025,.045)),2+i%bits.length));}
  return u(l);},[flat(bowlCol,.6),Mat((p)=>mix(A,B,ss(.4,.7,fbm(p*2.5))),.6),for(final b in bits)flat(b,.3)],pitch:.8,cy:-.3,zoom:1.25);}
final scenes=<String,Scene>{
 'seekh_kabab':(){H one(V p,double seed){final q=p;final t=q.x;final rr=.25+.028*m.sin(t*13+seed)+.02*noise(q*7+V(seed,0,0));final d=(cap(q,const V(-.82,0,0),const V(.82,0,0),rr))*.8;
   return u([H(d,0),H(cap(q,const V(-1.5,0,0),const V(1.35,0,0),.035),1)]);}
  return Scene((p){final q=p.rz(-.0);return u([one((q-const V(0,-.02,.36)).ry(.05),1),one((q-const V(.08,.02,-.36)).ry(-.04),5),
   for(var i=0;i<3;i++)H(tor((q-V(-.62+i*.62,.36,.02)).rx(.35).rz(.2*i),.2,.035),2),
   for(var i=0;i<4;i++)H(ell((q-V(-.35+i*.32,.33,i.isEven ? 0.25:-.2)).ry(i*1.3),const V(.16,.03,.08)),3)]);},
  [Mat((p)=>mix(rgb(0x8A3F1C),rgb(0x4A1E0C),ss(.45,.75,fbm(p*4))),.45),flat(0xD9B98A,.3),flat(0xE7B3D0,.5),flat(0x4CA83D,.4)],pitch:.75,yaw:-.6,zoom:1.6);}(),
 'tikka_boti':(){const c=[0,2,0,3,0,2,0];return Scene((p){H one(V q,double s){final l=<H>[H(cap(q,const V(-1.6,0,0),const V(1.45,0,0),.035),1)];for(var i=0;i<7;i++){final x=-1.02+i*.34;final a=q-V(x,0,0);
    if(c[i]==0){l.add(H((box(a.rx(i*1.1+s).ry(.2),const V(.19,.29,.27),.1)-.05*noise(a*6+V(i*3.0,s,0)))*.75,0));}else{l.add(H(box(a.rx(i*.9+s),V(.05,.27,.25),.05),c[i]));}}return u(l);}
   return u([one(p-const V(0,0,.42),0),one(p-const V(.1,.02,-.42),2)]);},
  [Mat((p)=>mix(mix(rgb(0xE4622A),rgb(0xB8330F),ss(.3,.6,fbm(p*3))),rgb(0x3E1408),ss(.6,.78,fbm(p*5+const V(4,0,0)))),.5),flat(0xD9B98A,.3),flat(0x54A83A,.6),flat(0xE8C6DC,.5)],pitch:.75,yaw:-.6,zoom:1.62);}(),
 'samosa':(){double one(V p){final n1=const V(0,.38,.92).n,n2=const V(.86,.42,-.42).n,n3=const V(-.86,.42,-.42).n;var d=smax(smax(p.dot(n1)-.42,p.dot(n2)-.42,.16),p.dot(n3)-.42,.16);d=smax(d,-p.y-.36,.16);return d-.045*noise(p*3.5);}
  return Scene((p){final a=(p-const V(-.5,0,.1)).ry(.5),b=(p-const V(.62,-.02,-.35)).ry(-.5);return u([H(one(a)*.8,0),H(one(b)*.8,0)]);},
  [Mat((p)=>mix(rgb(0xF0B04C),rgb(0xB8661C),ss(.38,.72,fbm(p*3.3))),.4)],pitch:.42,zoom:1.82,cy:.12);}(),
 'gulab_jamun':Scene((p)=>u([bowl(p,level:.28),H(sph(p-const V(-.36,-.02,.2),.36),2),H(sph(p-const V(.38,-.02,.22),.36),2),H(sph(p-const V(0,-.02,-.4),.36),2),H(sph(p-const V(.02,.42,.02),.34),2),
   for(var i=0;i<6;i++)H(ell((p-V(-.12+.06*i,.74-.012*(i-2.5)*(i-2.5),.1+.05*(i%2))).ry(i*1.0),const V(.05,.02,.03)),3)]),
  [flat(0xF4F1EE,.6),soup(0xD98A2B,0xC06A14,.9),Mat((p)=>mix(rgb(0x7A2F10),rgb(0x53190A),ss(.4,.7,fbm(p*3))),.9),flat(0x8CC152,.3)],pitch:.62,cy:-.05,zoom:1.35),
 'raita':dip(0xFBFAF3,0xEEF0E0,[0x4CA83D,0x7CC36A]),'mint_chutney':dip(0x5FA83A,0x3F7F22,[0x2F6A1C,0x86C95A]),'garlic_sauce':dip(0xFFF6DA,0xF5E3B0,[0x5BA845]),'red_sauce':dip(0xD5301C,0xA81A0C,[0x7E1208]),
 'daal':dip(0xF2B632,0xD98E16,[0x3E9A34,0xB3261A],bowlCol:0x3A3F4B,swirl:.6),'nihari':dip(0x9A3412,0x5E1B08,[0x4CA83D,0xF2C14E],bowlCol:0x3A3F4B,swirl:.6),'soup':dip(0xF3C35A,0xE09B2C,[0xFFE27A,0x4CA83D,0xFFF6E0],swirl:.4),'kheer':dip(0xFFF4DC,0xF6E2B8,[0x9CCB62,0xC78A4A],bowlCol:0xB9653A),'saag':dip(0x4E8F2C,0x2F6418,[0xF7E9A0,0x79B94F],bowlCol:0x3A3F4B),
 'karahi':Scene((p){final l=<H>[];final r=1.15;final q=V(p.x,p.y*1.5,p.z);l.add(H(smax(m.max(q.len-r,-(q.len-(r-.1))),q.y,.05)*.62,0));l.add(H(tor(p,r-.05,.06),0));
   l.add(H(smax(q.len-(r-.07),q.y+.22,.04)*.62,1));for(final s in [-1,1])l.add(H(tor((p-V(s*1.27,.02,0)).rx(.25),.2,.055),0));
   for(var i=0;i<7;i++){final an=i*2.399+.4,ra=i==0 ? 0.0 : 0.32+.3*hash(i*1.0,2,2);final c=V(m.cos(an)*ra,-.08,m.sin(an)*ra);l.add(H((ell((p-c).ry(i*1.7),const V(.27,.17,.2))-.05*noise((p-c)*6))*.7,2));}
   for(var i=0;i<4;i++){final an=i*1.6+.9;l.add(H(cap(p,V(m.cos(an)*.25,.12,m.sin(an)*.25),V(m.cos(an+.5)*.62,.06,m.sin(an+.5)*.62),.035),3));}
   for(var i=0;i<7;i++){final an=i*2.1;l.add(H(ell((p-V(m.cos(an)*.42,.09,m.sin(an)*.42)).ry(i*1.0),const V(.09,.02,.05)),4));}return u(l);},
  [flat(0x33363F,.6),soup(0xD2451A,0xA32A0A,.8),Mat((p)=>mix(rgb(0xE07B32),rgb(0x9A3A12),ss(.35,.7,fbm(p*4))),.6),flat(0x3E9A34,.7),flat(0x6CC04A,.4)],pitch:.78,cy:-.2,zoom:1.6),
 'roti':Scene((p){final q=p;return u([for(var i=0;i<3;i++)(){final a=q-V(i*.03,-.16+i*.14,0);final rad=m.sqrt(a.x*a.x+a.z*a.z);final h=.05*noise(V(a.x*2.6+i*5,1,a.z*2.6))*ss(1.15,.8,rad);return H((cyl(a-V(0,h,0),1.12+.03*noise(V(m.atan2(a.z,a.x)*2+i,0,0)),.055,.05))*.8,0);}()]);},
  [Mat((p){final n=fbm(V(p.x*3.4,p.y*2,p.z*3.4));return mix(mix(rgb(0xF1D3A0),rgb(0xDFAE6B),ss(.4,.6,n)),rgb(0x8A4B1E),ss(.63,.74,n));},.12)],pitch:.72,zoom:1.45),
 'naan':(){return Scene((p){H one(V a,double s){final q=V(a.x*(1+.32*a.z*.6),a.y,a.z);var h=.0;for(var i=-2;i<=2;i++){h+=-.05*m.exp(-m.pow((q.x-i*.26)*13,2))*ss(1.0,.7,q.z.abs());}
   final d=ell(q,const V(.86,.17,1.2));return H((d-h*-1*.0-(h)+.02*noise(q*4+V(s,0,0)))*.6,0);} return one((p).ry(.75),0);},
  [Mat((p){final n=fbm(V(p.x*3.6,p.y,p.z*3.6));return mix(mix(rgb(0xF6DDAF),rgb(0xE5B26A),ss(.35,.6,n)),rgb(0x9A5420),ss(.66,.78,n));},.2),flat(0xFFFFFF)],pitch:.8,zoom:1.4);}(),
 'spring_rolls':Scene((p){double one(V a)=>(smax(cap(a,const V(-.72,0,0),const V(.72,0,0),.26),a.x.abs()-.86,.12)-.03*noise(a*4)-.02*m.sin((a.x+m.atan2(a.y,a.z)*.12)*16).abs()*.4)*.75;
   return u([H(one((p-const V(0,-.2,.32)).ry(.06)),0),H(one((p-const V(.04,-.2,-.32)).ry(-.05)),0),H(one((p-const V(0,.26,0)).ry(.1)),0)]);},
  [Mat((p)=>mix(rgb(0xF2B24A),rgb(0xB8621A),ss(.38,.7,fbm(p*3.4))),.4)],pitch:.6,yaw:-.6,zoom:1.4),
 'finger_fish':Scene((p){double one(V a,double s)=>(box(a,const V(.8,.2,.24),.14)-.07*noise(a*7+V(s,0,0)))*.7;
   return u([H(one((p-const V(0,-.2,.34)).ry(.08),1),0),H(one((p-const V(.03,-.2,-.32)).ry(-.07),2),0),H(one((p-const V(0,.26,0)).ry(.2),3),0),H(ell((p-const V(.95,-.2,.75)).ry(.5),const V(.24,.2,.2)),1)]);},
  [Mat((p)=>mix(rgb(0xF0A63A),rgb(0xB55A14),ss(.35,.68,fbm(p*6))),.25),flat(0xFFE14A,.5)],pitch:.6,yaw:-.6,zoom:1.45),
 'lassi':Scene((p){final rad=.5+.12*p.y;final R=m.sqrt(p.x*p.x+p.z*p.z);final body=smax((R-rad)*.95,p.y.abs()-.95,.06);final milk=ell(p-const V(0,.93,0),V(.56,.17,.56))-.03*noise(p*6);
   return u([H(body,0),H(tor(p-const V(0,.94,0),.6,.05),0),H(milk*.8,1),for(var i=0;i<6;i++)H(ell((p-V(m.cos(i*2.4)*.2,1.1,m.sin(i*2.4)*.2)).ry(i*1.0),const V(.07,.025,.045)),2)]);},
  [Mat((p){final b=(p.y*7).floor().isEven&&p.y.abs()<.5;return b?rgb(0xE9A23B):rgb(0xC97B2A);},.9),flat(0xFFFBEF,.4),flat(0x8CC152,.3)],pitch:.35,zoom:1.5,cy:.05),
 'soda_bottle':Scene((p){final R=m.sqrt(p.x*p.x+p.z*p.z);final y=p.y;double r=y<.35 ? 0.44-.03*ss(-.9,-.6,-(y+.2).abs()):.44-.27*ss(.35,.95,y);final b=smax((R-r)*.8,(y+.05).abs()-1.1,.12);
   return u([H(b,0),H(m.max((R-.462)*.9,(y+.25).abs()-.33),1),H(cyl(p-const V(0,1.12,0),.2,.12,.04),2),H(tor(p-const V(0,-.25,0),.0,.0)+9,3)]);},
  [Mat((p)=>p.y>.55?mix(rgb(0x3A1712),rgb(0x9C6A55),ss(.55,.95,p.y)):rgb(0x34120C),.95),Mat((p){final w=(p.y+.25).abs();return w>.22?rgb(0xFFFFFF):rgb(0x2FA86B);},.5),flat(0x2FA86B,.6),flat(0)],pitch:.22,zoom:1.5),
 'brownie':Scene((p)=>u([H(box(p-const V(0,-.22,0),const V(.95,.36,.8),.09)-.025*noise(p*7),0),H((box(p-const V(0,.2,0),const V(.95,.1,.8),.08)-.05*noise(p*2.5))*.85,1),H((ell(p-const V(.92,0,.3),const V(.07,.3,.14))),1),H(ell(p-const V(-.4,-.02,.8),const V(.13,.3,.07)),1),
   for(var i=0;i<5;i++)H((ell((p-V(-.55+.27*i,.35,(i.isEven ? 0.3:-.3))).ry(i*1.2),const V(.15,.09,.1))-.02*noise(p*9)),2)]),
  [Mat((p)=>mix(rgb(0x6B3418),rgb(0x3C1A0A),ss(.4,.65,fbm(p*6))),.15),flat(0x3A1608,.9),flat(0xD9A066,.3)],pitch:.5,yaw:-.55,zoom:1.5),
 'mithai':(){const c=[0xFFF1D6,0xF49A2C,0x86C65A,0xF7B6C6,0xFFE08A,0xFFF1D6];return Scene((p)=>u([H(cyl(p-const V(0,-.5,0),1.25,.06,.05),0),
    for(var i=0;i<6;i++)H(box((p-V(i<5?m.cos(i*1.257+.5)*.68:0,i<5?-.24:-.2,i<5?m.sin(i*1.257+.5)*.68:0)).ry(-i*1.257),const V(.27,.2,.27),.05),1+i),
    H(sph(p-const V(0,.22,0),.27),7),for(var i=0;i<5;i++)H(ell((p-V(m.cos(i*1.257+.5)*.68,-.03,m.sin(i*1.257+.5)*.68)).ry(i*1.0),const V(.1,.025,.05)),8)]),
  [flat(0xF1F0F4,.7),for(final x in c)flat(x,.2),flat(0xF2A11E,.4),flat(0x5E9C2F,.2)],pitch:.75,zoom:1.4,cy:-.2);}(),
 'chowmein':Scene((p){final f=p-const V(0,-.2,0);final n=.07*m.sin(f.x*16+5*noise(f*2.2))*1+.06*m.sin(f.z*15+6*noise(f*2.4+const V(3,0,0)));final mound=(ell(f,const V(.88,.5,.88))-n)*.42;
   return u([H(bowl(p,level:.3).d,bowl(p,level:.3).mat==0?0:1),H(p.y<.03?m.max(mound,p.len-.9):mound,1),for(var i=0;i<9;i++)H(ell((p-V(m.cos(i*2.4)*(.15+.06*i),.33-.028*i,m.sin(i*2.4)*(.15+.06*i))).ry(i*1.1).rz(.4),const V(.17,.05,.07)),2+i%3)]);},
  [flat(0xD8232F,.7),Mat((p)=>mix(rgb(0xF6C65A),rgb(0xD08A24),ss(.35,.7,fbm(p*5))),.45),flat(0x4CA83D,.5),flat(0xF0622D,.5),flat(0xA5522A,.4)],pitch:.6,cy:-.15,zoom:1.35),
 'biryani':(){final gr=<V>[];return Scene((p){final f=p-const V(0,-.18,0);final cell=.13;final g=V((f.x/cell).roundToDouble(),0,(f.z/cell).roundToDouble());
   var d=ell(f,const V(.95,.48,.95));final n=m.sin(f.x*24+4*noise(f*3))*m.sin(f.z*24+4*noise(f*3+const V(5,0,0)));d=(d-.045*n)*.45;final b=bowl(p,level:.3);
   return u([H(b.d,b.mat==0?0:1),H(p.y<.03?m.max(d,p.len-.9):d,1),H((ell((p-const V(-.18,.36,.12)).rz(.5).ry(.3),const V(.36,.2,.24))-.05*noise(p*6))*.75,2),H((ell((p-const V(.36,.26,-.2)).rz(-.4),const V(.3,.18,.22))-.05*noise(p*6))*.75,2),
    H(ell((p-const V(.3,.3,.42)).rz(-.3),const V(.2,.16,.2)),3),for(var i=0;i<5;i++)H(ell((p-V(m.cos(i*1.9)*.55,.2,m.sin(i*1.9)*.55)).ry(i*1.0),const V(.13,.03,.07)),4)]);},
  [flat(0x2F6FB5,.7),Mat((p){final n=fbm(p*2.6);return mix(mix(rgb(0xFFF6DF),rgb(0xF9B52E),ss(.42,.55,n)),rgb(0xE2701A),ss(.62,.75,n));},.3),Mat((p)=>mix(rgb(0xC65A22),rgb(0x7A2A0C),ss(.35,.7,fbm(p*4))),.6),flat(0xFFF3E0,.6),flat(0x3E9A34,.4)],pitch:.6,cy:-.15,zoom:1.35);}(),
 'robot':(){ // face left empty: the apps draw eyes and smile on it, so it can blink and talk
  return Scene((p){final h=p-const V(0,.62,0);final head=box(h,const V(1.0,.66,.62),.44);final face=smax(box(h-const V(0,0,-.2),const V(.84,.5,.56),.36),-(h.z+.0)-.0-10,.02);
   final body=p.y<.3?smax(ell(p-const V(0,-.86,0),const V(.68,.82,.56)),p.y+.22,.14):9.0;final belt=0.0;
   return u([H(head,0),H(face,1),H(box(V(p.x.abs(),p.y,p.z)-const V(1.02,.62,.02),const V(.12,.27,.25),.1),2),H(cyl(p-const V(0,1.3,0),.26,.09,.06),2),H(cap(p,const V(0,1.3,0),const V(0,1.58,0),.045),3),H(sph(p-const V(0,1.66,0),.12),4),
    H(cyl(p-const V(0,-.12,0),.3,.14,.05),3),H(body,0),
    H(ell((V(p.x.abs(),p.y,p.z)-const V(.86,-.78,.02)).rz(.36),const V(.18,.5,.2)),2),
    H(cyl((p-const V(0,-.72,-.53)).rx(m.pi/2-.02),.2,.06,.04),4),
   ]);},[flat(0xF3F5FB,.8),Mat((p)=>mix(rgb(0x123449),rgb(0x07161F),(V(p.x,p.y-.62,0).len)),.55),flat(0xC4C9DA,.6),flat(0x9AA1B8,.5),flat(0xE21B4A,.8)],pitch:.0,zoom:1.95,cy:-.02);}(),
};
var N=256,AA=2;
Uint8List render(Scene s){final out=Uint8List(N*N*4);final l1=const V(-.55,.95,-.75).n,l2=const V(.8,.25,-.5).n;
 V inv(V v)=>v.rx(s.pitch).ry(-s.yaw); final dir=inv(const V(0,0,1)),L=inv(l1),L2=inv(l2);
 for(var j=0;j<N;j++)for(var i=0;i<N;i++){var c=const V(0,0,0);var a=0.0;for(var k=0;k<AA*AA;k++){final x=((i+(k%AA+.5)/AA)/N*2-1)*s.zoom,y=(1-(j+(k~/AA+.5)/AA)/N*2)*s.zoom;
  final o=inv(V(x,y,-5))+V(0,s.cy,0);var t=2.0;H h=const H(9,0);var hit=false;for(var n=0;n<110;n++){h=s.f(o+dir*t);if(h.d<.0015){hit=true;break;}t+=h.d;if(t>8)break;}
  if(!hit)continue;final p=o+dir*t;const e=.003;double f(double x,double y,double z)=>s.f(p+V(x,y,z)).d;final nn=V(f(e,0,0)-f(-e,0,0),f(0,e,0)-f(0,-e,0),f(0,0,e)-f(0,0,-e)).n;
  final mt=s.mats[h.mat],col=mt.col(p);double sh=1,tt=.05;for(var n=0;n<22;n++){final d=s.f(p+nn*.01+L*tt).d;sh=m.min(sh,5*d/tt);if(sh<.02)break;tt+=d.clamp(.03,.25);if(tt>2.4)break;}sh=sh.clamp(0.0,1.0);
  var ao=0.0;for(var n=1;n<=3;n++){ao+=(n*.09-s.f(p+nn*(n*.09)).d)/n;}ao=(1-ao*2.0).clamp(.35,1.0);
  final dif=(nn.dot(L)*.75+.25).clamp(0.0,1.0)*(.35+.65*sh),fill=(nn.dot(L2)*.5+.5);final hv=(L-dir).n;final sp=m.pow(m.max(nn.dot(hv),0),50)*mt.gloss*sh*.9;final hv2=(L2-dir).n;final sp2=m.pow(m.max(nn.dot(hv2),0),24)*mt.gloss*.16;final fr=m.pow(1-(-nn.dot(dir)).clamp(0.0,1.0),3)*.22;
  c=c+col*(dif*1.55+.32*fill*ao+.22*ao)+const V(1,1,1)*(sp+sp2)+(col*.6+const V(.4,.38,.45)*.5)*(fr*ao);a+=1;}
  if(a>0){int q(double v)=>(m.pow((v/a).clamp(0.0,1.0),1/2.2)*255).round();final z=(j*N+i)*4;out[z]=q(c.x);out[z+1]=q(c.y);out[z+2]=q(c.z);out[z+3]=(a/(AA*AA)*255).round();}}
 return out;}
int crc(List<int> d){var c=0xFFFFFFFF;for(final b in d){c^=b;for(var k=0;k<8;k++){c=c&1!=0?0xEDB88320^(c>>>1):c>>>1;}}return c^0xFFFFFFFF;}
void png(String path,Uint8List px){final raw=BytesBuilder();for(var j=0;j<N;j++){raw.addByte(1);final r=j*N*4;for(var i=0;i<N*4;i++){raw.addByte((px[r+i]-(i>=4?px[r+i-4]:0))&255);}}
 final o=BytesBuilder()..add([137,80,78,71,13,10,26,10]);void ch(String t,List<int> d){final b=[...t.codeUnits,...d];o.add((ByteData(4)..setUint32(0,d.length)).buffer.asUint8List());o.add(b);o.add((ByteData(4)..setUint32(0,crc(b))).buffer.asUint8List());}
 ch('IHDR',[...(ByteData(8)..setUint32(0,N)..setUint32(4,N)).buffer.asUint8List(),8,6,0,0,0]);ch('IDAT',ZLibCodec(level:9).encode(raw.toBytes()));ch('IEND',[]);File(path).writeAsBytesSync(o.toBytes());}
void main(List<String> a){final q=Platform.environment["DRAFT"]!=null;if(q){N=100;AA=1;}final names=a.length>1?a.sublist(1):scenes.keys;for(final n in names){final w=Stopwatch()..start();png('${a[0]}/$n.png',render(scenes[n]!));print('$n ${w.elapsedMilliseconds}');}}
