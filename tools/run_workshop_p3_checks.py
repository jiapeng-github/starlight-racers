"""Capture the actual viewport and reject engine/shader errors as well as assertions."""
from pathlib import Path
import subprocess, json, sys
ROOT=Path(__file__).resolve().parents[1]
log=ROOT/'builds/workshop-p3-capture.log'
if '--check-log' not in sys.argv:
    with log.open('w') as stream:
        result=subprocess.run(['/Applications/Godot.app/Contents/MacOS/Godot','--path',str(ROOT),'tests/capture_workshop_p3.tscn'],stdout=stream,stderr=subprocess.STDOUT)
    if result.returncode:raise SystemExit(result.returncode)
content=log.read_text()
assert 'P3_AUDIT ' in content, 'Capture did not finish'
assert not any(marker in content for marker in ['ERROR:', 'SCRIPT ERROR', 'SHADER ERROR', 'instances leaked', 'leaked at exit']), 'Engine errors: inspect '+str(log)
report=json.loads((ROOT/'docs/previews/garage-v2/p3/audit.json').read_text())
assert not report['errors'],report['errors']
assert len(report['captures'])==4
assert len(list((ROOT/'docs/previews/garage-v2/p3/frames').glob('*.png')))==48
print('P3_CHECKS_PASSED: engine log, four aspect ratios, selection/gestures and 48 rotation frames')
