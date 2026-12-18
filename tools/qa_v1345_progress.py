import os,json,hashlib,subprocess,time,shutil,zipfile,sys,ctypes
from pathlib import Path
from qa_exit_diagnostics import classify
import argparse,re
ap=argparse.ArgumentParser(description="Linux X11 progress upgrade integration; no native OS claims")
ap.add_argument('candidate',type=Path);ap.add_argument('workspace',type=Path)
for name in ['base44_dir','test8_dir','test8_release','save','template']:ap.add_argument('--'+name.replace('_','-'),type=Path,required=True)
ap.add_argument('--public-release',type=Path);ap.add_argument('--display',default=':91')
a=ap.parse_args();ROOT=a.workspace.resolve();ROOT.mkdir(exist_ok=False);repo=Path(__file__).resolve().parents[1];cand=a.candidate.resolve();out=ROOT/'results';out.mkdir()
ctypes.CDLL(None).prctl(36,1,0,0,0)
exe=ROOT/'harness';shutil.copyfile(a.template,exe);exe.chmod(0o755)
assert hashlib.sha256(exe.read_bytes()).hexdigest()=='729766fae804184c58ab5e9819ac42f81c6d5337588c3cd7ff66bb52c57cf986'
src=ROOT/'harness-src';src.mkdir();shutil.copyfile(repo/'tests/update_progress_harness.gd',src/'harness.gd')
project=(repo/'project.godot').read_text();project=re.sub('run/main_scene=.*','run/main_scene="res://harness.tscn"',project);project='\n'.join(x for x in project.splitlines() if not x.startswith('config/icon='));project=project.replace('[audio]','[audio]\ndriver/driver="Dummy"');project+='\n[debug]\nsettings/stdout/verbose_stdout=true\n';(src/'project.godot').write_text(project)
(src/'global_script_class_cache.cfg').write_text('list=[]\n')
(src/'harness.tscn').write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://harness.gd" id="1"]\n[node name="Harness" type="Node"]\nscript = ExtResource("1")\n')
env=dict(os.environ,MOUNTAIN_QA_ROOT=str(ROOT),XDG_DATA_HOME=str(ROOT/'pack-data'),XDG_CONFIG_HOME=str(ROOT/'pack-config'),XDG_CACHE_HOME=str(ROOT/'pack-cache'))
subprocess.run(['godot','--headless','--path',str(repo),'--script',str(repo/'tools/qa_progress_pack.gd')],env=env,check=True,capture_output=True)
target=json.load(open(cand/"MountainStill-update.json"))["version"]
assets=[]
for n in ['MountainStill-update.json','MountainStill-windows.pck','MountainStill-macos.pck']:
 f=cand/n;assets.append(dict(name=n,size=f.stat().st_size,state='uploaded',digest='sha256:'+hashlib.sha256(f.read_bytes()).hexdigest(),browser_download_url='https://github.com/lemoncat7/MountainStill/releases/download/v'+target+'/'+n))
