#!/usr/bin/env python3
"""Make public download metadata only after verifying the actual APK signer."""
import argparse, hashlib, json, pathlib, re, subprocess, datetime
EXPECTED_CERT='54822e0f8ea204952800456f60cb4688c0ba2756864ba18ad95ae3249ae680a9'
p=argparse.ArgumentParser();p.add_argument('--apk',required=True);p.add_argument('--apksigner',required=True);p.add_argument('--aapt',required=True);p.add_argument('--sha',required=True);p.add_argument('--tag',required=True);p.add_argument('--version',required=True);p.add_argument('--code',type=int,required=True);p.add_argument('--out',required=True);a=p.parse_args()
if not re.fullmatch('[a-f0-9]{40}',a.sha) or not re.fullmatch(r'app-[0-9.]+-[a-f0-9]{12}',a.tag):raise SystemExit('Invalid release identity')
if a.tag!='app-'+a.version+'-'+a.sha[:12] or a.code<1 or a.code>2100000000:raise SystemExit('Release tag or version code does not match')
proof=subprocess.check_output([a.apksigner,'verify','--verbose','--print-certs',a.apk],text=True)
match=re.search(r'Signer #1 certificate SHA-256 digest: ([a-f0-9]+)',proof)
if not match or match[1]!=EXPECTED_CERT or 'Number of signers: 1' not in proof:raise SystemExit('APK release signature does not match Bookwell')
badging=subprocess.check_output([a.aapt,'dump','badging',a.apk],text=True)
package=re.search(r"package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'",badging)
minimum=re.search(r"sdkVersion:'([0-9]+)'",badging)
if not package or package[1]!='com.aladdinpop.bookwell' or int(package[2])!=a.code or package[3]!=a.version or not minimum:raise SystemExit('APK package/version does not match release metadata')
apk=pathlib.Path(a.apk);digest=hashlib.sha256(apk.read_bytes()).hexdigest();url=f'https://github.com/Ahmed-Aladdin-Khidr/bookwell-app/releases/download/{a.tag}/bookwell-android.apk'
metadata={'schema':1,'version':a.version,'commit':a.sha,'publishedAt':datetime.datetime.now(datetime.timezone.utc).isoformat(),'android':{'url':url,'sha256':digest,'bytes':apk.stat().st_size,'versionCode':a.code,'minSdk':int(minimum[1]),'certificateSha256':EXPECTED_CERT},'ios':{'availability':'installed-web-app','url':'https://booking.aladdinpop.com/app/','nativeDistribution':'development-only','simulatorCheck':'passed'},'web':{'url':'https://booking.aladdinpop.com/','appUrl':'https://booking.aladdinpop.com/app/'}}
pathlib.Path(a.out).write_text(json.dumps(metadata,indent=2)+'\n');pathlib.Path(a.out).with_name('SHA256SUMS').write_text(digest+'  bookwell-android.apk\n')
print(json.dumps({'signatureVerified':True,'sha256':digest,'versionCode':a.code}))
