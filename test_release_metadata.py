"""Exercise release packaging with controlled external-tool output; never publishes an APK."""
import hashlib,json,pathlib,subprocess,sys,tempfile,unittest
ROOT=pathlib.Path(__file__).parent
CERT='54822e0f8ea204952800456f60cb4688c0ba2756864ba18ad95ae3249ae680a9'
class ReleaseMetadataTest(unittest.TestCase):
 def exercise(self,certificate=CERT,package='com.aladdinpop.bookwell',version='1.0.0',code=123):
  with tempfile.TemporaryDirectory() as folder:
   base=pathlib.Path(folder);apk=base/'fixture.apk';apk.write_bytes(b'synthetic packaging fixture, not a distributable APK')
   outputs={'apksigner':'Number of signers: 1\nSigner #1 certificate SHA-256 digest: '+certificate+'\n','aapt':f"package: name='{package}' versionCode='{code}' versionName='{version}'\nsdkVersion:'24'\n"}
   for name,output in outputs.items():
    tool=base/name;tool.write_text('#!'+sys.executable+'\nprint('+repr(output)+')\n');tool.chmod(0o700)
   out=base/'release.json';sha='a'*40
   result=subprocess.run([sys.executable,str(ROOT/'tools/make-release.py'),'--apk',str(apk),'--apksigner',str(base/'apksigner'),'--aapt',str(base/'aapt'),'--sha',sha,'--tag','app-1.0.0-'+sha[:12],'--version','1.0.0','--code','123','--out',str(out)],capture_output=True,text=True)
   return result,json.loads(out.read_text()) if out.exists() else None,hashlib.sha256(apk.read_bytes()).hexdigest()
 def test_verified_package_metadata_has_separate_routes_and_no_unproven_simulator_claim(self):
  result,data,digest=self.exercise();self.assertEqual(result.returncode,0,result.stderr)
  self.assertEqual(data['android']['sha256'],digest)
  self.assertEqual(data['ios']['url'],'https://app.bookwell.aladdinpop.com/app/')
  self.assertEqual(data['web']['url'],'https://bookwell.aladdinpop.com/')
  self.assertEqual(data['web']['appUrl'],data['ios']['url'])
  self.assertEqual(data['ios']['availability'],'installed-web-app')
  self.assertEqual(data['ios']['nativeDistribution'],'development-only')
  self.assertNotIn('simulatorCheck',data['ios'])
 def test_wrong_signer_cannot_emit_download_metadata(self):
  result,data,_=self.exercise(certificate='b'*64);self.assertNotEqual(result.returncode,0);self.assertIsNone(data)
 def test_wrong_package_version_or_build_cannot_emit_metadata(self):
  for fields in [{'package':'other.example.app'},{'version':'2.0.0'},{'code':124}]:
   with self.subTest(fields=fields):
    result,data,_=self.exercise(**fields);self.assertNotEqual(result.returncode,0);self.assertIsNone(data)
