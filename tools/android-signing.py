#!/usr/bin/env python3
"""Create a private reusable release key; print public certificate fingerprints only."""
import argparse, pathlib, secrets, subprocess, os
p=argparse.ArgumentParser();p.add_argument('--directory',required=True);p.add_argument('--keytool',required=True);a=p.parse_args()
d=pathlib.Path(a.directory).resolve();d.mkdir(parents=True,exist_ok=True,mode=0o700);os.chmod(d,0o700)
key=d/'bookwell-release.p12';password=d/'password'
if not key.exists():
    if password.exists():raise SystemExit('Incomplete key creation: review private directory before retry')
    password.write_text(secrets.token_urlsafe(48));os.chmod(password,0o600)
    subprocess.run([a.keytool,'-genkeypair','-keystore',str(key),'-storetype','PKCS12','-alias','bookwell','-keyalg','RSA','-keysize','3072','-validity','10000','-dname','CN=Bookwell','-storepass:file',str(password)],check=True,capture_output=True)
    os.chmod(key,0o600)
subprocess.run([a.keytool,'-list','-v','-alias','bookwell','-keystore',str(key),'-storepass:file',str(password)],check=True)
