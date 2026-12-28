"""核对本地音频、macOS 应用包或 Windows 程序，无需联网。"""
from hashlib import sha256
import json
from pathlib import Path
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = {
    "hey": ["puzzled"],
    "howl": ["howl"],
    "hit": ["smack"],
    "laugh": ["laugh", "cheer"],
    "cry": ["cry"],
    "giggle": ["wave", "snuggle", "espresso", "jackpot"],
    "gaga": ["still", "blink", "catchFish", "waddle", "hide", "alarm"],
    "yelp": ["kick", "invert", "lift"],
}


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def main(targets):
    manifest = json.loads((ROOT / "Tools/voice-sources.json").read_text(encoding="utf-8"))
    files = {row["file"] for row in manifest}
    check(len(manifest) == 8 and files == {key + ".wav" for key in EXPECTED}, "核对八段原声文件名")
    poses = (ROOT / "Windows/Art/poses.tsv").read_text(encoding="utf-8").splitlines()
    mapping = {cols[0]: cols[3] for cols in (line.split("\t") for line in poses)}
    check(mapping == {pose: key for key, poses in EXPECTED.items() for pose in poses}, "动作与音频不匹配")
    resources = ROOT / "Resources/Voice"
    check({p.name for p in resources.glob("*.wav")} == files, "内置声音目录存在缺失或额外文件")
    clips = {}
    for row in manifest:
        name = row["file"]
        path = resources / name
        clip = path.read_bytes()
        check(sha256(clip).hexdigest() == row["sha256"], name + " 校验值不符")
        with wave.open(str(path)) as sound:
            check(sound.getparams()[:3] == (1, 2, 48000), name + " 需要 48 kHz 单声道 16 位 PCM")
            frames = round((row["end"] - row["start"]) * 48000)
            check(sound.getnframes() == frames and len(clip) == 44 + frames * 2, name + " 时长或格式不符")
            check(clip[36:40] == b"data" and any(clip[44:]), name + " 数据异常")
        clips[name] = clip
    for target in map(Path, targets):
        if target.suffix.lower() == ".exe":
            binary = target.read_bytes()
            for name, clip in clips.items():
                check(clip in binary, "未嵌入原声 " + name)
        else:
            voice = target / "Contents/Resources/Voice" if target.suffix == ".app" else target
            check({p.name for p in voice.glob("*.wav")} == files, "音频文件集合不一致")
            for name, clip in clips.items():
                check((voice / name).read_bytes() == clip, "原声不一致 " + name)
        print("八段原声逐字节一致", target.name)
    print("通过：8 段原声、19 个动作、文件校验值、格式和时长")


if __name__ == "__main__":
    main(sys.argv[1:])
