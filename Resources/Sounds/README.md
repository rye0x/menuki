# Sounds

Menuki's own notification sounds.

| Sound | Character | Made by |
|---|---|---|
| Menuki | A lively little voice calling "minuuukii!", rising at the end. The default. | `scripts/sounds/make-voice.py` |
| Thock | A deep, muted keyboard thock. | `scripts/sounds/make-sounds.py` |
| Crisp | A light, bright click, like a tactile switch. | `scripts/sounds/make-sounds.py` |
| Woodblock | A hollow wood block knock. | `scripts/sounds/make-sounds.py` |

Thock, Crisp and Woodblock are synthesized from scratch (no recordings or samples), so they are covered by Menuki's MIT license. To change one, edit the script and run `python3 scripts/sounds/make-sounds.py` (needs numpy). The output is the same on every run.

The Menuki voice is generated with [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), an open text-to-speech model released under the Apache License 2.0, using a blend of its Japanese `jf_gongitsune` (70%) and `jf_tebukuro` (30%) voices through [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx). It is not a recording of a person or of a macOS voice: Apple's license doesn't allow distributing what the Mac's voices say. The script's header lists the setup. Rerunning it gives the same voice; only the faint room around it can differ slightly, since the shipped file's room was made with a different random seed.
