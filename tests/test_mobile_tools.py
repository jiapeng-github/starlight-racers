"""Evidence boundaries matter: never label desktop/short/overflow data a device pass."""
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('mobile', Path(__file__).resolve().parents[1] / 'tools/mobile_test.py')
mobile = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mobile)

class MobileToolsTests(unittest.TestCase):
    def report(self):
        return {'schema': 1, 'metadata': {'benchmark_eligible': True, 'platform': 'Android', 'fps_cap': 60},
                'phases': {'driving': {'sampled_seconds': 1201, 'frames': 72000, 'p95_ms': 16.5, 'p99_ms': 25, 'overflow_frames': 0}}}

    def test_device_selection_requires_authorization_and_disambiguation(self):
        for output in ('List of devices attached\n', 'A unauthorized\n', 'A offline\n', 'A device\nB device\n'):
            with self.assertRaises(ValueError): mobile.select_device(output)
        self.assertEqual(mobile.select_device('A device\nB device\n', 'B'), 'B')
        with self.assertRaises(ValueError): mobile.select_device('A unauthorized', 'A')

    def test_real_long_report_only_passes_frame_budget(self):
        result = mobile.summarize(self.report())
        self.assertEqual(result['frame_time_status'], 'within_frame_budget')
        self.assertIn('pending', result['release_acceptance'])

    def test_desktop_synthetic_and_short_never_pass(self):
        for section, key, value in [('metadata', 'platform', 'macOS'), ('metadata', 'benchmark_eligible', False),
                                     ('driving', 'sampled_seconds', 1199), ('driving', 'p95_ms', None),
                                     ('driving', 'overflow_frames', 1), ('driving', 'p95_ms', float('nan'))]:
            data = self.report()
            (data['metadata'] if section == 'metadata' else data['phases']['driving'])[key] = value
            self.assertEqual(mobile.summarize(data)['frame_time_status'], 'insufficient_evidence')

    def test_slow_frame_budget(self):
        data = self.report()
        data['phases']['driving']['p95_ms'] = 20
        self.assertEqual(mobile.summarize(data)['frame_time_status'], 'over_frame_budget')
        data['metadata']['fps_cap'] = 30
        self.assertEqual(mobile.summarize(data)['frame_time_status'], 'within_frame_budget')

if __name__ == '__main__': unittest.main()
