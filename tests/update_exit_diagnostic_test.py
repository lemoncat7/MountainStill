import sys,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from qa_exit_diagnostics import classify
S='''Godot Engine v4.6.3
QA_PROCESS phase=0 pid=42
WARNING: ObjectDB instances leaked at exit
ERROR: 1 resources still in use at exit.
Leaked instance: AudioStreamPlaybackWAV:123 - Reference count: 1
Leaked instance: AudioStreamWAV:456 - Reference count: 1
Resource still in use: res://assets/audio/music.wav (AudioStreamWAV)
Orphan StringName: Music (static: 0, total: 2)
'''
class ExitDiagnostics(unittest.TestCase):
 def test_clean(self):self.assertEqual(classify('Godot Engine v4.6.3\n'),[])
 def test_strict_still_fails(self):
  with self.assertRaises(ValueError):classify(S)
 def test_record_not_pass(self):
  d=classify(S,collect_known=True);self.assertFalse(d[0]['strict_teardown_pass']);self.assertIsNone(d[0]['pid'])
 def test_additional_same_type_fails(self):
  with self.assertRaises(ValueError):classify(S+'Leaked instance: AudioStreamWAV:789 - Reference count: 1\n',collect_known=True)
 def test_reference_count_change_fails(self):
  with self.assertRaises(ValueError):classify(S.replace('count: 1','count: 2'),collect_known=True)
 def test_other_resource_fails(self):
  with self.assertRaises(ValueError):classify(S.replace('music.wav','equip.wav'),collect_known=True)
 def test_unrelated_audio_error_fails(self):
  with self.assertRaises(ValueError):classify(S+'ERROR: Condition "status < 0" is true.\n',collect_known=True)
 def test_interleaved_banner(self):
  text=S.replace('Leaked instance: AudioStreamPlaybackWAV','Godot Engine v4.6.3\nTextServer: Added interface Dummy\nLeaked instance: AudioStreamPlaybackWAV')
  self.assertFalse(classify(text,collect_known=True)[0]['strict_teardown_pass'])
 def test_two_in_one_block_fails(self):
  with self.assertRaises(ValueError):classify(S+S.replace('WARNING: ObjectDB instances leaked at exit\n',''),collect_known=True)
 def test_diagnostic_block_counts(self):self.assertEqual(len(classify(S+S.replace('pid=42','pid=43'),collect_known=True)),2)
if __name__=='__main__':unittest.main()
