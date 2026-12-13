import importlib.util,pathlib,unittest,tempfile,os
from unittest.mock import patch
p=pathlib.Path(__file__).parent/'tools/release-gate.py';spec=importlib.util.spec_from_file_location('gate',p);gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
class ReleaseGateTest(unittest.TestCase):
 def check(self,name,id=1,status='completed',conclusion='success',app='github-actions'):return {'name':name,'id':id,'status':status,'conclusion':conclusion,'app':{'slug':app}}
 def complete_checks(self):return [self.check(name)for name in gate.REQUIRED_CHECKS]
 def test_all_native_and_security_checks_must_pass(self):
  self.assertTrue(gate.ready(self.complete_checks()))
  self.assertFalse(gate.ready([self.check('android'),self.check('ios')]))
  self.assertFalse(gate.ready([self.check('android')]))
  self.assertFalse(gate.ready([self.check('android'),self.check('ios',conclusion='failure')]))
 def test_new_pending_check_supersedes_older_success(self):
  self.assertFalse(gate.ready(self.complete_checks()+[self.check('ios',id=2,status='queued',conclusion=None)]))
 def test_external_status_cannot_impersonate_native_checks(self):
  self.assertFalse(gate.ready([self.check('android'),self.check('ios',app='external-app')]))
 def test_pending_or_external_security_cannot_release(self):
  for name in ['secret-scan','code-security']:
   self.assertFalse(gate.ready(self.complete_checks()+[self.check(name,id=2,status='queued',conclusion=None)]))
   self.assertFalse(gate.ready([self.check(x)for x in gate.REQUIRED_CHECKS if x!=name]+[self.check(name,app='external-app')]))
 def test_security_workflow_completion_can_trigger_release_eligibility(self):
  self.assertIn("'Security checks'",(p.parent.parent/'.github/workflows/release.yml').read_text())
 def test_stale_commit_never_becomes_latest(self):
  self.assert_release(current='b'*40, expected=False)
 def test_current_commit_with_both_checks_is_eligible(self):
  self.assert_release(current='a'*40, expected=True)
 def test_main_lookup_failure_aborts_publication(self):
  with patch.object(gate,'api',side_effect=RuntimeError('offline')):
   with self.assertRaises(RuntimeError):self.assert_release(current='a'*40, expected=True, mock_api=False)
 def assert_release(self,current,expected,mock_api=True):
  sha='a'*40
  def api(path,optional=False):
   if path.endswith('/git/ref/heads/main'):return {'object':{'sha':current}}
   if '/check-runs?' in path:return {'check_runs':self.complete_checks()}
   if '/releases/' in path:return None
   raise AssertionError(path)
  with tempfile.TemporaryDirectory() as directory:
   output=pathlib.Path(directory)/'output'
   with patch.dict(os.environ,{'GITHUB_REPOSITORY':'Ahmed-Aladdin-Khidr/bookwell-app','RELEASE_SHA':sha,'GITHUB_RUN_NUMBER':'12','GITHUB_OUTPUT':str(output)}):
    if mock_api:
     with patch.object(gate,'api',side_effect=api):gate.main()
    else:gate.main()
   self.assertIn('ready='+str(expected).lower(),output.read_text())
 def test_final_current_main_guard_precedes_publication(self):
  workflow=(p.parent.parent/'.github/workflows/release.yml').read_text()
  guard='test "$(gh api "repos/$GITHUB_REPOSITORY/git/ref/heads/main" --jq .object.sha)" = "$RELEASE_SHA"'
  self.assertLess(workflow.index(guard),workflow.index('gh release edit "$TAG"'))
if __name__=='__main__':unittest.main()
