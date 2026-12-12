import importlib.util
import json
import subprocess
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('release_tag', 'tools/ensure-release-tag.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
SHA = 'a' * 40


def response(code=0, sha=SHA, error=''):
    return subprocess.CompletedProcess([], code, json.dumps({'object': {'type': 'commit', 'sha': sha}}), error)


class ReleaseTagTest(unittest.TestCase):
    @patch.object(module.subprocess, 'run')
    def test_create_missing_then_read_back(self, run):
        run.side_effect = [response(1, error='gh: Not Found (HTTP 404)'), response(), response()]
        module.ensure_tag('owner/repo', 'app-0.1.0-abc', SHA)
        self.assertEqual(run.call_count, 3)
        self.assertIn('POST', run.call_args_list[1].args[0])

    @patch.object(module.subprocess, 'run')
    def test_existing_exact_tag_is_reused(self, run):
        run.return_value = response()
        module.ensure_tag('owner/repo', 'app-0.1.0-abc', SHA)
        self.assertEqual(run.call_count, 2)

    @patch.object(module.subprocess, 'run')
    def test_mismatch_cannot_be_moved(self, run):
        run.return_value = response(sha='b' * 40)
        with self.assertRaises(RuntimeError):
            module.ensure_tag('owner/repo', 'app-0.1.0-abc', SHA)
        self.assertFalse(any('POST' in call.args[0] for call in run.call_args_list))

    @patch.object(module.subprocess, 'run')
    def test_auth_failure_does_not_create_tag(self, run):
        run.return_value = response(1, error='gh: Forbidden (HTTP 403)')
        with self.assertRaises(RuntimeError):
            module.ensure_tag('owner/repo', 'app-0.1.0-abc', SHA)
        self.assertEqual(run.call_count, 1)
