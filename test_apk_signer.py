import pathlib,sys,unittest
sys.path.insert(0,str(pathlib.Path(__file__).parent/'tools'))
from apk_signer import require_bookwell_signer
class ApkSignerTest(unittest.TestCase):
    certificate='a'*64
    def test_older_numbered_signer_format(self):
        self.assertEqual(require_bookwell_signer('Number of signers: 1\nSigner #1 certificate SHA-256 digest: '+self.certificate+'\n',self.certificate),self.certificate)
    def test_newer_scheme_specific_format(self):
        self.assertEqual(require_bookwell_signer('Number of signers: 1\nV2 Signer: certificate SHA-256 digest: '+self.certificate.upper()+'\n',self.certificate),self.certificate)
    def test_same_identity_across_signing_schemes(self):
        self.assertEqual(require_bookwell_signer('Number of signers: 1\nV2 Signer: certificate SHA-256 digest: '+self.certificate+'\nV3.1 Signer: certificate SHA-256 digest: '+self.certificate+'\n',self.certificate),self.certificate)
    def test_foreign_certificate_is_rejected(self):
        with self.assertRaises(ValueError):require_bookwell_signer('Number of signers: 1\nV2 Signer: certificate SHA-256 digest: '+'b'*64+'\n',self.certificate)
    def test_multiple_signers_are_rejected(self):
        with self.assertRaises(ValueError):require_bookwell_signer('Number of signers: 2\nV2 Signer: certificate SHA-256 digest: '+self.certificate+'\n',self.certificate)
    def test_unknown_or_missing_evidence_is_rejected(self):
        for proof in ['', 'Number of signers: 1\n', 'V2 Signer: certificate SHA-256 digest: '+self.certificate+'\n']:
            with self.assertRaises(ValueError):require_bookwell_signer(proof,self.certificate)
    def test_scheme_identity_disagreement_is_rejected(self):
        with self.assertRaises(ValueError):require_bookwell_signer('Number of signers: 1\nV2 Signer: certificate SHA-256 digest: '+self.certificate+'\nV3 Signer: certificate SHA-256 digest: '+'b'*64+'\n',self.certificate)
