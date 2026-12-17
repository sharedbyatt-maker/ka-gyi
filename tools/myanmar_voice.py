"""Create review-only Burmese speech assets outside the Flutter bundle."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.request
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
PILOT = [1, 2, 3, 4, 5, 11, 12, 13, 14, 32]
VOICES = ['Nilar', 'Thiha']


def scripts(full=False):
    data = json.loads((ROOT / 'assets/data/letters.json').read_text(encoding='utf8'))
    if [x['id'] for x in data] != list(range(1, 34)):
        raise ValueError('Check letter IDs before producing voice files')
    result = {}
    for letter in data:
        i, name, word = letter['id'], letter['name'], letter['word']
        if not full and i not in PILOT:
            continue
        result[str(i)] = [name] if name == word else [name, word]
        if full:
            result[f'quiz_{i}'] = [f'{name} ကို ရွေးပေးပါနော်။']
    result.update(start=['အစက်လေးကနေ စရေးကြမယ်နော်။'],
                  retry=['ဖြည်းဖြည်းလေး ပြန်ရေးကြည့်ရအောင်။'],
                  win=['တော်လိုက်တာ။'])
    return result


def ssml(parts, voice):
    root = ET.Element('speak', {'version': '1.0', 'xml:lang': 'my-MM',
                                'xmlns': 'http://www.w3.org/2001/10/synthesis'})
    actor = ET.SubElement(root, 'voice', name=f'my-MM-{voice}Neural')
    speech = ET.SubElement(actor, 'prosody', rate='-12%')
    speech.text = parts[0]
    for part in parts[1:]:
        ET.SubElement(speech, 'break', time='500ms').tail = part
    return ET.tostring(root, encoding='utf-8')


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def generate(payload, target):
    region = os.environ.get('SPEECH_REGION', '')
    key = os.environ.get('SPEECH_KEY')
    if not key or not re.fullmatch('[a-z0-9]+', region):
        raise SystemExit('Configure SPEECH_KEY and SPEECH_REGION outside the app')
    url = f'https://{region}.tts.speech.microsoft.com/cognitiveservices/v1'
    request = urllib.request.Request(url, data=payload, headers={
        'Ocp-Apim-Subscription-Key': key, 'Content-Type': 'application/ssml+xml',
        'X-Microsoft-OutputFormat': 'audio-24khz-96kbitrate-mono-mp3',
        'User-Agent': 'KaGyiVoiceReview'})
    with urllib.request.build_opener(NoRedirect).open(request, timeout=40) as res:
        content = res.read()
    if len(content) < 512:
        raise ValueError('Empty audio response')
    subprocess.run(['ffmpeg', '-v', 'error', '-xerror', '-f', 'mp3', '-i',
                    'pipe:0', '-f', 'null', '-'], input=content, check=True)
    target.write_bytes(content)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--voice', choices=VOICES + ['both'], default='both')
    parser.add_argument('--full', action='store_true')
    parser.add_argument('--synthesize', action='store_true',
                        help='Send scripts to paid Azure Speech')
    args = parser.parse_args()
    if args.full and args.voice == 'both':
        parser.error('Select one reviewed voice for the full pack')
    items = scripts(args.full)
    for voice in VOICES if args.voice == 'both' else [args.voice]:
        folder = ROOT / 'build/voice-review' / ('full' if args.full else 'pilot') / voice
        folder.mkdir(parents=True, exist_ok=True)
        for name, parts in items.items():
            payload = ssml(parts, voice)
            source = folder / (name + '.ssml')
            target = source.with_suffix('.mp3')
            if target.exists() and (not source.exists() or source.read_bytes() != payload):
                raise SystemExit(f'Remove stale review clip before regenerating {target}')
            source.write_bytes(payload)
            if args.synthesize and not target.exists():
                generate(payload, target)
        print(voice, len(items), 'prompts', folder)


if __name__ == '__main__':
    main()
