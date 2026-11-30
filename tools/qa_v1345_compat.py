"""Linux-only actual previous-client payload compatibility; not native OS testing."""
import argparse,hashlib,os,subprocess,urllib.request,zipfile,json
from pathlib import Path
PINS={
 'windows':('MountainStill-v1.3.44-Windows-x86_64.zip',114670582,'786f923de3efe225c1ce9bcad01b899c9d90393ccf4a8b7e7c3ab29295a7ac77','.exe'),
 'macos':('MountainStill-v1.3.44-macOS-Universal.zip',141401936,'4530847778cdb12333b5e1a7fb64fd5f0211a828bacc09ca8282863c730a817f','.pck')}
def main():
 p=argparse.ArgumentParser();p.add_argument('candidate',type=Path);p.add_argument('workspace',type=Path);p.add_argument('--godot',required=True);a=p.parse_args()
 root=a.workspace.resolve();root.mkdir(parents=True,exist_ok=False);probe=Path(__file__).resolve().parents[1]/'tests/update_v1345_previous_client.gd'
 for platform,(name,size,sha,suffix) in PINS.items():
  archive=root/name
  with urllib.request.urlopen('https://github.com/lemoncat7/MountainStill/releases/download/v1.3.44/'+name,timeout=90) as src,archive.open('xb') as dst:
   while chunk:=src.read(1024*1024):dst.write(chunk)
  with archive.open('rb') as f:assert archive.stat().st_size==size and hashlib.file_digest(f,'sha256').hexdigest()==sha
  with zipfile.ZipFile(archive) as z:
   names=[n for n in z.namelist() if n.endswith(suffix)];assert len(names)==1
   payload=root/(platform+suffix);payload.write_bytes(z.read(names[0]))
  empty=root/platform;empty.mkdir();env=dict(os.environ,XDG_DATA_HOME=str(empty/'data'),XDG_CONFIG_HOME=str(empty/'config'),XDG_CACHE_HOME=str(empty/'cache'))
  result=subprocess.run([a.godot,'--headless','--path',str(empty),'--main-pack',str(payload),'--script',str(probe),'--',str(a.candidate.resolve()),platform],env=env,capture_output=True,text=True,timeout=90)
  output=result.stdout+result.stderr;(root/(platform+'.log')).write_text(output);print(output,flush=True)
  assert result.returncode==0 and 'SCRIPT ERROR:' not in output and '\nERROR:' not in output and 'PREVIOUS_CLIENT_V1345_PASS '+platform in output
 print('Actual v1.3.44 Windows/macOS payloads, stable/testing candidate manifests and PCK health: PASS (Linux headless only)')
if __name__=='__main__':main()
