"""Local Android test helper. No uninstall, save clearing, or remote upload."""
import argparse
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = 'com.family.starlightracers'


def run(args):
    result = subprocess.run(args, capture_output=True, text=True, timeout=120)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip())
    return result.stdout.strip()


def select_device(output, requested=None):
    devices = {}
    for line in output.splitlines():
        fields = line.split()
        if len(fields) >= 2 and fields[1] in ('device', 'offline', 'unauthorized'):
            devices[fields[0]] = fields[1]
    if requested:
        if devices.get(requested) != 'device':
            raise ValueError('指定设备未连接或未授权；请检查 USB 调试授权。')
        return requested
    ready = [serial for serial, state in devices.items() if state == 'device']
    if len(ready) != 1:
        raise ValueError('需要恰好一台已授权设备，或使用 --serial 指定；当前状态：' + str(devices))
    return ready[0]


def summarize(data):
    if data.get('schema') != 1:
        raise ValueError('不支持的性能报告 schema')
    meta = data['metadata']
    driving = data['phases']['driving']
    reasons = []
    def number(value):
        return isinstance(value, (float, int)) and not isinstance(value, bool) and math.isfinite(value) and value >= 0
    duration = driving.get('sampled_seconds')
    p95 = driving.get('p95_ms')
    frames = driving.get('frames')
    if not number(duration) or not number(frames) or frames <= 0:
        reasons.append('缺少有效驾驶采样')
    if meta.get('benchmark_eligible') is not True:
        reasons.append('测试夹具、固定帧率或无渲染报告')
    if meta.get('platform') not in ('Android', 'iOS'):
        reasons.append('不是移动真机报告')
    if not number(duration) or duration < 1200:
        reasons.append('单场有效驾驶不足 20 分钟；跨场连续性需人工核对')
    if not number(p95) or driving.get('overflow_frames', 0) > 0:
        reasons.append('存在超慢帧或缺少有效分位数')
    cap = meta.get('fps_cap')
    # Histogram rounds up to 0.25 ms: report the exact comparison, no hidden tolerance.
    threshold = 33.3 if cap == 30 else 16.7 if cap == 60 else None
    if threshold is None:
        reasons.append('帧率上限不是已定义的 30/60 FPS 测试档')
    status = 'insufficient_evidence' if reasons else ('within_frame_budget' if p95 <= threshold else 'over_frame_budget')
    return {
        'build': meta.get('build'), 'platform': meta.get('platform'),
        'device_model': meta.get('device_model'), 'quality': meta.get('quality'),
        'driving_seconds': duration, 'p95_ms': p95, 'p99_ms': driving.get('p99_ms'),
        'frame_budget_ms': threshold, 'frame_time_status': status, 'reasons': reasons,
        'release_acceptance': 'pending_manual_device_and_child_review',
        'note': '不合并场次分位数；帧时间通过不代表温升、触控或持续运行验收通过。',
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--adb', default=os.environ.get('ADB', str(Path.home() / 'Library/Android/sdk/platform-tools/adb')))
    parser.add_argument('--serial')
    commands = parser.add_subparsers(dest='command', required=True)
    commands.add_parser('devices')
    commands.add_parser('inspect')
    install = commands.add_parser('install')
    install.add_argument('--apk', type=Path, default=ROOT / 'builds/android/starlight-racers.apk')
    commands.add_parser('launch')
    collect = commands.add_parser('collect')
    collect.add_argument('--output', type=Path, required=True)
    summary = commands.add_parser('summarize')
    summary.add_argument('reports', type=Path, nargs='+')
    args = parser.parse_args()
    if args.command == 'summarize':
        print(json.dumps([{'file': str(p), **summarize(json.loads(p.read_text()))} for p in args.reports], ensure_ascii=False, indent=2))
        return
    devices = run([args.adb, 'devices', '-l'])
    if args.command == 'devices':
        print(devices)
        return
    serial = select_device(devices, args.serial)
    prefix = [args.adb, '-s', serial]
    if args.command == 'inspect':
        properties = {key: run(prefix + ['shell', 'getprop', prop]) for key, prop in {
            'model': 'ro.product.model', 'manufacturer': 'ro.product.manufacturer',
            'android_version': 'ro.build.version.release', 'sdk': 'ro.build.version.sdk',
            'abi': 'ro.product.cpu.abilist',
        }.items()}
        properties['display'] = run(prefix + ['shell', 'wm', 'size'])
        print(json.dumps(properties, ensure_ascii=False, indent=2))
    elif args.command == 'install':
        if not args.apk.is_file():
            raise ValueError('APK 文件不存在')
        print(run(prefix + ['install', '-r', str(args.apk.resolve())]))
    elif args.command == 'launch':
        component = run(prefix + ['shell', 'cmd', 'package', 'resolve-activity', '--brief', PACKAGE]).splitlines()[-1]
        if not re.fullmatch(re.escape(PACKAGE) + r'/[A-Za-z0-9_.$]+', component):
            raise ValueError('未找到应用启动 Activity，请先安装。')
        print(run(prefix + ['shell', 'am', 'start', '-n', component]))
    elif args.command == 'collect':
        # run-as limits access to this debug application's files. Never read player saves.
        listing = run(prefix + ['shell', 'run-as', PACKAGE, 'find', 'files', '-type', 'f'])
        paths = [p for p in listing.splitlines() if re.fullmatch(r'files/(?:[A-Za-z0-9_.-]+/)*perf_reports/race-[0-9-]+\.json', p)]
        if not paths:
            raise ValueError('没有性能报告；请在车库开启采样，并在暂停菜单保存。')
        args.output.mkdir(parents=True, exist_ok=True)
        for remote in paths:
            payload = run(prefix + ['exec-out', 'run-as', PACKAGE, 'cat', remote])
            data = json.loads(payload)
            summarize(data)  # Reject incompatible or malformed report before saving.
            target = args.output / Path(remote).name
            if target.exists():
                raise ValueError('目标已存在，请使用新的采集目录：' + str(target))
            target.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
            print(target)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
        sys.exit(str(exc))