release=dict(tag_name='v'+target,draft=False,prerelease='-' in target,assets=assets)
if a.public_release:release=json.load(open(a.public_release))
(out/'releases.json').write_text(json.dumps([release,json.load(open(a.test8_release))]))
pins={'44-windows':'786f923de3efe225c1ce9bcad01b899c9d90393ccf4a8b7e7c3ab29295a7ac77','44-macos':'4530847778cdb12333b5e1a7fb64fd5f0211a828bacc09ca8282863c730a817f','test8-windows':'17408a1b882ba631d1055acca792f81e0a6ceec01248af7a3e503a5e933b5358','test8-macos':'db1bcddd78543e23dba081769135c5e50858d1ddfe81c1e028653ab467ed5110'}
results=[]
modes=os.getenv('QA_MODES','44,test8,via8,fresh,new,corrupt,failure').split(',')
for mode in modes:
 for platform in os.getenv('QA_PLATFORMS','windows,macos').split(','):
  ver='44' if mode in ['44','via8','corrupt','failure'] else ('final' if mode in ['fresh','new'] else 'test8')
  case=out/(mode+'-'+platform);case.mkdir()
  archives=(a.base44_dir if ver=='44' else a.test8_dir) if ver!='final' else cand
  tag={'44':'v1.3.44','test8':'v1.3.45-test.8','final':'v1.3.45'}[ver]
  name=f'MountainStill-{tag}-'+('Windows-x86_64' if platform=='windows' else 'macOS-Universal')+'.zip';archive=archives/name
  archive_hash=hashlib.sha256(archive.read_bytes()).hexdigest()
  if ver!='final':assert archive_hash==pins[ver+'-'+platform]
  payload=out/(mode+'-'+platform+('.exe' if platform=='windows' else '.pck'))
  with zipfile.ZipFile(archive) as z:
   assert z.testzip() is None;names=[n for n in z.namelist() if n.endswith('.exe' if platform=='windows' else '.pck')];assert len(names)==1;payload.write_bytes(z.read(names[0]))
  home=case/'data';user=home/'godot/app_userdata/山隐 · Mountain Still';user.mkdir(parents=True)
  if mode!='new':
   for suffix in ['', '.bak']:shutil.copyfile(a.save,user/('cultivation_save.json'+suffix))
  updates=user/'updates';updates.mkdir();(updates/'preferences.cfg').write_text('[updates]\nauto_check=false\nchannel="stable"\n')
  old_version=tag[1:]
  if mode=='via8':
   old_version='1.3.45-test.8';old=a.test8_dir;m=json.load(open(old/'MountainStill-update.json'));record=m['packages'][platform]|{k:m[k] for k in ['schema','version','engine','bootstrap','save_schema']};record['platform']=platform;record['path']='user://updates/'+record['sha256']+'.pck';f=old/record['asset'];assert hashlib.sha256(f.read_bytes()).hexdigest()==record['sha256'];shutil.copyfile(f,updates/(record['sha256']+'.pck'));(updates/'active.json').write_text(json.dumps(record))
  (case/'config.json').write_text(json.dumps(dict(base_pack=str(payload),old_version=old_version,builtin=tag[1:],fail_boot=mode=='failure',target=target,new_install=mode=='new')))
  env=dict(os.environ,DISPLAY=a.display,LIBGL_ALWAYS_SOFTWARE='1',MESA_SHADER_CACHE_DIR=str(ROOT/'mesa-cache'),XDG_DATA_HOME=str(home),XDG_CONFIG_HOME=str(case/'config'),XDG_CACHE_HOME=str(case/'cache'),MOUNTAIN_QA_CASE=str(case),MOUNTAIN_QA_PLATFORM=platform,MOUNTAIN_QA_CANDIDATE=str(cand),MOUNTAIN_QA_RELEASES=str(out/'releases.json'),MOUNTAIN_QA_TRANSPORT=str(repo/'tests/update_progress_transport.gd'),MOUNTAIN_QA_KEY_HELPER=str(repo/'tools/qa_x11_key.py'),MOUNTAIN_QA_CORRUPT='1' if mode=='corrupt' else '0')
  exits=[]
  def launch(phase,done,crash=False):
   (case/'phase.json').write_text(str(phase));logpath=case/f'launch-{phase}.log'
   with logpath.open('w') as log:
    proc=subprocess.Popen([str(exe),'--verbose','--display-driver','x11','--rendering-method','gl_compatibility','--audio-driver','Dummy','--max-fps','60'],cwd=ROOT,env=env,stdout=log,stderr=subprocess.STDOUT)
    deadline=time.monotonic()+240
    marker=case/('crash.json' if crash else f'phase-{done}.json')
    while time.monotonic()<deadline:
     if (case/'failure.json').exists():raise RuntimeError((case/'failure.json').read_text())
     if marker.exists():break
     if proc.poll() is not None and proc.returncode!=0:raise RuntimeError(logpath.read_text())
     time.sleep(.2)
    else:proc.kill();raise RuntimeError(logpath.read_text())
    proc.wait(timeout=30);assert proc.returncode==0,(phase,proc.returncode)
    pid=json.load(open(marker))['pid'];code=0
    if pid!=proc.pid:
     end=time.monotonic()+30
     while time.monotonic()<end:
      got,status=os.waitpid(pid,os.WNOHANG)
      if got:code=os.waitstatus_to_exitcode(status);break
      time.sleep(.2)
     else:os.kill(pid,9);raise RuntimeError('Restart descendant failed to exit')
    assert code==(-9 if crash else 0),(pid,code)
    content=logpath.read_text()
    diagnostics=classify(content,collect_known=os.getenv('QA_DIAGNOSTIC')=='1')
    if diagnostics:(case/f'teardown-{phase}.json').write_text(json.dumps(diagnostics))
    exits.append(dict(parent_pid=proc.pid,parent_exit=proc.returncode,final_pid=pid,final_exit=code,audio_fallback='All audio drivers failed' in content))
  if mode in ['fresh','new']:launch(4,4);launch(5,5)
  elif mode=='corrupt':launch(0,0)
  elif mode=='failure':launch(0,1,True);launch(3,3)
  else:launch(0,1);launch(2,3)
  rows=[json.load(open(f)) for f in sorted(case.glob('phase-*.json'))];assert len({r['pid'] for r in rows})==len(rows)
  result=dict(case=case.name,passed=not bool(list(case.glob('teardown-*.json'))),functional_pass=True,processes=[r['pid'] for r in rows],exits=exits,checks=sum(len(r['checks']) for r in rows),archive_sha256=archive_hash,builtin=tag[1:],old_version=old_version,fixture_sha256=hashlib.sha256(Path(a.save).read_bytes()).hexdigest(),scope='Linux X11 export-template and XTest keyboard; production updater/store/bootstrap; platform/local-file response adapters; via8 prior active pointer prepared as fixture')
  results.append(result);(out/'results.json').write_text(json.dumps(results,indent=2));print(json.dumps(result),flush=True)
  for f in updates.glob('*.pck'):f.unlink()
  payload.unlink()
