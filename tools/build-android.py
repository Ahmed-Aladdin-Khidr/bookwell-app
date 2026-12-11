#!/usr/bin/env python3
"""Build using a private release key without printing credentials."""
import argparse, pathlib, subprocess, os, hashlib, json
p=argparse.ArgumentParser();p.add_argument('--app',required=True);p.add_argument('--signing',required=True);p.add_argument('--flutter',required=True);a=p.parse_args()
d=pathlib.Path(a.signing).resolve();app=pathlib.Path(a.app).resolve();key=d/'bookwell-release.p12';password=d/'password'
if not key.is_file() or not password.is_file():raise SystemExit('Private release signing not configured')
env=os.environ.copy();env.update(BOOKWELL_KEYSTORE_FILE=str(key),BOOKWELL_KEYSTORE_PASSWORD=password.read_text().strip())
subprocess.run([a.flutter,'build','apk','--release'],cwd=app,env=env,check=True)
apk=app/'build/app/outputs/flutter-apk/app-release.apk'
print(json.dumps({'apk':str(apk),'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size}))
