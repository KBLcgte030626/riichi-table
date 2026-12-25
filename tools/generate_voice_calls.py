#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate Riichi Table Japanese mahjong call voices with VOICEVOX CORE.

The VVM voice models and runtime are NOT bundled with this repository or the
addon. Download them separately from the official VOICEVOX releases; they are
subject to the VOICEVOX / per-character terms:
  https://github.com/VOICEVOX/voicevox_vvm
  https://github.com/VOICEVOX/voicevox_core
  https://voicevox.hiroshiba.jp/term/
Only the synthesized OGG call recordings are bundled with the addon, with credits.

Example:
  PYTHONPATH=/tmp/vv_core/pylibs python3 tools/generate_voice_calls.py --runtime-dir /tmp/vv_core/runtime --models-dir /tmp/vv_core/models --out-dir RiichiTable/Media/Sounds/Voices
"""
import argparse, pathlib, wave
import numpy as np
import soundfile as sf
from voicevox_core.blocking import Onnxruntime, OpenJtalk, Synthesizer, VoiceModelFile

# Character credits; exact credit strings follow the VOICEVOX VVM README.
# voice keys are stable addon identifiers (used in file names and /mj voice).
CAST = [
    dict(key="kurono", name="玄野武宏", role="爽朗青年",
         styles={"chi": 11, "pon": 11, "kan": 11, "riichi": 11, "ron": 39, "tsumo": 39}),
    dict(key="akashi", name="雀松朱司", role="沉稳青年",
         styles={"chi": 52, "pon": 52, "kan": 52, "riichi": 52, "ron": 52, "tsumo": 52}),
    dict(key="kotarou", name="白上虎太郎", role="少年声",
         styles={"chi": 12, "pon": 12, "kan": 12, "riichi": 12, "ron": 32, "tsumo": 32}),
    dict(key="metan", name="四国めたん", role="凛然女声",
         styles={"chi": 2, "pon": 2, "kan": 2, "riichi": 2, "ron": 2, "tsumo": 2}),
    dict(key="sora", name="九州そら", role="优雅女声",
         styles={"chi": 16, "pon": 16, "kan": 16, "riichi": 16, "ron": 16, "tsumo": 16}),
    dict(key="usagi", name="中国うさぎ", role="幽玄少女",
         styles={"chi": 61, "pon": 61, "kan": 61, "riichi": 61, "ron": 62, "tsumo": 62}),
    dict(key="zunko", name="東北ずん子", role="温柔女声",
         styles={"chi": 107, "pon": 107, "kan": 107, "riichi": 107, "ron": 107, "tsumo": 107}),
    dict(key="zundamon", name="ずんだもん", role="元气童声",
         styles={"chi": 3, "pon": 3, "kan": 3, "riichi": 3, "ron": 3, "tsumo": 3}),
]

# VVM files needed for the style IDs above (0.17.1 numbering).
MODEL_FILES = ["0.vvm", "2.vvm", "3.vvm", "4.vvm", "9.vvm", "10.vvm", "12.vvm", "21.vvm"]

# Japanese calls and their delivery shape: speed / pitch / intonation / volume.
CALLS = {
    "chi":    dict(text="チー！",  speed=1.28, pitch=0.04,  intonation=1.35, volume=1.10),
    "pon":    dict(text="ポン！",  speed=1.18, pitch=0.02,  intonation=1.40, volume=1.10),
    "kan":    dict(text="カン！",  speed=1.08, pitch=-0.03, intonation=1.45, volume=1.15),
    "riichi": dict(text="リーチ！", speed=1.18, pitch=0.04,  intonation=1.40, volume=1.10),
    "ron":    dict(text="ロン！",  speed=1.15, pitch=0.05,  intonation=1.45, volume=1.12),
    "tsumo":  dict(text="ツモ！",  speed=1.22, pitch=0.05,  intonation=1.45, volume=1.12),
}


def load_pcm(wav_bytes):
    path = pathlib.Path('/tmp/vv_core/_last_synthesis.wav')
    path.write_bytes(wav_bytes)
    with wave.open(str(path), 'rb') as w:
        assert w.getsampwidth() == 2 and w.getnchannels() == 1
        rate = w.getframerate()
        pcm = np.frombuffer(w.readframes(w.getnframes()), dtype='<i2').astype(np.float32) / 32768.0
    return pcm, rate


# Base loudness boost baked into every synthesized call (1.1.4+). WoW's
# PlaySoundFile has no per-sound volume parameter, so the +3 dB master gain is
# applied here at generation time. Peaks above the soft knee are limited so the
# boosted clips stay below full scale without clipping harshly.
VOICE_BASE_GAIN_DB = 3.0
VOICE_LIMIT_KNEE = 0.78
VOICE_LIMIT_CEIL = 0.97


def apply_base_gain(pcm):
    gain = 10.0 ** (VOICE_BASE_GAIN_DB / 20.0)
    x = pcm * gain
    a = np.abs(x)
    over = a > VOICE_LIMIT_KNEE
    if np.any(over):
        y = x.copy()
        span = VOICE_LIMIT_CEIL - VOICE_LIMIT_KNEE
        y[over] = np.sign(x[over]) * (VOICE_LIMIT_KNEE + span * np.tanh((a[over] - VOICE_LIMIT_KNEE) / span))
        x = y
    return x


def polish(pcm, rate):
    # Trim silence, add small margins, fade edges and normalize peaks so all voices mix evenly,
    # then apply the shared +3 dB base gain with a soft peak limiter.
    peak = float(np.max(np.abs(pcm))) or 1.0
    active = np.flatnonzero(np.abs(pcm) > peak * 0.018)
    if active.size:
        a = max(0, int(active[0]) - int(rate * 0.012))
        b = min(pcm.size, int(active[-1]) + int(rate * 0.035))
        pcm = pcm[a:b]
    pcm = pcm - float(np.mean(pcm))
    peak = float(np.max(np.abs(pcm))) or 1.0
    pcm = pcm / peak * 0.90
    fade = min(int(rate * 0.006), pcm.size // 4)
    if fade > 0:
        ramp = np.linspace(0.0, 1.0, fade, dtype=np.float32)
        pcm[:fade] *= ramp
        pcm[-fade:] *= ramp[::-1]
    return apply_base_gain(pcm).astype(np.float32)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--runtime-dir', type=pathlib.Path, required=True, help='VOICEVOX CORE downloader runtime dir')
    ap.add_argument('--models-dir', type=pathlib.Path, required=True, help='directory with downloaded .vvm models')
    ap.add_argument('--out-dir', type=pathlib.Path, required=True)
    ap.add_argument('--only-keys', default='', help='comma-separated subset of voice keys for quick iteration')
    args = ap.parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    onnx = args.runtime_dir / 'onnxruntime/lib'
    libs = sorted(onnx.glob('libvoicevox_onnxruntime.so*'))
    if not libs:
        raise SystemExit('VOICEVOX ONNX runtime not found under ' + str(onnx))
    dict_dirs = sorted((args.runtime_dir / 'dict').glob('open_jtalk_dic*'))
    if not dict_dirs:
        raise SystemExit('Open JTalk dictionary not found under ' + str(args.runtime_dir / 'dict'))
    import os
    synth = Synthesizer(
        Onnxruntime.load_once(filename=str(libs[0])), OpenJtalk(str(dict_dirs[0])),
        acceleration_mode='CPU', cpu_num_threads=max(2, min(16, os.cpu_count() or 4)),
    )
    for name in MODEL_FILES:
        p = args.models_dir / name
        if not p.is_file():
            raise SystemExit('missing model: ' + str(p))
        with VoiceModelFile.open(p) as model:
            synth.load_voice_model(model)
    wanted = set(filter(None, args.only_keys.split(',')))
    total = 0
    for voice in CAST:
        if wanted and voice['key'] not in wanted:
            continue
        for call, spec in CALLS.items():
            style_id = voice['styles'][call]
            q = synth.create_audio_query(spec['text'], style_id)
            q.speed_scale = spec['speed']
            q.pitch_scale = spec['pitch']
            q.intonation_scale = spec['intonation']
            q.volume_scale = spec['volume']
            q.pre_phoneme_length = 0.04
            q.post_phoneme_length = 0.05
            wav = synth.synthesis(q, style_id)
            pcm, rate = load_pcm(wav)
            pcm = polish(pcm, rate)
            out = args.out_dir / (voice['key'] + '_' + call + '.ogg')
            sf.write(str(out), pcm, rate, format='OGG', subtype='VORBIS', compression_level=0.45)
            total += 1
            print(f"{voice['key']:8s} {voice['name']:7s} {call:6s} style={style_id:3d} {len(pcm)/rate:.3f}s {out.stat().st_size/1024:.1f}KB")
    print('generated', total, 'clips ->', args.out_dir)


if __name__ == '__main__':
    main()
