"""Validate apksigner's public evidence across Android build-tools output formats."""
import re

def require_bookwell_signer(proof, expected):
    count = re.search(r'^Number of signers:\s*(\d+)\s*$', proof, re.MULTILINE)
    certificates = re.findall(r'^(?:Signer #\d+|V[1-4](?:\.\d+)? Signer:) certificate SHA-256 digest:\s*([a-fA-F0-9]{64})\s*$', proof, re.MULTILINE)
    normalized = {value.lower() for value in certificates}
    if not count or count[1] != '1' or normalized != {expected}:
        raise ValueError('APK signer mismatch: count=' + (count[1] if count else 'unknown') + ', certificateDigests=' + ','.join(sorted(normalized)))
    return expected
