"""Classify the measured historical Linux exit diagnostic; never call it a pass."""
import re

def classify(text, *, collect_known=False):
    if 'SCRIPT ERROR:' in text or 'PROGRESS_FAIL' in text:
        raise ValueError('Runtime assertion or script error')
    diagnostics=[]
    # Parent teardown and restarted child stdout may interleave at the banner.
    # Bound by diagnostic starts, not banners; require exact objects per block.
    for segment in re.split(r'(?m)(?=^WARNING: ObjectDB instances leaked)',text):
        errors=[x for x in segment.splitlines() if x.startswith('ERROR:')]
        leaked=re.findall(r'Leaked instance: ([^:]+):[0-9]+ - Reference count: ([0-9]+)',segment)
        if not (errors or leaked or 'ObjectDB instances leaked' in segment):continue
        paths=re.findall(r'Resource still in use: (.+)',segment)
        names=re.findall(r'Orphan StringName: (.*?) \(',segment)
        known=(len(errors)==1 and '1 resources still in use at exit' in errors[0]
               and sorted(leaked)==[('AudioStreamPlaybackWAV','1'),('AudioStreamWAV','1')]
               and paths==['res://assets/audio/music.wav (AudioStreamWAV)'] and names==['Music'])
        if not known or not collect_known:raise ValueError('Exit diagnostic requires review: '+str(errors))
        # Shared stdout cannot reliably attribute an interleaved block to a PID.
        pid=None
        diagnostics.append({'phase':int(pid[1]) if pid else None,'pid':int(pid[2]) if pid else None,
                            'errors':errors,'objects':leaked,'paths':paths,'strict_teardown_pass':False})
    return diagnostics
