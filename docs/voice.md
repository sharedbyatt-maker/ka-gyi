# Myanmar voice review

Run `python3 tools/myanmar_voice.py` to create local SSML without sending any requests. The default pilot covers ten consonants plus start, retry and win. It reads only the bundled lesson data.

For paid Azure Speech, use a paid resource and configure SPEECH_REGION and SPEECH_KEY as repository Actions secrets. Never include the key in the app or a commit. From main, manually dispatch Myanmar voice pilot. Choose Nilar or Thiha for 13 clips, or both for 26. The artifact contains scripts and decoded-checked MP3s. This workflow does not publish audio.

A Myanmar literacy teacher should check every consonant name, example and pause, especially isolated င and the less common consonants. Reject unclear or truncated speech. Compare both voices on a phone speaker. Confirm applicable commercial use rights.

After choosing a voice, use Python 3 and ffmpeg with the same environment variables on a trusted workstation. Run `python3 tools/myanmar_voice.py --full --voice Nilar --synthesize` or substitute Thiha. This generates 69 review clips. Copy only reviewed MP3s from build/voice-review/full/<voice> into assets/audio in a separate PR. Verify offline playback, mute, quiz prompts and idle hints on a device. The app uses 1.mp3 to 33.mp3, quiz_1.mp3 to quiz_33.mp3, start.mp3, retry.mp3 and win.mp3. No TTS credentials or online calls are needed on any child's device.
