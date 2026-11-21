"""Encode actual Godot Aurora driving captures, without staging or retouching.

Run once capture is complete:
  Blender -b -P tools/encode_aurora_review.py
Or encode one completed folder:
  Blender -b -P tools/encode_aurora_review.py -- comet
Or preserve a new refinement review beside the original:
  Blender -b -P tools/encode_aurora_review.py -- --source docs/previews/aurora-polish/after/video-frames --output docs/previews/aurora-polish/after comet

Input: builds/aurora-video/{comet,rover}/frame-*.png, 1280 x 720, 10 fps.
Output: docs/previews/aurora-run/drive-{comet,rover}.mp4 and verification JSON.
This script does not generate source images, change the camera, add overlays,
interpolate frames, grade colour, or manufacture a successful driving outcome.
"""
from pathlib import Path
import argparse
import hashlib
import json
import re
import struct
import sys

import bpy

ROOT = Path(__file__).resolve().parents[1]
FPS = 10
SIZE = (1280, 720)
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
parser = argparse.ArgumentParser(description='Encode unretouched Godot Aurora frame sequences and verify the MP4.')
parser.add_argument('--source', default='builds/aurora-video', help='Parent of the comet/rover capture folders; project-relative, absolute, or res:// path.')
parser.add_argument('--output', default='docs/previews/aurora-run', help='Output folder; project-relative, absolute, or res:// path.')
parser.add_argument('vehicles', nargs='*', help='Optional comet and/or rover; defaults to both.')
options = parser.parse_args(args)
vehicles = options.vehicles or ['comet', 'rover']
if any(vehicle not in ['comet', 'rover'] for vehicle in vehicles):
    parser.error('Expected comet or rover as vehicle names')
if len(vehicles) != len(set(vehicles)):
    parser.error('List each vehicle at most once')


def project_path(value):
    path = Path(value.removeprefix('res://')).expanduser()
    return path if path.is_absolute() else ROOT / path


SOURCE = project_path(options.source)
OUT = project_path(options.output)


def validated_frames(vehicle):
    folder = SOURCE / vehicle
    manifest_path = folder / 'manifest.json'
    if not manifest_path.is_file():
        raise FileNotFoundError('Capture manifest is not ready: ' + str(manifest_path))
    capture = json.loads(manifest_path.read_text())
    expected_count = int(capture.get('frame_count', 0))
    if not capture.get('completed_window') or expected_count <= 0:
        raise ValueError('Capture window has not completed: ' + str(manifest_path))
    if capture.get('vehicle') != vehicle or capture.get('fps') != FPS:
        raise ValueError('Capture identity or frame rate mismatch: ' + str(manifest_path))
    if tuple(capture.get('resolution', [])) != SIZE:
        raise ValueError('Capture resolution mismatch: ' + str(manifest_path))
    candidates = list(folder.glob('frame-*.png'))
    if not candidates:
        raise FileNotFoundError('Godot captures are not ready: ' + str(folder))
    numbered = []
    for frame in candidates:
        match = re.fullmatch(r'frame-(\d+)\.png', frame.name)
        if not match:
            raise ValueError('Unrecognised frame name: ' + str(frame))
        numbered.append((int(match[1]), frame))
    numbered.sort()
    # A shorter new run leaves old higher-numbered PNGs behind. Its completed
    # manifest is authoritative; never append that stale tail to the new clip.
    ignored_tail = max(0, len(numbered) - expected_count)
    numbered = numbered[:expected_count]
    indices = [index for index, _ in numbered]
    if indices != list(range(expected_count)):
        raise ValueError('Missing or duplicate capture frame: ' + str(folder))
    entries = capture.get('frames', [])
    if len(entries) != expected_count:
        raise ValueError('Manifest frame list/count mismatch: ' + str(manifest_path))
    for (_, frame), entry in zip(numbered, entries):
        if Path(entry['file']).name != frame.name or entry.get('image_error', 0) != 0:
            raise ValueError('Manifest frame failed or mismatched: ' + str(frame))
        if frame.stat().st_mtime_ns > manifest_path.stat().st_mtime_ns:
            raise ValueError('Capture is being overwritten; wait for its new manifest: ' + str(folder))
    digest = hashlib.sha256()
    for index, frame in numbered:
        data = frame.read_bytes()
        if data[:8] != b'\x89PNG\r\n\x1a\n' or data[12:16] != b'IHDR':
            raise ValueError('Not a PNG image: ' + str(frame))
        if struct.unpack_from('>II', data, 16) != SIZE:
            raise ValueError('Capture must be 1280 x 720: ' + str(frame))
        digest.update(frame.name.encode('utf-8'))
        digest.update(hashlib.sha256(data).digest())
    return [frame for _, frame in numbered], digest.hexdigest(), {
        'manifest': str(manifest_path),
        'frame_count': expected_count,
        'source_description': capture.get('source', ''),
        'completed_window': capture['completed_window'],
        'rescues': capture.get('rescues'),
        'ignored_stale_tail_frames': ignored_tail,
    }


