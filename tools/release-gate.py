#!/usr/bin/env python3
"""Publish eligibility: native and security checks must pass on the exact main commit."""
import json, os, pathlib, re, urllib.request, urllib.error

REQUIRED_CHECKS=('android','ios','secret-scan','code-security')

def ready(checks):
    latest={}
    for check in checks:
        if check.get('name') in REQUIRED_CHECKS and check.get('app',{}).get('slug')=='github-actions':
            old=latest.get(check['name'],{})
            if check.get('id',0)>old.get('id',-1):latest[check['name']]=check
    return all(latest.get(name,{}).get('status')=='completed' and latest[name].get('conclusion')=='success' for name in REQUIRED_CHECKS)

def api(path,optional=False):
    request=urllib.request.Request('https://api.github.com/'+path,headers={'Authorization':'Bearer '+os.environ['GH_TOKEN'],'Accept':'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'})
    try:
        with urllib.request.urlopen(request,timeout=15) as response:return json.load(response)
    except urllib.error.HTTPError as error:
        if optional and error.code==404:return None
        raise

def main():
    repo=os.environ['GITHUB_REPOSITORY'];sha=os.environ['RELEASE_SHA']
    if repo!='Ahmed-Aladdin-Khidr/bookwell-app' or not re.fullmatch('[a-f0-9]{40}',sha):raise SystemExit('Unexpected release source')
    current=api(f'repos/{repo}/git/ref/heads/main')['object']['sha']
    checks=api(f'repos/{repo}/commits/{sha}/check-runs?per_page=100')['check_runs']
    match=re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)',pathlib.Path('pubspec.yaml').read_text(),re.M)
    if not match:raise SystemExit('Invalid app version')
    version=match[1];tag='app-'+version+'-'+sha[:12]
    existing=api(f'repos/{repo}/releases/tags/{tag}',True)
    eligible=sha==current and ready(checks) and (existing is None or existing.get('draft') is True)
    number=1000+int(os.environ['GITHUB_RUN_NUMBER'])
    previous=api(f'repos/{repo}/releases/latest',True)
    if eligible and previous:
        asset=next((a for a in previous['assets'] if a['name']=='release.json'),None)
        if not asset:raise SystemExit('Previous release metadata is missing; refusing an ambiguous update')
        url=asset['browser_download_url']
        if not url.startswith(f'https://github.com/{repo}/releases/download/'):raise SystemExit('Unexpected metadata host')
        with urllib.request.urlopen(url,timeout=15) as response:metadata=json.load(response)
        number=max(number,int(metadata['android']['versionCode'])+1)
    values={'ready':str(eligible).lower(),'sha':sha,'tag':tag,'version':version,'versionCode':str(number)}
    with open(os.environ['GITHUB_OUTPUT'],'a') as output:
        for key,value in values.items():output.write(f'{key}={value}\n')
    print(json.dumps({'eligible':eligible,'commit':sha,'version':version,'alreadyPublished':existing is not None and existing.get('draft') is False,'currentMain':sha==current}))

if __name__=='__main__':main()
