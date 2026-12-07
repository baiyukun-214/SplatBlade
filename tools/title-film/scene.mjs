// The cameras, lighting and effects for Dawnstar's sixteen-second title film.
// Coordinates and times are fixed so that previews and the final encode match.
import * as T from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { buildSet } from './set.mjs';
import { buildHero } from './hero.mjs';
import { buildEnergy } from './energy.mjs';

const vec = (x,y,z) => new T.Vector3(x,y,z);
const fade = (a,b,t) => T.MathUtils.smoothstep(t,a,b);
const tau = Math.PI*2;

function heavens(scene) {
  const uniforms={clock:{value:0}};
  const sky=new T.Mesh(new T.SphereGeometry(250,36,24),new T.ShaderMaterial({
    uniforms, side:T.BackSide, depthWrite:false,
    vertexShader:`varying vec3 ray;
      void main(){ray=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
    fragmentShader:`varying vec3 ray; uniform float clock;
      float hash(vec2 p){vec3 a=fract(vec3(p.xyx)*.1031); a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
      float noise2(vec2 p){vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);
        return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+1.),u.x),u.y);}
      float fbm(vec2 p){float a=.52,s=0.;for(int i=0;i<5;i++){s+=a*noise2(p);p=mat2(1.83,1.1,-1.1,1.83)*p+3.7;a*=.49;}return s;}
      void main(){vec3 d=normalize(ray);float y=max(d.y,0.);
        vec2 uv=vec2(atan(d.x,-d.z),asin(d.y));
        vec3 dusk=mix(vec3(.25,.126,.085),vec3(.032,.062,.135),smoothstep(-.04,.29,d.y));
        vec3 color=mix(dusk,vec3(.009,.019,.052),smoothstep(.08,.95,y));
        vec2 q=uv*vec2(3.8,13.)+vec2(6.-clock*.011,12.);
        float shelf=fbm(q+fbm(q*1.8)*1.55);
        float cloud=smoothstep(.34,.67,shelf)*smoothstep(-.11,.10,d.y);
        color=mix(color,vec3(.036,.047,.085)+vec3(.102,.054,.035)*smoothstep(.52,.72,shelf),cloud*.66);
        color+=vec3(.20,.122,.074)*pow(max(0.,dot(d,normalize(vec3(.45,.20,-1.)))),18.);
        vec2 cell=uv*235.;float star=hash(floor(cell));
        color+=vec3(.65,.73,1.)*smoothstep(.95,1.,star)*exp(-21.*dot(fract(cell)-.5,fract(cell)-.5))*smoothstep(.09,.55,d.y)*(1.-.8*cloud);
        gl_FragColor=vec4(color,1.);}`
  }));
  sky.renderOrder=-100;scene.add(sky);
  return (t,eye)=>{sky.position.copy(eye);uniforms.clock.value=t;};
}

function starRing(scene) {
  const group=new T.Group();
  group.position.set(3,9,-32);group.scale.setScalar(1.62);group.rotation.set(-.32,.03,-.23);
  scene.add(group);
  const gold=new T.MeshBasicMaterial({color:0xffbe70,fog:false});
  const fine=new T.MeshBasicMaterial({color:0xffe3ae,fog:false});
  function band(radius,thickness,mat,count) {
    const rotor=new T.Group();
    for(let i=0;i<count;i++) {
      const arc=new T.Mesh(new T.TorusGeometry(radius,thickness,7,60,tau/count-.085),mat);
      arc.rotation.z=i*tau/count; rotor.add(arc);
    }
    group.add(rotor);return rotor;
  }
  const outer=band(4.15,.034,gold,3), inner=band(3.80,.019,fine,4);
  const orbit=band(4.05,.024,gold,2);
  orbit.rotation.x=1.08;
  const sparkGeo=new T.OctahedronGeometry(1,0);
  for(let i=0;i<72;i++) {
    const major=i%6===0, a=i*tau/72;
    const tick=new T.Mesh(sparkGeo,major?fine:gold);
    tick.position.set(4.02*Math.cos(a),4.02*Math.sin(a),0);
    tick.scale.set(major?.21:.070,major?.052:.020,.025);tick.rotation.z=a;outer.add(tick);
  }
  const star=new T.Mesh(sparkGeo,fine);star.scale.set(.12,.68,.10);group.add(star);
  const horizontal=star.clone();horizontal.rotation.z=Math.PI/2;horizontal.scale.y=.37;group.add(horizontal);
  return (t,charge)=>{
    const ignite=fade(11.82,12.8,t);
    const flash=Math.exp(-Math.pow((t-12.36)/.36,2));
    gold.color.setRGB(.16+ignite*1.65+flash*2,.103+ignite*.91+flash,.08+ignite*.29);
    fine.color.setRGB(.25+ignite*1.8+flash*3,.19+ignite*1.35+flash*2,.17+ignite*.67+flash);
    outer.rotation.z=t*.035+charge*.25;inner.rotation.z=-t*.045-charge*.3;
    orbit.rotation.y=.3+t*.095+ignite*.42; group.rotation.z=-.23+.05*Math.sin(t*.22);
    star.visible=horizontal.visible=t>11.9;
  };
}

function motes(scene) {
  const n=300, pos=new Float32Array(n*3), seed=new Float32Array(n*3);
  let rnd=19073;
  function next(){rnd=(Math.imul(1664525,rnd)+1013904223)>>>0;return rnd/4294967296;}
  for(let i=0;i<n;i++){seed[i*3]=(next()-.5)*25;seed[i*3+1]=next()*12;seed[i*3+2]=next()*48-31;}
  const geo=new T.BufferGeometry();geo.setAttribute('position',new T.BufferAttribute(pos,3));
  const points=new T.Points(geo,new T.ShaderMaterial({
    transparent:true,depthWrite:false,blending:T.AdditiveBlending,
    uniforms:{resolution:{value:900}},
    vertexShader:`uniform float resolution;void main(){vec4 p=modelViewMatrix*vec4(position,1.);gl_PointSize=clamp(resolution*.033/-p.z,1.2,11.);gl_Position=projectionMatrix*p;}`,
    fragmentShader:`void main(){vec2 q=gl_PointCoord*2.-1.;float d=dot(q,q);if(d>1.)discard;gl_FragColor=vec4(1.,.69,.32,.62*exp(-d*3.5));}`
  }));
  points.frustumCulled=false;scene.add(points);
  return (t,h)=>{points.material.uniforms.resolution.value=h;for(let i=0;i<n;i++){
    const k=i*3;pos[k]=seed[k]+.22*t+.30*Math.sin(t*.7+i);
    pos[k+1]=(seed[k+1]+t*(.14+.015*(i%9)))%12;pos[k+2]=seed[k+2]+.26*Math.sin(t*.5+i*.4);
  }geo.attributes.position.needsUpdate=true;};
}

function tipFlare(scene) {
  const field=document.createElement('canvas');field.width=field.height=192;
  const c=field.getContext('2d');
  const g=c.createRadialGradient(96,96,0,96,96,95);
  g.addColorStop(0,'#ffffe8');g.addColorStop(.04,'#fff6be');g.addColorStop(.12,'#ffd587ba');g.addColorStop(.4,'#f7aa4522');g.addColorStop(1,'#ee882200');
  c.fillStyle=g;c.fillRect(0,0,192,192);
  const tex=new T.CanvasTexture(field);tex.colorSpace=T.SRGBColorSpace;
  const mat=new T.SpriteMaterial({map:tex,blending:T.AdditiveBlending,depthWrite:false,fog:false});
  const halo=new T.Sprite(mat);scene.add(halo);
  const rays=new T.Group();
  for(let i=0;i<4;i++) {
    const ray=new T.Mesh(new T.OctahedronGeometry(1,0),new T.MeshBasicMaterial({color:0xffdc99,transparent:true,blending:T.AdditiveBlending,depthWrite:false}));
    ray.rotation.z=i*Math.PI/4;ray.scale.set(.009,i%2===0?.48:.22,.009);rays.add(ray);
  }
  scene.add(rays);
  return (point,cam,t,charge)=>{
    const energy=.6*charge+Math.exp(-Math.pow((t-12.34)/.31,2));
    halo.position.copy(point);halo.scale.setScalar(.16+energy*1.30);mat.opacity=Math.min(1,.14+energy);
    rays.position.copy(point);rays.quaternion.copy(cam.quaternion);rays.scale.setScalar(energy);
  };
}

export async function makeFilm(width,height) {
  const renderer=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true,powerPreference:'high-performance'});
  renderer.setSize(width,height,false); renderer.toneMapping=T.ACESFilmicToneMapping;renderer.toneMappingExposure=.85;
  renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFShadowMap;
  const scene=new T.Scene(), camera=new T.PerspectiveCamera(43,width/height,.075,310);
  scene.fog=new T.FogExp2(0x303d56,.017);
  const palette=new T.PMREMGenerator(renderer),room=new RoomEnvironment();
  scene.environment=palette.fromScene(room,.04).texture;scene.environmentIntensity=.16;
  palette.dispose();room.dispose();
  const ambient=new T.HemisphereLight(0x90a9df,0x3e343d,.35);scene.add(ambient);
  const key=new T.DirectionalLight(0xb7cefe,1.05);key.position.set(-10,16,-2);scene.add(key);
  key.castShadow=true;key.shadow.mapSize.set(2048,2048);key.target.position.set(0,1,-8);scene.add(key.target);
  Object.assign(key.shadow.camera,{left:-14,right:14,top:17,bottom:-16,near:.2,far:60});key.shadow.camera.updateProjectionMatrix();
  key.shadow.normalBias=.015;key.shadow.bias=-.0003;
  const rim=new T.DirectionalLight(0xffba73,1.75);rim.position.set(8,8,-13);scene.add(rim);
  const fill=new T.DirectionalLight(0xe2c7bf,.31);fill.position.set(4,3,9);scene.add(fill);
  const swordLight=new T.PointLight(0xffd598,0,10);scene.add(swordLight);
  const swordReflection=new T.PointLight(0xc2d5ff,2.8,8);swordReflection.position.set(1.5,3.4,-3);scene.add(swordReflection);
  const sky=heavens(scene),set=buildSet(scene),ring=starRing(scene),ash=await buildHero(scene),dust=motes(scene),glint=tipFlare(scene),energy=buildEnergy(scene);
  const rt=new T.WebGLRenderTarget(width,height,{type:T.HalfFloatType,samples:2});
  const composer=new EffectComposer(renderer,rt);composer.addPass(new RenderPass(scene,camera));
  composer.addPass(new UnrealBloomPass(new T.Vector2(width,height),.20,.43,1.30));composer.addPass(new OutputPass());
  const aim=new T.Vector3(),tip=new T.Vector3();
  const approach=new T.CatmullRomCurve3([vec(3.35,3.65,19),vec(1.72,2.92,11.3),vec(.35,2.20,3.95),vec(-.68,1.60,-.9)]);
  function frame(t) {
    const charge=fade(8.6,12.25,t)*(1-.73*fade(12.6,14.2,t));
    set(t,charge);ash.update(t,charge);ash.tip.getWorldPosition(tip);ring(t,charge);energy(t,tip);dust(t,height);
    if (t<6.25) {
      const k=t/6.25;
      camera.position.copy(approach.getPointAt(k));aim.set(-.8+.57*k,3.68-2.15*k,-8.1);
      camera.fov=48-4*k;
    } else if (t<12.32) {
      const k=(t-6.25)/6.07;
      camera.position.set(4.25-1.75*k,1.60+.30*k,-1.70+.48*k);
      aim.set(.62-.15*k,1.70+.56*fade(7.8,11.95,t),-6.05);
      camera.fov=37+12*fade(7.3,10.4,t);
    } else {
      const k=(t-12.32)/3.68;
      camera.position.set(.51-1.80*k,1.20+.70*k,-1.3+2.35*k);
      aim.set(.12-.55*k,2.86+.22*k,-10.4);
      camera.fov=51+4*k;
    }
    camera.lookAt(aim);camera.updateProjectionMatrix();camera.updateMatrixWorld();
    glint(tip,camera,t,charge);sky(t,camera.position);
    swordLight.position.copy(tip);swordLight.intensity=charge*1.9;
    composer.render(1/24);
  }
  return {canvas:renderer.domElement,frame};
}

// Plain neutral-light full-length, facial and three-quarter studies.
export async function makeStudy(width,height) {
  const renderer=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});
  renderer.setSize(width,height,false);renderer.toneMapping=T.ACESFilmicToneMapping;
  const scene=new T.Scene();scene.background=new T.Color('#343a43');
  const room=new RoomEnvironment();const pmrem=new T.PMREMGenerator(renderer);
  scene.environment=pmrem.fromScene(room,.045).texture;scene.environmentIntensity=.57;room.dispose();pmrem.dispose();
  scene.add(new T.HemisphereLight(0xf4f5fa,0x716464,1.0));
  const key=new T.DirectionalLight(0xffeddf,2.3);key.position.set(-4,6,3);scene.add(key);
  const rim=new T.DirectionalLight(0xc1d8ff,1.6);rim.position.set(3,4,-5);scene.add(rim);
  const ash=await buildHero(scene);
  const camera=new T.PerspectiveCamera(31,width/height,.1,50);
  return {canvas:renderer.domElement,frame(index) {
    ash.update(index===2?8:0,0);
    const x=index===1?1.70:index===2?4.6:1.25;
    camera.position.set(x,index===1?2.24:1.42,index===1?-4.48:index===2?-2.15:-.48);
    camera.lookAt(1.5,index===1?2.18:1.24,-6);
    renderer.render(scene,camera);
  }};
}