# Validate all requested sources before encoding, so an absent second capture
# does not produce an apparently complete two-car review.
inputs = {vehicle: validated_frames(vehicle) for vehicle in vehicles}
OUT.mkdir(parents=True, exist_ok=True)
for vehicle in vehicles:
    frames, source_digest, capture_info = inputs[vehicle]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.sequence_editor_create()
    strip = scene.sequence_editor.strips.new_image(
        'Unretouched Godot gameplay: ' + vehicle,
        str(frames[0]), channel=1, frame_start=1)
    for frame in frames[1:]:
        strip.elements.append(frame.name)
    strip.frame_final_duration = len(frames)
    scene.frame_start = 1
    scene.frame_end = len(frames)
    scene.render.resolution_x, scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100
    scene.render.fps = FPS
    scene.render.fps_base = 1
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.render.image_settings.file_format = 'FFMPEG'
    scene.render.ffmpeg.format = 'MPEG4'
    scene.render.ffmpeg.codec = 'H264'
    scene.render.ffmpeg.constant_rate_factor = 'HIGH'
    scene.render.ffmpeg.audio_codec = 'NONE'
    movie_path = OUT / ('drive-' + vehicle + '.mp4')
    scene.render.filepath = str(movie_path)
    bpy.ops.render.render(animation=True)

    decoded = scene.sequence_editor.strips.new_movie(
        'Encoded movie verification', str(movie_path), channel=2, frame_start=1)
    assert decoded.frame_duration == len(frames), (
        vehicle, 'Decoded frame count mismatch', decoded.frame_duration, len(frames))
    actual_size = (decoded.elements[0].orig_width, decoded.elements[0].orig_height)
    assert actual_size == SIZE, (vehicle, 'Decoded resolution mismatch', actual_size)
    # Save one decoded midpoint to allow a visual check against its source PNG.
    middle = (len(frames) - 1) // 2
    scene.render.image_settings.file_format = 'PNG'
    scene.frame_set(middle + 1)
    decoded_path = OUT / ('drive-' + vehicle + '-decoded-check.png')
    scene.render.filepath = str(decoded_path)
    bpy.ops.render.render(write_still=True)
    report = {
        'vehicle': vehicle,
        'source': 'Actual Godot driving frames; no camera or image alterations',
        'source_directory': str(SOURCE / vehicle),
        'first_frame': frames[0].name,
        'last_frame': frames[-1].name,
        'frames': len(frames),
        'fps': FPS,
        'resolution': list(SIZE),
        'duration_seconds': len(frames) / FPS,
        'audio': 'silent; source is a PNG sequence',
        'source_sequence_sha256': source_digest,
        'capture_manifest': capture_info,
        'movie': str(movie_path),
        'movie_bytes': movie_path.stat().st_size,
        'decoded_frame_count': decoded.frame_duration,
        'decoded_check': str(decoded_path),
        'decoded_check_source': str(frames[middle]),
        'colour_pipeline': 'Blender Standard, look None, exposure 0, gamma 1',
    }
    (OUT / ('drive-' + vehicle + '-video.json')).write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print('AURORA_VIDEO_VERIFIED', vehicle, len(frames), 'frames, 10 fps, 1280 x 720, silent', flush=True)
