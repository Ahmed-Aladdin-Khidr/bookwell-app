import importlib.util,pathlib,unittest
p=pathlib.Path(__file__).parent/'tools/release-gate.py';spec=importlib.util.spec_from_file_location('gate',p);gate=importlib.util.module_from_spec(spec);spec.loader.exec_module(gate)
class ReleaseGateTest(unittest.TestCase):
 def check(self,name,id=1,status='completed',conclusion='success',app='github-actions'):return {'name':name,'id':id,'status':status,'conclusion':conclusion,'app':{'slug':app}}
 def test_both_exact_native_checks_must_pass(self):
  self.assertTrue(gate.ready([self.check('android'),self.check('ios')]))
  self.assertFalse(gate.ready([self.check('android')]))
  self.assertFalse(gate.ready([self.check('android'),self.check('ios',conclusion='failure')]))
 def test_new_pending_check_supersedes_older_success(self):
  self.assertFalse(gate.ready([self.check('android'),self.check('ios'),self.check('ios',id=2,status='queued',conclusion=None)]))
 def test_external_status_cannot_impersonate_native_checks(self):
  self.assertFalse(gate.ready([self.check('android'),self.check('ios',app='external-app')]))
if __name__=='__main__':unittest.main()
