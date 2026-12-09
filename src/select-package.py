import fcntl
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import subprocess
import sys
import tempfile
import zipfile

REPO = 'antigravity-cn-community/Antigravity-Chinese-Localization'
API = 'https://api.github.com/repos/' + REPO + '/releases'
BASE = Path.home() / 'Library/Application Support/HanDock/base'
CACHE = Path.home() / 'Library/Application Support/HanDock/packages'

def target(path):
    script = (path / 'localize.js').read_text()
    match = re.search(r"""^const CURRENT_VERSION\s*=\s*['"]([\d.]+)['"]""", script, re.M)
    if not match or not (path / 'src/macos-launch.js').is_file() or '--launch-signed' not in script:
        raise ValueError('汉化包不支持签名启动')
    return match[1]

def fetch(url, seconds, output=None):
    args = ['/usr/bin/curl','--fail','--silent','--show-error','--location','--proto','=https','--proto-redir','=https','--connect-timeout','4','--max-time',str(seconds)]
    if output is not None:
        args.extend(['--max-filesize',str(64*1024*1024),'-o',str(output)])
    return subprocess.check_output(args+[url], stderr=subprocess.PIPE)

def choose(version, base, cache, get=fetch):
    cache = cache.resolve()
    current = base
    try:
        if not re.fullmatch(r'\d+(?:\.\d+){2,3}',version):
            raise ValueError('无法识别客户端版本')
        cache.mkdir(parents=True, exist_ok=True)
        pointer = cache / 'current'
        if pointer.is_symlink():
            saved = pointer.resolve()
            if saved.parent == cache and (saved/'localize.js').is_file():
                current = saved
        with (cache/'check.lock').open('a') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            destination = cache / version
            if target(current) == version:
                return current
            if target(base) == version:
                destination = base
            elif not destination.exists():
                releases = json.loads(get(API+'?per_page=100',9))
                pattern = re.compile(r'v'+re.escape(version)+r'(?:\.(\d+))?$')
                matches = [r for r in releases if not r['draft'] and not r['prerelease'] and pattern.fullmatch(r['tag_name'])]
                if not matches and len(releases)==100:
                    matches = [json.loads(get(API+'/tags/v'+version,8))]
                if not matches:
                    print('暂未发布对应汉化包，使用现有版本。',file=sys.stderr)
                    return current
                release = max(matches,key=lambda r:int(pattern.fullmatch(r['tag_name'])[1] or 0))
                asset = next(a for a in release['assets'] if a['name']=='default.zip')
                url = 'https://github.com/'+REPO+'/releases/download/'+release['tag_name']+'/default.zip'
                if asset['browser_download_url'] != url or not re.fullmatch(r'sha256:[a-fA-F0-9]{64}',asset.get('digest') or ''):
                    raise ValueError('缺少可验证的发布包')
                with tempfile.TemporaryDirectory(dir=cache) as tmp:
                    archive = Path(tmp)/'default.zip'
                    get(url,35,archive)
                    if 'sha256:'+hashlib.sha256(archive.read_bytes()).hexdigest() != asset['digest'].lower():
                        raise ValueError('下载校验失败')
                    unpack = Path(tmp)/'package'
                    with zipfile.ZipFile(archive) as z:
                        items=z.infolist()
                        if sum(i.file_size for i in items)>256*1024*1024 or any(PurePosixPath(i.filename).is_absolute() or '..' in PurePosixPath(i.filename).parts or stat.S_ISLNK(i.external_attr>>16) for i in items):
                            raise ValueError('压缩包格式异常')
                        z.extractall(unpack)
                    if target(unpack)!=version:
                        raise ValueError('汉化包声明的客户端版本不匹配')
                    unpack.rename(destination)
            if target(destination)!=version:
                raise ValueError('缓存版本不匹配')
            if destination==base:
                pointer.unlink(missing_ok=True)
            else:
                temp=cache/'current.next'
                temp.unlink(missing_ok=True)
                temp.symlink_to(destination.name)
                temp.replace(pointer)
            return destination
    except Exception as error:
        print('自动检查未完成，继续使用已有汉化包。',str(error)[:180],file=sys.stderr)
        return current

if __name__=='__main__':
    with open('/Applications/Antigravity.app/Contents/Info.plist','rb') as f:
        version=plistlib.load(f)['CFBundleShortVersionString']
    print(choose(version,BASE,CACHE))
