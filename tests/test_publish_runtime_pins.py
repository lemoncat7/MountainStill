import copy,hashlib,tempfile,unittest,zipfile
from pathlib import Path
from rebuild_v1345_artifact import verify_runtime_pins
class Pins(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name)
  self.pins={}
  for key,label,member in [('windows','Windows-x86_64','MountainStill/MountainStill.exe'),('macos','macOS-Universal','山隐 · Mountain Still.app/Contents/Resources/山隐 · Mountain Still.pck')]:
   archive='MountainStill-v1.3.45-'+label+'.zip'
   with zipfile.ZipFile(self.root/archive,'w') as z:z.writestr(member,b'payload')
   self.pins[key]={'archive':archive,'member':member,'sha256':hashlib.sha256(b'payload').hexdigest()}
   file='MountainStill-'+key+'.pck';(self.root/file).write_bytes(b'payload');self.pins[key+'-update']={'file':file,'sha256':hashlib.sha256(b'payload').hexdigest()}
 def test_complete(self):verify_runtime_pins(self.root,self.pins)
 def test_empty(self):
  with self.assertRaises(RuntimeError):verify_runtime_pins(self.root,{})
 def test_missing(self):
  self.pins.pop('macos')
  with self.assertRaises(RuntimeError):verify_runtime_pins(self.root,self.pins)
 def test_wrong_path(self):
  self.pins['windows']['member']='wrong'
  with self.assertRaises(RuntimeError):verify_runtime_pins(self.root,self.pins)
 def test_changed_bytes(self):
  (self.root/'MountainStill-macos.pck').write_bytes(b'changed')
  with self.assertRaises(RuntimeError):verify_runtime_pins(self.root,self.pins)
