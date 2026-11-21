"""Godot can exit 0 on script parse errors: check its diagnostics and test markers too."""
from pathlib import Path
import os
import subprocess
import sys

project = Path(__file__).resolve().parent.parent
binary = os.environ.get('GODOT_BIN', 'godot')
steps = [
    (['--headless', '--editor', '--path', str(project), '--import', '--quit'], None),
    (['--headless', '--path', str(project), '--script', 'tests/test_core.gd', '--', '--test-mode'], 'CORE:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_start_screen.tscn', '--', '--test-mode'], 'START SCREEN:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_loading.tscn', '--', '--test-mode'], 'LOADING:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_game_audio.tscn', '--', '--test-mode'], 'GAME AUDIO:'),
    (['--headless', '--path', str(project), '--script', 'tools/audit_art.gd', '--', '--test-mode'], 'ART AUDIT:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_vehicle_attributes.tscn', '--', '--test-mode'], 'VEHICLE ATTRIBUTES:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_collisions.tscn', '--', '--test-mode'], 'COLLISIONS:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_vehicle_stats_ui.tscn', '--', '--test-mode'], 'VEHICLE STATS UI:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_garage_redesign.tscn', '--', '--test-mode'], 'GARAGE REDESIGN:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly.tscn', '--', '--test-mode'], 'FRIENDLY:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly_field.tscn', '--', '--test-mode'], 'FRIENDLY FIELD:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly_pacing.tscn', '--', '--test-mode'], 'FRIENDLY PACING:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly_feedback.tscn', '--', '--test-mode'], 'FRIENDLY FEEDBACK:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly_full_race.tscn', '--', '--test-mode'], 'FRIENDLY FULL RACE:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_friendly_full_race.tscn', '--', '--test-mode', '--boost'], 'FRIENDLY FULL RACE:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_race_results.tscn', '--', '--test-mode'], 'RACE RESULTS:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_garage.tscn', '--', '--test-mode'], 'GARAGE:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_integration.tscn', '--', '--test-mode'], 'INTEGRATION:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_driving.tscn', '--', '--test-mode'], 'DRIVING:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_camera_framing.tscn', '--', '--test-mode'], 'CAMERA FRAMING:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_nitro.tscn', '--', '--test-mode'], 'NITRO:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_cloud_expansion.tscn', '--', '--test-mode'], 'CLOUD EXPANSION:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_aurora_run.tscn', '--', '--test-mode'], 'AURORA RUN:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_aurora_polish.tscn', '--', '--test-mode'], 'AURORA POLISH:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_cloud_polish.tscn', '--', '--test-mode'], 'CLOUD POLISH:'),
    (['--headless', '--path', str(project), '--fixed-fps', '60', 'res://tests/test_race_hud.tscn', '--', '--test-mode'], 'RACE HUD:'),
]
for args, marker in steps:
    try:
        result = subprocess.run([binary, *args], cwd=project, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=120)
    except subprocess.TimeoutExpired as exc:
        output = exc.stdout or b''
        print(output.decode(errors='replace') if isinstance(output, bytes) else output, flush=True)
        sys.exit('Test timed out; inspect diagnostics above.')
    print(result.stdout, end='', flush=True)
    bad_log = 'SCRIPT ERROR:' in result.stdout or 'ERROR:' in result.stdout
    if result.returncode != 0 or bad_log or (marker and marker not in result.stdout):
        sys.exit(1)
print('All framework checks passed.')
