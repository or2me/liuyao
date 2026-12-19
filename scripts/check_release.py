"""Check the staged source snapshot and optional Android APK without logging matches."""
import argparse
import io
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile


# New network destinations must be reviewed before shipping.
APP_HOSTS = set("""
api.deepseek.com api.openai.com api.anthropic.com generativelanguage.googleapis.com
maas.antdigital.com
maas-api.antdigital.com
dashscope.aliyuncs.com
api.moonshot.cn
open.bigmodel.cn
api.minimaxi.com
api.stepfun.com
api.longcat.chat
api.xiaomimimo.com
ark.cn-beijing.volces.com
qianfan.baidubce.com
tokenhub.tencentmaas.com
api.hunyuan.cloud.tencent.com
api.modelarts-maas.com
api-maas.teleai.com.cn
spark-api-open.xf-yun.com
api.lingyiwanwu.com
api.siliconflow.cn
api-inference.modelscope.cn
api.x.ai
api.meta.ai
api.mistral.ai
bedrock-mantle.us-east-1.api.aws
integrate.api.nvidia.com
api.groq.com
openrouter.ai
api.together.xyz
api.fireworks.ai
inference-api.nousresearch.com
docs.page github.com docs.flutter.dev pub.dev api.flutter.dev
api.example.com digitalarchive.npm.gov.tw creativecommons.org zh.wikisource.org
""".split())
PUBLIC_REFERENCES = set("""
example.invalid example.test test.invalid other.invalid
github.com dart.dev pub.dev flutter.dev developer.android.com docs.gradle.org
schemas.android.com services.gradle.org www.w3.org kotl.in
getziwei.com luckclub.cn naif.jpl.nasa.gov rhodesmill.org taodial.com
upload.wikimedia.org www.hko.gov.hk www.mwr.org.tw www.shidianguji.com
""".split())
CHECKS = {
    "local user path": rb"(?i)(?:[a-z]:[\\/]+users[\\/]+|/[u]sers/[^/ ]+/|/home/(?!runner/)[a-z0-9_-]+/)",
    "key material": rb"-----BEGIN [A-Z ]*PRIVATE KEY|(?<![\w-])(?:sk-|gh[pousr]_|github_pat_|AKIA|AIza|xox[baprs]-)[A-Za-z0-9_.-]{14,}",
    "embedded credential": rb"(?i)https?://[^\s/]{1,80}:[^\s/]{1,80}@|[?&](?:key|api_key|access_token)=[a-z0-9_-]{10,}",
}
PRIVATE_FILE = re.compile(
    r"(?i)(^|/)(?:build/|\.env(?:\.|$)|key\.properties$|local\.properties$|"
    r".*\.(?:p12|pfx|pem|jks|key|keystore|apk|aab)$)"
)


def inspect(archive, apk=False):
    issues = 0
    for name in archive.namelist():
        if name.endswith("/"):
            continue
        problems = set()
        if PRIVATE_FILE.search(name) and name != "META-INF/com/android/build/gradle/app-metadata.properties":
            problems.add("local artifact")
        data = archive.read(name)
        if name == "test/model_settings_test.dart":
            data = data.replace(b"https://" b"a:b@example.invalid/v1", b"")
        for label, pattern in CHECKS.items():
            if re.search(pattern, data):
                problems.add(label)
        runtime = name.endswith("/libapp.so") or name.startswith("lib/") and name.endswith(".dart")
        if runtime or (not apk and b"\0" not in data[:1024]):
            allowed = APP_HOSTS if runtime else APP_HOSTS | PUBLIC_REFERENCES
            for host in re.findall(rb"https?://([a-zA-Z0-9.-]+)", data, re.I):
                if b"." in host and host.decode().lower() not in allowed:
                    problems.add("unreviewed host")
        if problems:
            issues += 1
            print(name, ", ".join(sorted(problems)))
    return issues


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", nargs="?", type=Path)
    args = parser.parse_args()
    tree = subprocess.check_output(["git", "write-tree"]).strip().decode()
    snapshot = subprocess.check_output(["git", "archive", "--format=zip", tree])
    with ZipFile(io.BytesIO(snapshot)) as source:
        count = inspect(source)
    if args.apk:
        with ZipFile(args.apk) as apk:
            count += inspect(apk, apk=True)
    print(f"Files requiring review: {count}")
    return int(bool(count))


if __name__ == "__main__":
    raise SystemExit(main())
